/**
 * @description TriggerHandler for Timesheet Object Trigger
 * @createdDate - 11/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class TimesheetTriggerHandler {
    
    public static void preventApprovedDelete(List<Timesheet__c> timesheets){
        
        for(Timesheet__c sheet : timesheets){
            if(sheet.Status__c  == 'Approved'){
                sheet.addError(GLOBAL_CONSTANTS.timesheets_ERROR_APPROVED_TIMESHEET_DELETE);
            }
        }
    }
    
    public static void preventApprovedUpdate(List<Timesheet__c> timesheets ,Map<Id,Timesheet__c> newTimesheetsMap){
        
        for(Timesheet__c sheet : timesheets){
            if(sheet.Status__c  == 'Approved'){
                newTimesheetsMap.get(sheet.Id).addError(GLOBAL_CONSTANTS.timesheets_ERROR_APPROVED_TIMESHEET_UPDATE);
            }
        }
    }
    
    public static void timesheetValidations(List<Timesheet__c> newTimesheets, Map<Id,Timesheet__c> oldTimesheetsMap, Boolean isInsert, Boolean isUpdate){
        
        Set<String> newTimesheetKeys = new Set<String>();
        Set<Id> assignmentIds = new Set<Id>();
        Set<Id> employeeIds = new Set<Id>();
        Set<Date> allStartDates = new Set<Date>();
        for(Timesheet__c sheet : newTimesheets){
            if(sheet.Assignment__c != null){
                assignmentIds.add(sheet.Assignment__c);
            }
            if(sheet.Employee__c != null){
                employeeIds.add(sheet.Employee__c);
            }
            if(sheet.Week_Start_Date__c != null){
                allStartDates.add(sheet.Week_Start_Date__c);
            }
        }
        
        Map<Id,Timesheet__c> existingTimesheetsMap = new Map<Id,Timesheet__c>([SELECT Id, Employee__c, Assignment__c, Week_Start_Date__c FROM Timesheet__c WHERE Employee__c IN :employeeIds AND Week_Start_Date__c IN :allStartDates]);
        
        Map<Id,ProjectAssignment__c> assignmentsMap = new Map<Id,ProjectAssignment__c>([SELECT Id, Start_Date__c, End_Date__c FROM ProjectAssignment__c WHERE Id IN :assignmentIds]);
        
        for(Timesheet__c sheet : newTimesheets){
            if(sheet.Week_Start_Date__c.addDays(6) < assignmentsMap.get(sheet.Assignment__c).Start_Date__c || sheet.Week_Start_Date__c > assignmentsMap.get(sheet.Assignment__c).End_Date__c){
                sheet.addError(GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_UNASSIGNED_WEEK);
            }
        }
        
        
        for(Timesheet__c sheet : newTimesheets){
            
            String key = String.valueOf(sheet.Employee__c) + '-' +
                String.valueOf(sheet.Assignment__c) + '-' +
                String.valueOf(sheet.Week_Start_Date__c);
            
            if (newTimesheetKeys.contains(key)) {
                sheet.addError(GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_DUPLICATE);
            } else {
                newTimesheetKeys.add(key);
            }
            if(isInsert || (isUpdate && (sheet.Week_Start_Date__c != oldTimesheetsMap.get(sheet.Id).Week_Start_Date__c || sheet.Assignment__c != oldTimesheetsMap.get(sheet.Id).Assignment__c || sheet.Employee__c != oldTimesheetsMap.get(sheet.Id).Employee__c))){
                for(Timesheet__c existingSheet : existingTimesheetsMap.values()){
                    if(existingSheet.Employee__c == sheet.Employee__c && existingSheet.Week_Start_Date__c == sheet.Week_Start_Date__c && existingSheet.Assignment__c == sheet.Assignment__c){
                        sheet.addError(GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_DUPLICATE);
                    }
                }
            }
        }
    }
}