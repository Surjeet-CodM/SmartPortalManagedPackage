@isTest
private class mgmt_test_ApprovalsAPI {
    
    @testSetup
    static void setupData() {
        
        Account acc = new Account(Name = 'Test Company');
        insert acc;
        
        Id recordTypeId = getEmployeeRecordTypeId();
        
        // Managers first, because the employee needs a manager when inserted
        Contact testManager = new Contact(
            LastName = 'Mgr',
            Email = 'jackreachersaasai+testclass@gmail.com',
            Personal_Email__c = 'jackreachersaasai+testclass2@gmail.com',
            AccountId = acc.Id,
            Status__c = 'Active',
            Work_Department__c = 'Management',
            Designation__c = 'Manager'
        );
        Contact emptyMgr = buildContact(2, 'EmptyMgr', 'Management', 'Manager', recordTypeId);
        //mgr.AccountId = acc.Id;
       	emptyMgr.AccountId = acc.Id;
        //insert new List<Contact>{ mgr, emptyMgr };
        insert new List<Contact>{ testManager, emptyMgr };
            
        // Employee : reports to Mgr, so Mgr is also the leave approver
        //Contact emp = buildContact(1, 'NonMgr', 'Development', 'Salesforce Developer', recordTypeId);
        Contact emp = new Contact(
            LastName = 'NonMgr',
            Email = 'testemployee@gmail.com',
            Personal_Email__c = 'testemployeepersonal10987@gmail.com',
            AccountId = acc.Id,
            Status__c = 'Active',
            Manager__c = testManager.Id,
            Missed_Checkout_Count__c = 1
        );
        //emp.AccountId = acc.Id;
        //emp.Manager__c = testManager.Id;
        insert emp;
        
        Leave_Balance__c lev = new Leave_Balance__c(
        	Employee__c = emp.Id,
            Total_Leaves__c = 24,
            Leaves_used__c = 24
        );
        
        // Leave request for the employee, approved by the employee's manager
        insert new Leave_Request__c(
            Employee__c = emp.Id,
            Leave_Approver__c = testManager.Id,
            Start_Date__c = Date.today(),
            End_Date__c = Date.today(),
            type__c = 'Casual',
            Status__c = 'Pending'
        );
        
        // Project > Assignment > Timesheet (master-detail chain, so insert in this order)
        Project__c project = new Project__c(Name = 'Test Project',Active__c = true,Country__c = 'India',Status__c = 'In Progress',
                                            Project_Manager__c = testManager.Id,Account__c = acc.Id,
                                            Start_Date__c = Date.today().addDays(-30),End_Date__c = Date.today().addDays(30),
                                            Category__c = 'Development',Payment_Term_Days__c = 3, 
                                            Taxation_Country__c = 'India', Billing_Cycle__c = 'Monthly');
        insert project;
        
        ProjectAssignment__c assignment = new ProjectAssignment__c(Project__c = project.Id,Employee__c = emp.Id,
                                                                   End_Date__c = Date.today().addDays(15),Start_Date__c = Date.today().addDays(-15),
                                                                   Status__c = 'Active',Standard_Hours_Per_Week__c = 45,
                                                                   Assignment_Manager__c = testManager.Id,Rate__c = 2500
                                                                  );
        insert assignment;
        Date dt = Date.today().toStartOfWeek();
        Time tt = Time.newInstance(0,0,0,0);
        DateTime dtt = DateTime.newInstance(dt,tt);
        if(dtt.format('E') == 'Sun'){
            dt  = dt.addDays(1);  
            system.debug('Sunday shutti');
        }
        Timesheet__c timesheet = new Timesheet__c(Employee__c = emp.Id,Project__c = project.Id, Assignment__c = assignment.Id,
                                                  Week_Start_Date__c = dt,Status__c = 'Pending For Approval', Timesheet_Approver__c = testManager.Id,Approved_DateTime__c = System.now(),Comments__c = 'TestComment'
                                                 );
        insert timesheet;
        
        List<Timesheet_Entry__c> entries = new List<Timesheet_Entry__c>();
        
        for (Integer i = 0; i < 5; i++) {
            entries.add(new Timesheet_Entry__c(Timesheet__c = timesheet.Id, Project__c = project.Id, Employee__c = emp.Id,
                                               Entry_Date__c = dt.addDays(i),
                                               Start_Time__c = Time.newInstance(10, 0, 0, 0), Finish_Time__c = Time.newInstance(19, 0, 0, 0),
                                               Break_Minutes__c = 60
                                              )
                       );
        }
        insert entries;
    }
    
    // Uses the 'Employee' record type if it exists, otherwise the default one
    private static Id getEmployeeRecordTypeId() {
        Map<String, Schema.RecordTypeInfo> infos = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName();
        if (infos.containsKey('Employee')) {
            return infos.get('Employee').getRecordTypeId();
        }
        for (Schema.RecordTypeInfo info : Schema.SObjectType.Contact.getRecordTypeInfos()) {
            if (info.isDefaultRecordTypeMapping() && info.isAvailable()) {
                return info.getRecordTypeId();
            }
        }
        return null;
    }
    
    // ---------------------------------------------------------
    // TEST DATA HELPERS
    // ---------------------------------------------------------
    
    private static Contact buildContact(
        Integer num,
        String lastName,
        String department,
        String designation,
        Id recordTypeId
    ) {
        return new Contact(
            FirstName = 'Test',
            LastName = lastName,
            Status__c = 'Active',
            Email = 'jackreachersaasai+' + num + '@gmail.com',
            Personal_Email__c = 'jackreachersaasai+' + num+1 + '@gmail.com',
            Work_Department__c = department,
            Designation__c = designation,
            RecordTypeId = recordTypeId
        );
    }
    
    private static Id getContactId(String lastName) {
        return [
            SELECT Id
            FROM Contact
            WHERE LastName = :lastName
            LIMIT 1
        ].Id;
    }
    
    private static Id getRecordId(String objectName) {
        
        if (objectName == 'Timesheet__c') {
            return [
                SELECT Id
                FROM Timesheet__c
                LIMIT 1
            ].Id;
        }
        
        return [
            SELECT Id
            FROM Leave_Request__c
            LIMIT 1
        ].Id;
    }
    
    // ---------------------------------------------------------
    // REST REQUEST HELPERS
    // ---------------------------------------------------------
    
    private static RestRequest generateRequest(String body) {
        
        RestRequest request = new RestRequest();
        request.requestUri = '/services/apexrest/ApprovalsAPI/';
        request.httpMethod = 'POST';
        
        if (body != null) {
            request.requestBody = Blob.valueOf(body);
        }
        
        return request;
    }
    
    private static void executeRequest(String body) {
        
        RestContext.request = generateRequest(body);
        RestContext.response = new RestResponse();
        
        ApprovalsAPI.approvalsAction();
    }
    
    private static String getMessage() {
        
        String responseBody = RestContext.response.responseBody.toString();
        
        try {
            Object parsed = JSON.deserializeUntyped(responseBody);
            
            if (parsed instanceof Map<String, Object>) {
                Map<String, Object> responseMap = (Map<String, Object>) parsed;
                
                if (responseMap.containsKey('message')) {
                    return String.valueOf(responseMap.get('message'));
                }
            }
            
            if (parsed instanceof String) {
                return (String) parsed;
            }
            
        } catch (Exception e) {
            return responseBody;
        }
        
        return responseBody;
    }
    
    private static void assertResponse(Integer statusCode, String expectedMessage) {
        
        System.assertEquals(
            statusCode,
            RestContext.response.statusCode,
            'Unexpected response status. Response: ' +
            RestContext.response.responseBody.toString()
        );
        
        System.assert(
            getMessage().contains(expectedMessage),
            'Expected message: ' + expectedMessage +
            '. Actual response: ' + RestContext.response.responseBody.toString()
        );
    }
    
    // ---------------------------------------------------------
    // REQUEST BODY HELPERS
    // ---------------------------------------------------------
    
    private static String buildGetDataBody(Id managerId) {
        
        return JSON.serialize(new Map<String, Object>{
            'GET_DATA' => true,
                'employeeId' => managerId,
                'employeeDesignation' => 'Manager'
                });
    }
    
    private static String buildStatusBody(Id managerId,Id recordId,String objectName,String updatedStatus) {
        
        return JSON.serialize(new Map<String, Object>{
            'employeeId' => managerId,
                'recordId' => recordId,
                'recordObject' => objectName,
                'updatedStatus' => updatedStatus
                });
    }
    
    private static String fetchStatus(String objectName, Id recordId) {
        
        if (objectName == 'Timesheet__c') {
            return [SELECT Status__c
                    FROM Timesheet__c
                    WHERE Id = :recordId
                   ].Status__c;
        }
        
        return [SELECT Status__c
                FROM Leave_Request__c
                WHERE Id = :recordId
               ].Status__c;
    }
    
    // ---------------------------------------------------------
    // TEST 1: REQUEST VALIDATIONS
    // ---------------------------------------------------------
    
    @isTest
    static void testRequestValidationAndGetData() {
        
        Id managerId = getContactId('Mgr');
        Id employeeId = getContactId('NonMgr');
        Id emptyManagerId = getContactId('EmptyMgr');
        
        Test.startTest();
        
        executeRequest('');
        assertResponse(400, 'Rest Request is Blank');
        
        executeRequest('{}');
        assertResponse(400, 'Request Map is Empty');
        
        executeRequest('not json');
        System.assertEquals(400, RestContext.response.statusCode);
        
        executeRequest('{"GET_DATA":"yes"}');
        System.assertEquals(400, RestContext.response.statusCode);
        
        executeRequest(JSON.serialize(new Map<String, Object>{
            'GET_DATA' => true,
                'employeeId' => '',
                'employeeDesignation' => 'Manager'
                }));
        assertResponse(400, 'ID or DESIGNATION cannot be blank');
        
        executeRequest(JSON.serialize(new Map<String, Object>{
            'GET_DATA' => true,
                'employeeId' => managerId,
                'employeeDesignation' => ''
                }));
        assertResponse(400, 'ID or DESIGNATION cannot be blank');
        
        executeRequest(buildGetDataBody(employeeId));
        assertResponse(404, 'No Such Manager Exists');
        
        executeRequest(buildGetDataBody(emptyManagerId));
        assertResponse(200, 'No Records Assigned to Manager');
        
        executeRequest(JSON.serialize(new Map<String, Object>{
            'employeeId' => managerId,
                'recordId' => getRecordId('Timesheet__c'),
                'recordObject' => 'Account',
                'updatedStatus' => 'Approved'
                }));
        assertResponse(400, 'Incorrect Object Type');
        
        Test.stopTest();
    }
    
    // ---------------------------------------------------------
    // TEST 2: SUCCESSFUL GET DATA
    // ---------------------------------------------------------
    
    @isTest
    static void testGetDataSuccess() {
        
        Id managerId = getContactId('Mgr');
        
        Test.startTest();
        
        executeRequest(buildGetDataBody(managerId));
        System.assertEquals(200,RestContext.response.statusCode,'GET_DATA should return a successful response.');
        
        Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(RestContext.response.responseBody.toString());
        
        System.assertEquals(1, responseMap.get('noOfLeaveRequests'));
		System.assertEquals(1, responseMap.get('noOfTimesheets'));
        
        Test.stopTest();
    }
    
    // ---------------------------------------------------------
    // TEST 3: STATUS CHANGE
    // ---------------------------------------------------------
    
    @isTest
    static void testStatusChange() {
        
        Id managerId = getContactId('Mgr');
        Id employeeId = getContactId('NonMgr');
        
        List<String> objectNames = new List<String>{'Timesheet__c','Leave_Request__c'};
                    
        Test.startTest();
        
        for (String objectName : objectNames) {
            
            Id recordId = getRecordId(objectName);
            
            // Invalid status
            executeRequest(buildStatusBody(managerId,recordId,objectName,'Pending'));
            assertResponse(400, 'not allowed');
            
            // Reject record
            executeRequest(buildStatusBody(managerId,recordId,objectName,'Rejected'));
            assertResponse(200, 'Record status updated successfully.');
            
            //Approve record
           // executeRequest(buildStatusBody(managerId,recordId,objectName,'Approved'));
           // assertResponse(200, 'Record status updated successfully.');
            System.assertEquals('Rejected',fetchStatus(objectName, recordId));
        }
        
        Test.stopTest();
    }
}