/**
 * @description REST API ENDPOINT FOR APPROVAL OF LEAVE REQUESTS AND TIMESHEETS
 * @createdDate - 23/07/2026
 * @createdBy - abhay
 *
 */
@RestResource (urlMapping = '/ApprovalsAPI/*')
global with sharing class ApprovalsAPI {
    
    class RecordsData{
        
        List<Leave_Request__c> listOfLeaves;
        List<Timesheet__c> listOfTimesheets;
        Integer noOfTimesheets;
        Integer noOfLeaveRequests;
        
    }
    
    class UpdateResponse {
        Boolean success;
        String message;
    }
    
    @HttpPost
    global static void approvalsAction(){
        
        try {
            
            // RETURN IF REST REQUEST IS BLANK
            if (String.isBlank(RestContext.request.requestBody.toString())) {
                createResponse(false,'Rest Request is Blank',400);
                return;
            }
            
            // CREATE A MAP OF REST REQUEST
            Map<String,Object> ReqMap= (Map<String,Object>)JSON.deserializeUntyped(RestContext.request.requestBody.toString());
            
            // RETURN IF MAP IS EMPTY
            if (ReqMap.isEmpty()) {
                createResponse(false,'Request Map is Empty',400);
                return;
            }
            
            if (((Boolean)ReqMap.get('GET_DATA')) == true) {
                
                //RETURN IF ID OR DESIGNATION ARE BLANK
                if (String.isBlank(((String)ReqMap.get('employeeId'))) || String.isBlank(((String)ReqMap.get('employeeDesignation')))) {
                    createResponse(false,'ID or DESIGNATION cannot be blank',400);
                    return;
                }
                
                String contactId = (String)ReqMap.get('employeeId');
                String contactDesignation = (String)ReqMap.get('employeeDesignation');
                
                List<Contact> managerEmployee = [SELECT Id,Name,Designation__c,Work_Department__c 
                                                // FROM Contact WHERE Id = :contactId AND Work_Department__c IN ('Management','Administration','Human Resources') 
                                                FROM Contact WHERE Id = :contactId AND Work_Department__c = 'Management' 
                                                // AND Designation__c IN ('Manager','Assistant Manager','Technical Manager','Team Lead','HR','CEO')
                                                AND Designation__c IN ('Manager','Assistant Manager','Technical Manager','Team Lead')
                                                LIMIT 1];
                //RETURN IF NO CONTACT EXISTS
                if (managerEmployee.isEmpty()) {
                    createResponse(false,'No Such Manager Exists',404);
                    return;
                }
                
                RecordsData ResObj =  new RecordsData();
                
                //FETCH RECORDS ASSIGNED TO THE MANAGER
                ResObj.listOfLeaves  = [SELECT Id, Name, Status__c,Employee__r.Name,
                                        Employee__r.Employee_Code__c,Employee__r.Work_Department__c, 
                                        Leave_Approver__r.Name,Start_Date__c, End_Date__c,
                                        Type__c, Reason__c, CreatedDate 
                                        FROM Leave_Request__c
                                        WHERE Leave_Approver__c = :managerEmployee[0].Id AND Status__c IN ('Rejected','Pending','Approved')
                    ORDER BY LastModifiedDate DESC
                    LIMIT 3000];
                
                ResObj.listOfTimesheets = [SELECT Id, Name, Status__c,Submitted_DateTime__c,Week_Start_Date__c,
                                    Week_End_Date__c,Weekly_Working_Hours__c,CreatedDate, 
                                    Timesheet_Approver__r.Name,Employee__r.Name,
                                    Assignment__r.Name,Assignment__r.Standard_Hours_Per_Week__c,Assignment__r.Project__r.Name
                                    FROM Timesheet__c
                                    WHERE Timesheet_Approver__c = :managerEmployee[0].Id AND Status__c IN ('Submitted','Pending For Approval','Approved','Rejected')
                    ORDER BY LastModifiedDate DESC
                    LIMIT 3000];
                
                //RETURN IF NO RECORDS ARE ASSIGNED TO THE MANAGER
                if (ResObj.listOfLeaves.isEmpty() && ResObj.listOfTimesheets.isEmpty()) {
                    createResponse(false,'No Records Assigned to Manager',200);
                    return;
                }
                
                ResObj.noOfTimesheets = ResObj.listOfTimesheets.size();
                ResObj.noOfLeaveRequests = ResObj.listOfLeaves.size();
                RestContext.response.statusCode = 200;
                RestContext.response.responseBody = Blob.valueOf(JSON.serialize(ResObj));
                // RestContext.response.responseBody = Blob.valueOf(String.valueOf((JSON.serialize(ResObj)).length()));
                
                return;
                
            }
        } catch (Exception e) {
            
            RestContext.response.statusCode = 400;
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize('ERROR__main_catch:::::'+e.getMessage()+'_____LINE::::'+e.getLineNumber()+'___'+e.getCause()));
            return;
            
        }
        
        
        ///////////////////////////////////////////////////////////////////////////////////////////////////////////
        
        
        
        try {
            
            UpdateResponse res = new UpdateResponse();
            res.success = false;
            
            // RETURN IF REST REQUEST IS BLANK
            if (String.isBlank(RestContext.request.requestBody.toString())) {
                createResponse(false,'Rest Request is Blank',400);
                return;
            }
            
            // CREATE A MAP OF REST REQUEST
            Map<String,Object> ReqMap = (Map<String,Object>)JSON.deserializeUntyped(RestContext.request.requestBody.toString());
            
            // RETURN IF MAP IS EMPTY
            if (ReqMap.isEmpty()) {
                createResponse(false,'Request Map is Empty',400);
                return;
            }
            
            // RETURN IF REQUEST CONTAINS BLANK DATA
            if (String.isblank(((String)ReqMap.get('employeeId'))) || String.isblank(((String)ReqMap.get('recordObject'))) || String.isblank(((String)ReqMap.get('recordId'))) || String.isblank(((String)ReqMap.get('updatedStatus')))) {
                createResponse(false,'Missing Detials',400);
                return;
            }
            
            //STORE REQMAP VALUES IN VARIABLES
            String managerId = (String)ReqMap.get('employeeId');
            String recordId = (String)ReqMap.get('recordId');
            String newStatus = (String)ReqMap.get('updatedStatus');
            String objectType = (String)ReqMap.get('recordObject');
            
            //RETURN IF INCORRECT OBJECT TYPE
            if (objectType != 'Timesheet__c' && objectType != 'Leave_Request__c') {
                createResponse(false,'Incorrect Object Type',400);
                return;
            }
            
            // UPDATE TIMESHEET RECORD
            if(objectType == 'Timesheet__c'){
                
                List<Timesheet__c> sheetToUpdate = [SELECT Id,Name,Status__c FROM Timesheet__c WHERE Timesheet_Approver__c =:managerId AND Id = :recordId LIMIT 1];
                
                //RETURN IF NO SUCH TIMESHEET EXISTS OR GIVEN STATUS IS INVALID
                if (sheetToUpdate.isEmpty()) {
                    createResponse(false,'Record Not Found',404);
                    return;
                }
                if ((newStatus == 'Rejected' || newStatus == 'Approved') && sheetToUpdate[0].Status__c != newStatus) {
                    
                    sheetToUpdate[0].Status__c = newStatus;
                }else {
                    createResponse(false,'The provided value is not allowed.',400);
                    return;
                }
                
                // UPDATE AND SEND RESPONSE IF UPDATED SUCCESSFULLY
                try {
                    update sheetToUpdate;
                    List<Timesheet__c> checkingRequest = [SELECT Id,Status__c FROM Timesheet__c WHERE Id = :sheetToUpdate[0].Id] ;
                    if (!checkingRequest.isEmpty() &&  checkingRequest[0].Status__c == newStatus) {
                        createResponse(true,'Record status updated successfully.',200);
                        return;
                    }
                } catch (Exception e) {
                    RestContext.response.statusCode = 400;
                    RestContext.response.responseBody = Blob.valueOf(JSON.serialize('ERROR:::::'+e.getMessage()+'_____LINE::::'+e.getLineNumber()+'___'+e.getCause()));
                    return;
                }
            }
            
            // UPDATE LEAVE REQUEST RECORD
            if(objectType == 'Leave_Request__c'){
                
                List<Leave_Request__c> requestToUpdate = [SELECT Id,Name,Status__c FROM Leave_Request__c WHERE Leave_Approver__c =:managerId AND Id = :recordId LIMIT 1];
                
                //RETURN IF NO SUCH TIMESHEET EXISTS OR GIVEN STATUS IS INVALID
                if (requestToUpdate.isEmpty()) {
                    createResponse(false,'Record Not Found',404);
                    return;
                }
                if ((newStatus == 'Rejected' || newStatus == 'Approved') && requestToUpdate[0].Status__c != newStatus) {
                    
                    requestToUpdate[0].Status__c = newStatus;
                }else {
                    createResponse(false,'The provided value is not allowed.',400);
                    return;
                }
                
                // UPDATE AND SEND RESPONSE IF UPDATED SUCCESSFULLY
                try {
                    update requestToUpdate;
                    List<Leave_Request__c> checkingRequest = [SELECT Id,Status__c FROM Leave_Request__c WHERE Id = :requestToUpdate[0].Id] ;
                    if (!checkingRequest.isEmpty() &&  checkingRequest[0].Status__c == newStatus) {
                        
                        createResponse(true,'Record status updated successfully.',200);
                        return;
                    }
                } catch (Exception e) {
                    RestContext.response.statusCode = 400;
                    RestContext.response.responseBody = Blob.valueOf(JSON.serialize('ERROR:::::'+e.getMessage()+'_____LINE::::'+e.getLineNumber()+'___'+e.getCause()));
                    return;
                }
            }
            //CREATE FINAL UNSUCCESSFUL RESPONSE IF METHOD FALLS THROUGH
            createResponse(false,'Unable to update record status.',400);
            
        } catch (Exception e) {
            RestContext.response.statusCode = 400;
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize('ERROR__main_catch:::::'+e.getMessage()+'_____LINE::::'+e.getLineNumber()+'___'+e.getCause()));
        }
        
    }
    
    static void createResponse(Boolean status,String msg,Integer code) {
        
        UpdateResponse res = new UpdateResponse();
        res.success = status;
        res.message = msg;
        RestContext.response.statusCode = code != null ? code : 400;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(res));
        
    }
}