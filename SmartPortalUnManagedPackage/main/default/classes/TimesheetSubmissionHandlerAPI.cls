/**
 * @description REST API endpoint to submit and save Timesheets.
 * @createdDate - 20/07/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@RestResource(urlMapping ='/TimesheetSubmissionHandlerAPI/*')
global with sharing class TimesheetSubmissionHandlerAPI {
    
    /**
     * @description Wrapper Class for RestRequest
     */
    class sheetEntry{
        String entryId;
        Date entryDate;
        // Time entryStartTime;
        String entryStartTime;
        // Time entryFinishTime;
        String entryFinishTime;
        Decimal entryBreakMinutes;
    }
    class timesheet{
        
        String timesheetId;
        String assignmentId;
        String employeeId;
        String projectId;
        Date weekStartDate;
        String TimesheetStatus;
        Boolean isZeroTimesheet;
        Boolean isStandardTimesheet;
        List<sheetEntry> allEntries= new List<sheetEntry>();
        
    }
    private class ResponseWrapper {
        Boolean success;
        String message;
        String timesheetId;
        String timesheetStatus;
        String assignmentId;
        String projectId;
        String employeeId;
        Date weekStartDate;
        Integer entriesSaved;
        Integer entriesCreated;
        Integer entriesUpdated;
        Boolean submitted;
    }
    
    /**
     * @description POST METHOD for Timesheet Submitting
     */
    @HttpPost
    global static void TimesheetSubmission() {
        
        try {
            
            
            /**
             * @description RestRequest mapping to timesheet wrapper Class and checking blank Ids for Project,Assignment,Employee
             */
            timesheet Req = (timesheet)JSON.deserialize(RestContext.request.requestBody.toString(),timesheet.class);
            
            if (String.isBlank(Req.assignmentId)||String.isBlank(Req.employeeId)||String.isBlank(Req.projectId)) {
                
                RestContext.Response.statusCode = 400;
                RestContext.Response.responseBody = Blob.valueOf(JSON.serialize('Bad Request With Blank Details'));
                return;
            }
            
            
            /**
             * @description Fetching Project,Assignment,Employee Records from Database to check if they exist in Database
             */
            List<ProjectAssignment__c> contract = [SELECT Id,Name,Employee__c,Project__c FROM ProjectAssignment__c WHERE Id = :Req.assignmentId LIMIT 1];
            List<Project__c> project = [SELECT Id,Name,Project_Manager__c FROM Project__c WHERE Id=:Req.projectId LIMIT 1];
            List<Contact> EMP = [SELECT Id,Name FROM Contact WHERE Id=:Req.employeeId LIMIT 1];
            if (contract.isEmpty()||project.isEmpty()||EMP.isEmpty()) {
                
                RestContext.Response.statusCode = 400;
                RestContext.Response.responseBody = Blob.valueOf(JSON.serialize('Records Not Found In Database'));
                return;
                
            }else if(contract[0].Employee__c != Req.employeeId || contract[0].Project__c != Req.projectId){
                RestContext.Response.statusCode = 400;
                RestContext.Response.responseBody = Blob.valueOf(JSON.serialize('Assignment,Project,Employee Details Do Not Match'));
                return;
            }
            
            
            /**
             * @description Creating Timesheet Record if it already doesn't exists
             */
            String timesheetStatus = 'Saved';
            Timesheet__c thisWeekTimesheet = new Timesheet__c();
            Boolean isTimesheetNew = false;
            if (!String.isBlank(Req.timesheetId)) {
                List<Timesheet__c>  existingTimesheet = [SELECT Id FROM Timesheet__c WHERE Id= :Req.timesheetId LIMIT 1];
                if (!existingTimesheet.isEmpty()) {
                    thisWeekTimesheet.Id = Req.timesheetId;
                }
            }else {
                thisWeekTimesheet.Assignment__c = contract[0].Id;
                thisWeekTimesheet.Employee__c = EMP[0].Id;
                thisWeekTimesheet.Week_Start_Date__c = Req.weekStartDate;
                thisWeekTimesheet.Status__c = 'Draft';
                thisWeekTimesheet.project__c = project[0].Id;
                thisWeekTimesheet.Timesheet_Approver__c = project[0].Project_Manager__c;
                isTimesheetNew = true;
                
            }
            
            
            /**
             * @description Inserting New Timesheet Record
             */
            try {
                
                if (isTimesheetNew) {
                    insert thisWeekTimesheet;
                    timesheetStatus = 'Saved';
                }
                
            } catch (Exception e) {
                
                RestContext.Response.statusCode = 400;
                RestContext.Response.responseBody = Blob.valueOf(JSON.serialize('ERROR__timesheet_upsert____MESSAGE:::'+e.getMessage()+'_____LINE:::'+e.getLineNumber()+'_____CAUSE:::'+e.getCause()));
                return;
                
            }
            
            
            /**
             * @description Creating Timesheet entry Records
             */
            set<Id> allEntriesIds = new Set<Id>();
            List<Timesheet_entry__c>  AllEntriesToUpsert = new List<Timesheet_entry__c>();
            List<Timesheet_entry__c> existingEntries = new List<Timesheet_entry__c>();
            for (sheetEntry each : Req.allEntries) {
                if (!String.isBlank(each.entryId)) {
                    allEntriesIds.add(each.entryId);
                }
            }
            
            
            /**
             * @description Return if Timesheet_entry Ids don't Exist
             */
            if (!allEntriesIds.isEmpty()) {
                
                existingEntries = [SELECT Id FROM Timesheet_entry__c WHERE Id IN :allEntriesIds];
                if (existingEntries.size() != allEntriesIds.size()) {
                    if (isTimesheetNew) {
                        delete thisWeekTimesheet;
                    }
                    RestContext.Response.statusCode = 400;
                    RestContext.Response.responseBody = Blob.valueOf(JSON.serialize('error no existing entries'));
                    return;
                    
                }
                
            }
            
            
            /**
             * @description Map Request Data in Timesheet entry Records
             */
            for (sheetEntry each : Req.allEntries) {
                Timesheet_entry__c  Entry = new Timesheet_entry__c();
                if (!String.isBlank(each.entryId)) {
                    for (Timesheet_entry__c eachExistingEntry : existingEntries) {
                        if (eachExistingEntry.Id == each.entryId) {
                            Entry.Id = each.entryId;
                        }
                        
                    }
                }
                if (Entry.Id == null) {
                    Entry.Timesheet__c = thisWeekTimesheet.Id;
                }
                Entry.Employee__c = Req.employeeId;
                Entry.Project__c = Req.projectId;
                Entry.Entry_Date__c = each.entryDate;
                Entry.Start_Time__c = parseTime(each.entryStartTime);
                Entry.Finish_Time__c = parseTime(each.entryFinishTime);
                Entry.Break_Minutes__c = each.entryBreakMinutes;
                
                AllEntriesToUpsert.add(Entry);
                
            }
            
            
            /**
             * @description Upserting Timesheet entry Records
             */
            try {
                upsert AllEntriesToUpsert;
            } catch (Exception e) {
                if (isTimesheetNew) {
                    delete thisWeekTimesheet;
                }
                RestContext.Response.statusCode = 400;
                RestContext.Response.responseBody = Blob.valueOf(JSON.serialize('ERROR__entries_upsert____MESSAGE:::'+e.getMessage()+'_____LINE:::'+e.getLineNumber()+'_____CAUSE:::'+e.getCause()));
                return;
                
            }
            
            
            /**
             * @description Updating Timesheet Record Status
             */
            if (Req.TimesheetStatus == 'Submitted') {
                
                Timesheet__c updatingSheet = [SELECT Id,Status__c,Submitted_DateTime__c,Timesheet_Approver__c FROM Timesheet__c WHERE Id = :thisWeekTimeSheet.Id];
                
                updatingSheet.Status__c = Req.TimesheetStatus;
                updatingSheet.Submitted_DateTime__c = datetime.now();
                updatingSheet.Timesheet_Approver__c = project[0].Project_Manager__c;
                try {
                    update updatingSheet;
                    timesheetStatus = 'Submitted';
                    
                }
                catch (Exception e) {
                    RestContext.Response.statusCode = 400;
                    RestContext.Response.responseBody = Blob.valueOf(JSON.serialize('ERROR__timesheet_Status_Update____MESSAGE:::'+e.getMessage()+'_____LINE:::'+e.getLineNumber()+'_____CAUSE:::'+e.getCause()));
                    return;
                }
            }
            
            
            
            /**
             * @description Updating Timesheet Record Status
             */
            ResponseWrapper response = new ResponseWrapper();
            
            response.success = true;
            response.message = 'Timesheet '+ timesheetStatus +' successfully.';
            response.timesheetId = thisWeekTimesheet.Id;
            response.timesheetStatus = Req.TimesheetStatus;
            response.assignmentId = Req.assignmentId;
            response.projectId = Req.projectId;
            response.employeeId = Req.employeeId;
            response.weekStartDate = Req.weekStartDate;
            response.entriesSaved = AllEntriesToUpsert.size();
            response.entriesCreated = AllEntriesToUpsert.size() - allEntriesIds.size();
            response.entriesUpdated = allEntriesIds.size();
            response.submitted = (thisWeekTimesheet.Status__c == 'Submitted');
            
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize(response));
            
        } catch (Exception e) {
            RestContext.response.statusCode = 400;
            RestContext.Response.responseBody = Blob.valueOf(JSON.serialize('ERROR:::'+ e.getMessage()+'____LINE NO:::'+e.getLineNumber()+'____'+e.getCause()));
            
        }
        
    }
    
    public static Time parseTime(String timeStr) {
        if (String.isBlank(timeStr)) return null;
        
        List<String> parts = timeStr.split(':');
        Integer hours   = Integer.valueOf(parts[0]);
        Integer minutes = Integer.valueOf(parts[1]);
        Integer seconds = (parts.size() ==3 ? Integer.valueOf(parts[2]) : 0);
        
        return Time.newInstance(hours, minutes, seconds, 0);
    }
    
}