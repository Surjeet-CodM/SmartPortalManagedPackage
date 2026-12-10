/**
 * @description REST API endpoint for Timesheet History of an Employee
 * @createdDate - 08/09/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@RestResource(urlMapping = '/TimesheetsHistoryAPI/*')

global with sharing class TimesheetsHistoryAPI {
    
    class responseData {
        String successMessage;
        Integer noOfAvailableTimesheets;
        Integer noOfApprovedTimesheets;
        Integer noOfRejectedTimesheets;
        Integer noOfPendingTimesheets;
        Integer totalTimesheetsFetched;
        Integer pageSize;
        Boolean hasNextPage;
        DateTime nextCursorDate;
        String nextCursorId;
        DateTime previousCursorDate;
        String previousCursorId;
        List<Timesheet__c> timesheets = new List<Timesheet__c>();
    }
    
    class requestData {
        Boolean pageActionPrevious;
        Boolean pageActionNext;
        String employeeId;
        String status;
        Integer pageSize;
        String assignmentId;
        String search;
        String cursorRecordId;
        Datetime cursorCreatedDate;
    }
    
    @HttpPost
    global static void sendTimesheetHistory() {
        
        Integer statusCode = 200;
        Integer errorCode = 400;
        
        try {
            
            requestData req = (requestData)JSON.deserialize(RestContext.request.requestBody.toString(), requestData.class);
            responseData res = new responseData();
            
            if(!String.isBlank(req.employeeId)) {
                
                List<Contact> emp = [SELECT Id FROM Contact WHERE Id = :req.employeeId LIMIT 1];
                
                if(!emp.isEmpty()) {
                    
                    String employeeId = emp[0].Id;
                    String assignmentId = req.assignmentId;
                    String cursorRecordId = req.cursorRecordId;
                    Datetime cursorCreatedDate = req.cursorCreatedDate;
                    String sheetStatus = req.status;
                    if (req.pageActionNext) {
                        req.pageActionPrevious = false;
                    }else if(req.pageActionPrevious){
                        req.pageActionNext = false;
                    }
                    
                    // Constructing the dynamic SOQL query based on the provided filters
                    String whereCondition = ' Employee__c = :employeeId ';
                    String sortOrder = ' ORDER BY CreatedDate DESC, Id DESC ';
                    String searchValue = '%' + req.search + '%';
                    
                    if(!String.isBlank(assignmentId)) { whereCondition += ' AND Assignment__c = :assignmentId ';}
                    if(!String.isBlank(req.search)) {whereCondition += ' AND (Assignment__r.Project__r.Name LIKE :searchValue) ';}
                    if(!String.isBlank(req.status)) {whereCondition += ' AND (Status__c = :sheetStatus) ';}
                    if(req.pageActionNext && req.cursorCreatedDate != null && req.cursorRecordId != null) {
                        whereCondition += ' AND (CreatedDate < :cursorCreatedDate OR (CreatedDate = :cursorCreatedDate AND Id < :cursorRecordId)) ';
                    }
                    if (req.pageActionPrevious && req.cursorCreatedDate != null && req.cursorRecordId != null) {
                        whereCondition += ' AND (CreatedDate > :cursorCreatedDate OR (CreatedDate = :cursorCreatedDate AND Id > :cursorRecordId)) ';
                        sortOrder = ' ORDER BY CreatedDate ASC, Id ASC ';
                        
                    }
                    
                    // Fetch one extra record to determine if more records exist for another page
                    res.pageSize = req.pageSize != null ? req.pageSize : 10;
                    if(res.pageSize < 1) {res.pageSize = 10;}
                    if(res.pageSize > 100) {res.pageSize = 100;}
                    Integer queryLimit = res.pageSize + 1;
                    
                    String timesheetQuery = 'SELECT Id, Name, Employee__c, Assignment__c, Assignment__r.Name,Assignment__r.Project__r.Name, Assignment__r.Project__r.Account__r.Name, Week_Start_Date__c, Week_End_Date__c, Status__c,Weekly_Working_Hours__c,Total_Break_Minutes__c,Submitted_DateTime__c,Approved_DateTime__c,Timesheet_Approver__r.Name,Paid_Date__c,Comments__c,CreatedDate FROM Timesheet__c WHERE '+whereCondition+' '+sortOrder+' LIMIT :queryLimit';
                    system.debug('LINE:::: ' + timesheetQuery);
                    List<Timesheet__c> tmpTimesheetsList = Database.query(timesheetQuery);
                    List<Timesheet__c> timesheets = new List<Timesheet__c>();
                    
                    /////////////////////// RESPONSE MAPPING ///////////////////////
                    List<Timesheet__c> allTimesheets = [SELECT Id FROM Timesheet__c WHERE Employee__c = :req.employeeId];
                    List<Timesheet__c> approvedTimesheets = [SELECT Id FROM Timesheet__c WHERE Employee__c = :req.employeeId AND Status__c = 'Approved'];
                    List<Timesheet__c> rejectedTimesheets = [SELECT Id FROM Timesheet__c WHERE Employee__c = :req.employeeId AND Status__c = 'Rejected'];
                    List<Timesheet__c> pendingTimesheets = [SELECT Id FROM Timesheet__c WHERE Employee__c = :req.employeeId AND Status__c = 'Pending For Approval'];
                    
                    res.noOfAvailableTimesheets = allTimesheets.size();
                    res.noOfApprovedTimesheets = approvedTimesheets.size();
                    res.noOfRejectedTimesheets = rejectedTimesheets.size();
                    res.noOfPendingTimesheets = pendingTimesheets.size();
                    // Check for additional records
                    if(tmpTimesheetsList.size() > res.pageSize) {
                        res.hasNextPage = true;
                        tmpTimesheetsList.remove(tmpTimesheetsList.size() - 1);
                    }else if (req.pageActionPrevious) {res.hasNextPage = true;
                    } else {res.hasNextPage = false;}
                    
                    if(req.pageActionPrevious){
                        for (Integer i = (tmpTimesheetsList.size()-1); (i >= 0 && i < tmpTimesheetsList.size()) ; i--) {
                            timesheets.add(tmpTimesheetsList[i]);
                        }
                    }else {
                        timesheets = tmpTimesheetsList;
                    }
                    // assign the timesheet list after removing one extra fetched record
                    res.timesheets = timesheets;
                    res.totalTimesheetsFetched = timesheets.size();
                    //generate the cursor for the next page
                    if(res.hasNextPage && !res.timesheets.isEmpty()) {
                        Timesheet__c lastTimesheet = res.timesheets[res.timesheets.size() - 1];
                        res.nextCursorDate = lastTimesheet.CreatedDate;
                        res.nextCursorId = String.valueOf(lastTimesheet.Id);
                    }
                    if (req.pageActionNext || req.pageActionPrevious) {
                        res.previousCursorDate = res.timesheets[0].CreatedDate;
                        res.previousCursorId = String.valueOf(res.timesheets[0].Id);
                    }
                    if(!res.timesheets.isEmpty()) {res.successMessage = 'Timesheet history retrieved successfully.';
                    } else {res.successMessage = 'No timesheets found matching the specified criteria.';}
                    
                    generateResponse(res, statusCode);
                    return;
                } else {
                    generateResponse('Employee not found.', errorCode);
                    return;
                }
            } else {
                generateResponse('Employee ID is required.', errorCode);
                return;
            }
        } catch(Exception e) {
            generateResponse(e.getMessage() + '___' + e.getStackTraceString(), errorCode);
        }
    }
    
    public static void generateResponse(Object messageObj, Integer statusCode) {
        
        RestContext.response.statusCode = statusCode;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(messageObj));
    }
}