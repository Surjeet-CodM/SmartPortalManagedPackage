/**
* @description Service class handling business logic for Leave Request API.
* @createdDate - 22/05/2026
* @createdBy - Avantika Dataulia
* @LastModifiedDate -
* @LastModifiedBy -
*/
public with sharing class LeaveRequestService {
    /**
* @description - The method inserts the leave record. Also checks for probable errors and handle the exception as well.
* Also calls, Aprproval process to sent the leave req created for approval.
* @parame Start_Date__c - date
* @parame End_Date__c - date
* @parame Type__c - picklist(Sick, Casual, Personal)
* @parame Reason__c - string
*/
    public static LeaveRequestWrapper.LeaveResponse createLeaveRequest(LeaveRequestWrapper.LeaveRequest requestData) {
        LeaveRequestWrapper.LeaveResponse response = new LeaveRequestWrapper.LeaveResponse();
        
        //handling null pointer exception
        if(requestData.employeeCode == null){
            response.message = System.Label.EmployeeIdMissing;
        } else{
            
            Contact approverid = [SELECT Manager__c FROM Contact WHERE Id =: requestData.employeeCode LIMIT 1];
            
            // create a leave record in leave request object
            Leave_Request__c leaveReq = new Leave_Request__c();
            leaveReq.Start_Date__c = requestData.startDate;
            leaveReq.End_Date__c = requestData.endDate;
            leaveReq.Type__c = requestData.leaveType;
            leaveReq.Reason__c = requestData.reason;
            leaveReq.Employee__c = requestData.employeeCode;
            leaveReq.Status__c = 'Pending';
            leaveReq.Leave_Approver__c = approverid.Manager__c;
            
            if(requestData.startDate == requestData.endDate){
                leaveReq.Duration_Type_Start_Date__c = requestData.startDuration;
            }
            else{
                leaveReq.Duration_Type_Start_Date__c = requestData.startDuration;
                leaveReq.Duration_Type_End_Date__c = requestData.endDuration;
            }
            try{
                insert leaveReq;
                response.message = System.Label.LeaveRequestCreated;   ///isko change karna h - changed 9 june 2026
                
            }
            catch(DmlException e){
                EventLogger.errorLog(e, 'LeaveRequestService', 'createLeaveRequest', 'High', leaveReq.Id );
                response.message = 'Error: ' + e.getMessage();
                System.debug(e.getlinenumber() + e.getMessage());   // return null;
            }
        }
        return response;
    }
}