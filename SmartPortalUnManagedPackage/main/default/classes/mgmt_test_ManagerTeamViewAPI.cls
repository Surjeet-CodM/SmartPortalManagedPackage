/**
* @description Test class for ManagerTeamViewAPI
* @createdDate - 12/11/2026
* @createdBy - Abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/
@isTest
private class mgmt_test_ManagerTeamViewAPI {
    
    private static Contact createContact(String department, String designation) {
        Contact con = new Contact(
            LastName = 'Test Employee',
            Work_Department__c = department,
            Designation__c = designation,
            Status__c = 'Active'
        );
        insert con;
        return con;
    }
    
    private static void setupRestRequest(String employeeId) {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestUri = '/services/apexrest/ManagerTeamViewAPI/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(
            JSON.serialize(new Map<String, String>{
                'employeeId' => employeeId
                    })
        );
        
        RestContext.request = req;
        RestContext.response = res;
    }
    
    private static void createTeamAssignment(
        Id managerId,
        Id employeeId,
        Id projectId
    ) {
        ProjectAssignment__c assignment = new ProjectAssignment__c(
            Assignment_Manager__c = managerId,
            Employee__c = employeeId,
            Project__c = projectId,
            Start_Date__c = Date.today(),
            End_Date__c = Date.today().addMonths(3),
            Standard_Hours_Per_Week__c = 45
        );
        
        insert assignment;
    }
    
    private static void verifyStatus(
        String managerId,
        String employeeId,
        String expectedStatus
    ) {
        setupRestRequest(managerId);
        
        ManagerTeamViewAPI.getManagerTeam();
        
        System.assertEquals(200, RestContext.response.statusCode);
        
        Map<String, Object> response = (Map<String, Object>)
            JSON.deserializeUntyped(
                RestContext.response.responseBody.toString()
            );
        
        List<Object> members = (List<Object>) response.get('teamMembers');
        
        Boolean found = false;
        
        for (Object member : members) {
            Map<String, Object> memberData = (Map<String, Object>) member;
            
            if (memberData.get('employeeId') == employeeId) {
                System.assertEquals(
                    expectedStatus,
                    memberData.get('employeeStatus')
                );
                found = true;
            }
        }
        
        System.assert(found, 'Employee should exist in manager team.');
    }
    
    @isTest
    static void testMissingManagerId() {
        
        setupRestRequest('');
        
        Test.startTest();
        ManagerTeamViewAPI.getManagerTeam();
        Test.stopTest();
        
        System.assertEquals(400, RestContext.response.statusCode);
        System.assert(
            RestContext.response.responseBody.toString().contains(
                'Manager record ID is required.'
            )
        );
    }
    
    @isTest
    static void testInvalidManagerDepartment() {
        
        Contact employee = createContact(
            'Development',
            'Salesforce Administrator'
        );
        
        setupRestRequest(employee.Id);
        
        Test.startTest();
        ManagerTeamViewAPI.getManagerTeam();
        Test.stopTest();
        
        System.assertEquals(400, RestContext.response.statusCode);
        System.assert(
            RestContext.response.responseBody.toString().contains(
                'does not belong to Management'
            )
        );
    }
    
    @isTest
    static void testManagerNotFound() {
        
        Contact employee = createContact(
            'Development',
            'Salesforce Administrator'
        );
        
        Id employeeId = employee.Id;
        delete employee;
        
        setupRestRequest(employeeId);
        
        Test.startTest();
        ManagerTeamViewAPI.getManagerTeam();
        Test.stopTest();
        
        System.assertEquals(400, RestContext.response.statusCode);
        System.assert(
            RestContext.response.responseBody.toString().contains(
                'Manager not found.'
            )
        );
    }
    
    @isTest
    static void testManagerWithoutTeamMembers() {
        
        Contact manager = createContact('Management', 'Manager');
        
        setupRestRequest(manager.Id);
        
        Test.startTest();
        ManagerTeamViewAPI.getManagerTeam();
        Test.stopTest();
        
        System.assertEquals(200, RestContext.response.statusCode);
        
        Map<String, Object> response = (Map<String, Object>)
            JSON.deserializeUntyped(
                RestContext.response.responseBody.toString()
            );
        
        System.assertEquals(
            'No team members found for the specified manager.',
            response.get('successMessage')
        );
        
        System.assertEquals(0, response.get('totalTeamMembers'));
    }
    
    @isTest
    static void testManagerTeamAttendanceStatuses() {
        
        // Create manager
        Contact manager = createContact('Management', 'Manager');
        
        // Create employees
        Contact presentEmployee = createContact(
            'Development',
            'Salesforce Developer'
        );
        
        Contact leaveEmployee = createContact(
            'Development',
            'Salesforce Developer'
        );
        
        Contact absentEmployee = createContact(
            'Development',
            'Salesforce Developer'
        );
        
        // Create account
        Account acc = new Account(
            Name = 'Test Account'
        );
        insert acc;
        
        // Create project
        Project__c project = new Project__c(
            Name = 'Test Project',
            Account__c = acc.Id,
            Category__c = 'Development',Payment_Term_Days__c = 3, Taxation_Country__c = 'India', Billing_Cycle__c = 'Monthly'
        );
        
        insert project;
        
        // Create project assignments
        createTeamAssignment(manager.Id, presentEmployee.Id, project.Id);
        createTeamAssignment(manager.Id, leaveEmployee.Id, project.Id);
        createTeamAssignment(manager.Id, absentEmployee.Id, project.Id);
        
        // Attendance record for Present employee
        Attendance_Log__c attendance = new Attendance_Log__c(
            Employee__c = presentEmployee.Id
        );
        insert attendance;
        
        // Approved leave for On Leave employee
        Leave_Request__c leave = new Leave_Request__c(
            Employee__c = leaveEmployee.Id,
            Status__c = 'Approved',
            Type__c = 'Casual',
            Start_Date__c = Date.today(),
            End_Date__c = Date.today().addDays(2),
            Leave_Approver__c = manager.Id
        );
        insert leave;
        
        Test.startTest();
        
        setupRestRequest(manager.Id);
        ManagerTeamViewAPI.getManagerTeam();
        
        Test.stopTest();
        
        System.assertEquals(200, RestContext.response.statusCode);
        
        Map<String, Object> response = (Map<String, Object>)
            JSON.deserializeUntyped(
                RestContext.response.responseBody.toString()
            );
        
        System.assertEquals(
            'Manager team retrieved successfully.',
            response.get('successMessage')
        );
        
        System.assertEquals(3, response.get('totalTeamMembers'));
        
        List<Object> members = (List<Object>) response.get('teamMembers');
        
        System.assertEquals(3, members.size());
        
        verifyStatus(manager.Id, presentEmployee.Id, 'Present');
        
        verifyStatus(manager.Id, leaveEmployee.Id, 'On Leave');
        
        verifyStatus(manager.Id, absentEmployee.Id, 'Absent');
    }
}