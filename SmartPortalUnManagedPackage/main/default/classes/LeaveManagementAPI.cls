/**
 * @description RESt API endpoint for Leave Management of and Employee
 * @createdDate - 07/09/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@RestResource(urlMapping = '/LeaveManagementAPI/*')
global with sharing class LeaveManagementAPI {
    
    class responseData {
        String successMessage;
        Integer totalLeavesAllowed;
        Integer totalLeavesRemaining;
        Integer totalLeavesPendingApproval;
        Integer totalLeavestypeCasual;
        Integer totalLeavestypeSick;
        Integer totalLeavestypePersonal;
        Integer userLeaveRequestsCount;
        List<Leave_Request__c> userLeaveRequests = new List<Leave_Request__c>();
    }
    
    class requestData {
        String employeeId;
        Boolean sendSummaryOnly;
    }
    
    @HttpPost
    global static void sendLeaveData() {
        
        Integer statusCode = 200;
        Integer errorCode = 400;
        try {
            requestData req = (requestData)JSON.deserialize(RestContext.request.requestBody.toString(), requestData.class);
            responseData res = new responseData();
            if(!String.isBlank(req.employeeId)){
                List<Contact> emp = [SELECt Id FROM Contact WHERE Id = :req.employeeId LIMIt 1];
                if (!emp.isEmpty()) {
                    res.successMessage = 'Processing';
                    res.totalLeavesAllowed = 0;
                    res.totalLeavesRemaining = 0;
                    res.totalLeavesPendingApproval = 0;
                    res.totalLeavestypeCasual = 0;
                    res.totalLeavestypeSick = 0;
                    res.totalLeavestypePersonal = 0;
                    res.userLeaveRequestsCount = 0;
                    List<Leave_Balance__c> leavebalance = [SELECt Id,Name,total_Leaves__c,Leaves_used__c,Remaining_Leaves__c,Employee__r.Name FROM Leave_Balance__c WHERE Employee__c = :req.employeeId LIMIt 1];
                    if (!leavebalance.isEmpty()) {
                        res.totalLeavesAllowed = leavebalance[0].total_Leaves__c != null ? Integer.valueOf(leavebalance[0].total_Leaves__c) : 0;
                        res.totalLeavesRemaining = leavebalance[0].Remaining_Leaves__c != null ? Integer.valueOf(leavebalance[0].Remaining_Leaves__c) : 0;
                    }else {
                        res.successMessage = 'Leave balance not found for the employee.';
                        generateResponse(res, errorCode);
                        return;
                    }
                    List<Leave_Request__c> leaveRequests = [SELECt Id,Name,Leave_Approver__r.Name,  Employee__r.Name, Start_Date__c,End_Date__c,Status__c,type__c,Number_of_Days__c,Reason__c,CreatedDate FROM Leave_Request__c WHERE Employee__c = :req.employeeId];
                    if (!leaveRequests.isEmpty()) {
                        for (Leave_Request__c eachRequest : leaveRequests) {
                            if(eachRequest.Status__c == 'Pending') {
                                res.totalLeavesPendingApproval += 1;
                            } else if (eachRequest.Status__c == 'Approved' && eachRequest.type__c == 'Casual') {
                                res.totalLeavestypeCasual += eachRequest.Number_of_Days__c != null ? Integer.valueOf(eachRequest.Number_of_Days__c) : 0;
                            } else if (eachRequest.Status__c == 'Approved' && eachRequest.type__c == 'Sick') {
                                res.totalLeavestypeSick += eachRequest.Number_of_Days__c != null ? Integer.valueOf(eachRequest.Number_of_Days__c) : 0;
                            } else if (eachRequest.Status__c == 'Approved' && eachRequest.type__c == 'Personal') {
                                res.totalLeavestypePersonal += eachRequest.Number_of_Days__c != null ? Integer.valueOf(eachRequest.Number_of_Days__c) : 0;
                            }
                            res.userLeaveRequestsCount += 1;
                        }
                        if(!req.sendSummaryOnly) {
                            res.userLeaveRequests = leaveRequests;
                            res.successMessage = 'Leave data retrieved successfully.';
                        }else {
                            res.successMessage = 'Leave summary retrieved successfully.';
                        }
                        generateResponse(res, statusCode);
                        return;
                    }else {
                        res.successMessage = 'No leave requests found for the employee.';
                        generateResponse(res, statusCode);
                        return;
                    }
                }else {
                    generateResponse('Employee not found.', errorCode);
                    return;
                }
            }else {
                generateResponse('Employee ID is required.', errorCode);
                return;
            }
        } catch(Exception e) {
            generateResponse(e.getMessage() + '___' + e.getStacktraceString(), errorCode);
        }
    }
    
    public static void generateResponse(Object messageObj, Integer statusCode) {
        RestContext.response.statusCode = statusCode;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(messageObj));
    }
}