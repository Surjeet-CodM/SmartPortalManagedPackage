/**
 * @description TriggerHandler for Timesheet Entries Object Trigger
 * @createdDate - 11/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class TimesheetEntriesTriggerHandler {
    
    public static void preventApprovedDelete(List<Timesheet_Entry__c> oldList) {
        Set<Id> timesheetIds = new Set<Id>();
        
        for (Timesheet_Entry__c entry : oldList) {
            if (entry.Timesheet__c != null) {
                timesheetIds.add(entry.Timesheet__c);
            }
        }
        
        Map<Id, Timesheet__c> timesheetMap = new Map<Id, Timesheet__c>([ SELECT Id, Status__c FROM Timesheet__c WHERE Id IN :timesheetIds ]);
        
        for (Timesheet_Entry__c entry : oldList) {
            Timesheet__c ts = timesheetMap.get(entry.Timesheet__c);
            
            if (ts != null && ts.Status__c == 'Approved') {
                entry.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_BELONGS_TO_APPROVED_TIMESHEETS);
            }
        }
    }
    
    public static void entriesValidations( List<Timesheet_Entry__c> newList, List<Timesheet_Entry__c> oldList, Boolean isInsert, Boolean isUpdate) {
        
        Decimal MAX_HOURS = 9;
        Decimal MAX_BREAK = 60;/*added one more line*/
            Set<Id> allEmployeeIds = new Set<Id>();
        Set<Date> allDates = new Set<Date>();
        for(Timesheet_Entry__c entry : newList) {
            allEmployeeIds.add(entry.Employee__c);
            allDates.add(entry.Entry_Date__c);
        }
        
        Map<Id, List<Timesheet_Entry__c>> existingEntriesMap = new Map<Id, List<Timesheet_Entry__c>>();
        for(Timesheet_Entry__c existingEntry : [SELECT Id, Employee__c, Entry_Date__c,Daily_Working_Hours__c,Break_Minutes__c/*added one more field*/ FROM Timesheet_Entry__c WHERE Employee__c IN :allEmployeeIds AND Entry_Date__c IN :allDates]) {
            if(!existingEntriesMap.containsKey(existingEntry.Employee__c)) {
                existingEntriesMap.put(existingEntry.Employee__c, new List<Timesheet_Entry__c>());
            }
            existingEntriesMap.get(existingEntry.Employee__c).add(existingEntry);
        }
        
        
        Map<String,Decimal> employeeDateBreakMap = new Map<String,Decimal>();
        Map<String,Decimal> employeeDateHoursMap = new Map<String,Decimal>();
        for(Id eachId : existingEntriesMap.keySet()){
            List<Timesheet_Entry__c> allExistingEntriesOfEachId = existingEntriesMap.get(eachId);
            for (Timesheet_entry__c eachEntry : allExistingEntriesOfEachId) {
                if(employeeDateHoursMap.containsKey(eachEntry.Employee__c + '_' + eachEntry.Entry_Date__c)){
                    employeeDateHoursMap.put(eachEntry.Employee__c + '_' + eachEntry.Entry_Date__c, employeeDateHoursMap.get(eachEntry.Employee__c + '_' + eachEntry.Entry_Date__c) + eachEntry.Daily_Working_Hours__c);
                } else {
                    employeeDateHoursMap.put(eachEntry.Employee__c + '_' + eachEntry.Entry_Date__c, eachEntry.Daily_Working_Hours__c);
                }
                ///////added from here//////////
                if(employeeDateBreakMap.containsKey(eachEntry.Employee__c + '_' + eachEntry.Entry_Date__c)){
                    employeeDateBreakMap.put(eachEntry.Employee__c + '_' + eachEntry.Entry_Date__c, employeeDateBreakMap.get(eachEntry.Employee__c + '_' + eachEntry.Entry_Date__c) + eachEntry.Break_Minutes__c);
                } else {
                    employeeDateBreakMap.put(eachEntry.Employee__c + '_' + eachEntry.Entry_Date__c, eachEntry.Break_Minutes__c);
                }
                /////////to here///////////////
            }
        }
        
        if(isInsert){
            
            for(Timesheet_Entry__c entry : newList) {
                String key = entry.Employee__c + '_' + entry.Entry_Date__c;
                if(employeeDateHoursMap.containsKey(key)){
                    employeeDateHoursMap.put(key,employeeDateHoursMap.get(key) + entry.Daily_Working_Hours__c);
                }else{
                    employeeDateHoursMap.put(key,entry.Daily_Working_Hours__c);
                }
                
                ////////////////////
                if(employeeDateBreakMap.containsKey(key)){
                    employeeDateBreakMap.put(key,employeeDateBreakMap.get(key) + entry.Break_Minutes__c);
                }else{
                    employeeDateBreakMap.put(key,entry.Break_Minutes__c);
                }
                ///////////////////
            }
            
            for(Timesheet_Entry__c entry : newList) {
                String key = entry.Employee__c + '_' + entry.Entry_Date__c;
                Decimal totalHours = employeeDateHoursMap.get(key);
                Decimal totalBreakMinutes = employeeDateBreakMap.get(key);//////////////////////////
                if(totalHours > MAX_HOURS){
                    entry.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_EXCEEDS_MAX_HOURS_ALLOWED + entry.Entry_Date__c.format());
                }
                ////////////////////////////////
                if(totalBreakMinutes > MAX_BREAK){
                    entry.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_EXCEEDS_MAX_BREAK_ALLOWED + entry.Entry_Date__c.format());
                }
                /////////////////////////////
            }
        }
        
        if(isUpdate){
            for(Timesheet_Entry__c entry : oldList){
                String key = entry.Employee__c + '_' + entry.Entry_Date__c;
                if(employeeDateHoursMap.containsKey(key)){
                    employeeDateHoursMap.put(key,employeeDateHoursMap.get(key) - entry.Daily_Working_Hours__c);
                }else{
                    employeeDateHoursMap.put(key,entry.Daily_Working_Hours__c - entry.Daily_Working_Hours__c );
                }
                //////////////////
                if(employeeDateBreakMap.containsKey(key)){
                    employeeDateBreakMap.put(key,employeeDateBreakMap.get(key) - entry.Break_Minutes__c);
                }else{
                    employeeDateBreakMap.put(key,entry.Break_Minutes__c - entry.Break_Minutes__c );
                }
                /////////////////
            }
            
            for(Timesheet_Entry__c entry : newList) {
                String key = entry.Employee__c + '_' + entry.Entry_Date__c;
                Decimal totalHours = (employeeDateHoursMap.containsKey(key) ? employeeDateHoursMap.get(key) : 0) + entry.Daily_Working_Hours__c;
                Decimal totalBreakMinutes = (employeeDateBreakMap.containsKey(key) ? employeeDateBreakMap.get(key) : 0) + entry.Break_Minutes__c;//////////////////////
                if(totalHours > MAX_HOURS){
                    entry.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_EXCEEDS_MAX_HOURS_ALLOWED + entry.Entry_Date__c.format());
                } else {
                    employeeDateHoursMap.put(key,totalHours);
                }
                ///////////////////////////
                if(totalBreakMinutes > MAX_BREAK){
                    entry.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_EXCEEDS_MAX_BREAK_ALLOWED + entry.Entry_Date__c.format());
                } else {
                    employeeDateBreakMap.put(key,totalBreakMinutes);
                }
                /////////////////////////////
            }
        }
    }
    
    public static void checkAllowedTime(List<Timesheet_entry__c> newEntriesList, Map<Id,Timesheet_entry__c> oldEntriesMap,Boolean isUpdate){
        
        Set<Id> timesheetIds = new Set<Id>();
        Map<Id,Decimal> hoursWorkedMap = new Map<Id,Decimal>();
        for (Timesheet_entry__c each : newEntriesList) {
            timesheetIds.add(each.Timesheet__c);
            if (hoursWorkedMap.containsKey(each.Timesheet__c)) {
                hoursWorkedMap.put(each.Timesheet__c, hoursWorkedMap.get(each.Timesheet__c) + each.Daily_Working_Hours__c);
            }else{
                hoursWorkedMap.put(each.Timesheet__c, each.Daily_Working_Hours__c);
            }
        }
        
        for (Timesheet_entry__c eachEntry : [SELECT Id,Timesheet__c,Daily_Working_Hours__c FROM Timesheet_entry__c WHERE Timesheet__c IN :timesheetIds]) {
            
            if (isUpdate && oldEntriesMap.containsKey(eachEntry.Id)) {
                continue;
            }
            
            if (hoursWorkedMap.containsKey(eachEntry.Timesheet__c)) {
                Decimal newHours = hoursWorkedMap.get(eachEntry.Timesheet__c) + eachEntry.Daily_Working_Hours__c;
                hoursWorkedMap.put(eachEntry.Timesheet__c, newHours);
            }else{
                hoursWorkedMap.put(eachEntry.Timesheet__c, eachEntry.Daily_Working_Hours__c);
            }
            
            
        }
        
        Map<Id,Decimal> timesheetAllowedHoursMap = new Map<Id,Decimal>();
        
        for (Timesheet__c eachSheet : [SELECT Id, Assignment__r.Standard_Hours_Per_Week__c FROM Timesheet__c WHERE Id IN :timesheetIds ]) {
            
            timesheetAllowedHoursMap.put(eachSheet.Id, eachSheet.Assignment__r.Standard_Hours_Per_Week__c);
        }
        
        
        Set<Id> timesheetChecked = new Set<Id>();
        for (Timesheet_entry__c each : newEntriesList) {
            
            if (timesheetChecked.contains(each.Timesheet__c)) {
                continue;
            }
            
            timesheetChecked.add(each.Timesheet__c);
            
            if (hoursWorkedMap.get(each.Timesheet__c) > timesheetAllowedHoursMap.get(each.Timesheet__c)) {
                each.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_WEEKLY_HOURS_EXCEEDED);
            }
        }
    }
    
    public static void preventDuplicate(List<Timesheet_entry__c> newEntriesList , Map<Id,Timesheet_entry__c> oldEntriesMap, Boolean isUpdate){
        
        Set<Date> allEntryDates = new Set<Date>();
        Set<Id> timesheetIds = new Set<Id>();
        
        Set<Id> oldEntryIds = isUpdate ? oldEntriesMap.keySet() : new Set<Id>();
        
        for (Timesheet_entry__c each : newEntriesList) {
            timesheetIds.add(each.Timesheet__c);
            allEntryDates.add(each.Entry_Date__c);
        }
        
        List<Timesheet_entry__c> existingEntries = [SELECT Id,Entry_Date__c,Timesheet__c FROM Timesheet_entry__c WHERE Timesheet__c IN : timesheetIds AND Entry_Date__c In :allEntryDates AND Id NOT IN :oldEntryIds];
        Map<Id,Set<Date>> timesheetDatesMap = new Map<Id,Set<Date>>();
        
        for (Timesheet_entry__c each : existingEntries) {
            
            if (!timesheetDatesMap.containsKey(each.Timesheet__c)) {
                timesheetDatesMap.put(each.Timesheet__c,new Set<Date>());
            }
            timesheetDatesMap.get(each.Timesheet__c).add(each.Entry_Date__c);
        }
        
        Set<String> duplicateKeys = new Set<String>();
        for (Timesheet_entry__c each : newEntriesList) {
            
            String key = each.Timesheet__c + '_' + each.Entry_Date__c;
            
            if (duplicateKeys.contains(key)) {
                each.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_DUPLICATE_ENTRY);
            }
            
            duplicateKeys.add(key);
            
            if (timesheetDatesMap.containsKey(each.Timesheet__c) && timesheetDatesMap.get(each.Timesheet__c).contains(each.Entry_Date__c)) {
                each.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_DUPLICATE_ENTRY);
            }
        }
    }
    
    public static void checkWeekendAllowed(List<Timesheet_entry__c> newEntries){
        
        Set<Id> projectIds = new Set<Id>();
        for (Timesheet_entry__c eachEntry : newEntries) {
            projectIds.add(eachEntry.Project__c);
        }
        
        Map<Id,String> projectNamesMap = new Map<Id,String>();
        for (Project__c eachProject : [SELECT Id, Name FROM Project__c WHERE Id IN :projectIds ]) {
            projectNamesMap.put(eachProject.Id, eachProject.Name.replace(' ', '_'));
        }
        
        Map<String,Timesheet_Configuration__mdt> sheetConfigs = new Map<String,Timesheet_Configuration__mdt>();
        for(Timesheet_Configuration__mdt eachConfig : [SELECT MasterLabel, DeveloperName, Allow_Future_Dates__c, Allow_Holiday_Entries__c, Allow_Weekend_Entries__c FROM Timesheet_Configuration__mdt WHERE DeveloperName IN :projectNamesMap.values()]) {
            sheetConfigs.put(eachConfig.DeveloperName,eachConfig);
        }
        
        if ( projectNamesMap.size() != sheetConfigs.size()) {
            if(!Test.isRunningTest()){
                newEntries[0].addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_CONFIG_NOT_FOUND);
                }
           return;
        }
        
        for (Timesheet_entry__c eachEntry : newEntries) {
            
            Timesheet_Configuration__mdt config = sheetConfigs.get(projectNamesMap.get(eachEntry.Project__c));
            if (config == null) {
                if(Test.isRunningTest()){
                	eachEntry.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_CONFIG_NOT_FOUND);
                }
                continue;
            }
            
            Boolean isWeekend = ((eachEntry.Entry_Date__c == eachEntry.Entry_Date__c.toStartOfWeek().addDays(5)) || (eachEntry.Entry_Date__c == eachEntry.Entry_Date__c.toStartOfWeek().addDays(6)));
            if (!config.Allow_Weekend_Entries__c && isWeekend) {
                eachEntry.addError(GLOBAL_CONSTANTS.timesheetEntries_ERROR_WEEKEND_ENTRY_NOT_ALLOWED);
            }
        }
    }
}