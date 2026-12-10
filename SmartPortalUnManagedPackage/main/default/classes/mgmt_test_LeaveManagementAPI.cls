/**
* @description Test class for LeaveManagementAPI
* @createdDate - 11/11/2026
* @createdBy - Abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/

@isTest
private class mgmt_test_LeaveManagementAPI {
    
    @TestSetup
    static void setupData() {
        Account acc = new Account(Name = 'Test Company');
        insert acc;
        
        // Manager is the leave approver, so the manager needs an email too
        Contact manager = new Contact(
            FirstName = 'Test',
            LastName = 'Manager',
            AccountId = acc.Id,
            Email = 'abhay.sharma+mgr@codmsoftware.co.uk',
            Status__c = 'Active'
        );
        insert manager;
        
        Contact emp = new Contact(
            FirstName = 'Test',
            LastName = 'Leave Employee',
            AccountId = acc.Id,
            Email = 'abhay.sharma@codmsoftware.co.uk',
            Manager__c = manager.Id,           // use your own manager field if it's a custom one
            Status__c = 'Active'
        );
        insert emp;
        
        insert new Leave_Balance__c(Employee__c = emp.Id, total_Leaves__c = 20, Leaves_used__c = 4);
        
        insert new List<Leave_Request__c>{
            new Leave_Request__c(Employee__c = emp.Id, Leave_Approver__c = manager.Id, Start_Date__c = Date.today(), End_Date__c = Date.today(), Status__c = 'Pending',  type__c = 'Casual'),
                new Leave_Request__c(Employee__c = emp.Id, Leave_Approver__c = manager.Id, Start_Date__c = Date.today(), End_Date__c = Date.today().addDays(1), Status__c = 'Approved', type__c = 'Casual'),
                new Leave_Request__c(Employee__c = emp.Id, Leave_Approver__c = manager.Id, Start_Date__c = Date.today(), End_Date__c = Date.today(), Status__c = 'Approved', type__c = 'Sick'),
                new Leave_Request__c(Employee__c = emp.Id, Leave_Approver__c = manager.Id, Start_Date__c = Date.today(), End_Date__c = Date.today().addDays(2), Status__c = 'Approved', type__c = 'Personal')
                };
                    }
    // Helper : calls the API and returns the parsed response (plain string responses sit under 'raw')
    private static Map<String, Object> callAPI(String body) {
        RestRequest request = new RestRequest();
        RestResponse response = new RestResponse();
        request.requestUri = '/services/apexrest/LeaveManagementAPI/';
        request.httpMethod = 'POST';
        request.requestBody = Blob.valueOf(body);
        RestContext.request = request;
        RestContext.response = response;
        
        LeaveManagementAPI.sendLeaveData();
        
        Object parsed = JSON.deserializeUntyped(response.responseBody.toString());
        return (parsed instanceof Map<String, Object>)
            ? (Map<String, Object>) parsed
            : new Map<String, Object>{ 'raw' => parsed };
                }
    
    private static String body(Id empId, Boolean summaryOnly) {
        return JSON.serialize(new Map<String, Object>{ 'employeeId' => empId, 'sendSummaryOnly' => summaryOnly });
    }
    
    private static Id getEmpId() {
        return [SELECT Id FROM Contact WHERE LastName = 'Leave Employee' LIMIT 1].Id;
    }
    
    // Full data : balance, counts per type and the request list
    @isTest
    static void testFullData() {
        Map<String, Object> res = callAPI(body(getEmpId(), false));
        
        System.assertEquals(200, RestContext.response.statusCode, 'Status code should be 200');
        System.assertEquals('Leave data retrieved successfully.', res.get('successMessage'), 'Message mismatch');
        System.assertEquals(20, res.get('totalLeavesAllowed'), 'Total leaves mismatch');
        System.assertEquals(1, res.get('totalLeavesPendingApproval'), 'Pending count mismatch');
        System.assertEquals(0, res.get('totalLeavestypeCasual'), 'Casual days mismatch');
        System.assertEquals(1, res.get('totalLeavestypeSick'), 'Sick days mismatch');
        System.assertEquals(0, res.get('totalLeavestypePersonal'), 'Personal days mismatch');
        System.assertEquals(4, res.get('userLeaveRequestsCount'), 'Request count mismatch');
        System.assertEquals(4, ((List<Object>) res.get('userLeaveRequests')).size(), 'Request list should be returned');
    }
    
    // Summary only : counts without the request list
    @isTest
    static void testSummaryOnly() {
        Map<String, Object> res = callAPI(body(getEmpId(), true));
        
        System.assertEquals(200, RestContext.response.statusCode, 'Status code should be 200');
        System.assertEquals('Leave summary retrieved successfully.', res.get('successMessage'), 'Message mismatch');
        System.assertEquals(4, res.get('userLeaveRequestsCount'), 'Request count mismatch');
        System.assertEquals(0, ((List<Object>) res.get('userLeaveRequests')).size(), 'List should be empty');
    }
    
    // Balance exists but no leave requests
    @isTest
    static void testNoLeaveRequests() {
        delete [SELECT Id FROM Leave_Request__c];
        
        Map<String, Object> res = callAPI(body(getEmpId(), false));
        
        System.assertEquals(200, RestContext.response.statusCode, 'Status code should be 200');
        System.assertEquals('No leave requests found for the employee.', res.get('successMessage'), 'Message mismatch');
    }
    
    // No leave balance for the employee
    @isTest
    static void testNoLeaveBalance() {
        delete [SELECT Id FROM Leave_Balance__c];
        
        Map<String, Object> res = callAPI(body(getEmpId(), false));
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assertEquals('Leave balance not found for the employee.', res.get('successMessage'), 'Message mismatch');
    }
    
    @isTest
    static void testEmployeeNotFound() {
        Map<String, Object> res = callAPI(body('003000000000000AAA', false));
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assertEquals('Employee not found.', res.get('raw'), 'Message mismatch');
    }
    
    @isTest
    static void testEmployeeIdBlank() {
        Map<String, Object> res = callAPI(body(null, false));
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assertEquals('Employee ID is required.', res.get('raw'), 'Message mismatch');
    }
    
    // Catch block : malformed JSON
    @isTest
    static void testException() {
        Map<String, Object> res = callAPI('{"employeeId": invalid');
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assert(String.valueOf(res.get('raw')).contains('___'), 'Exception message and stack trace should be returned');
    }
}