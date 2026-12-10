/**
* @description       : Test class for TimesheetsAPI.
* @createdDate       : 11/11/2026
* @createdBy         : Surjeet
* @LastModifiedDate  : 
* @LastModifiedBy    : 
*/
@isTest
private class mgmt_test_TimesheetsAPI {

    /**
     * @description Returns an active picklist value for the field ('Active' if available, else the first one)
     */
    private static String getPicklistValue(Schema.SObjectField field) {
        String firstValue = null;
        for (Schema.PicklistEntry pe : field.getDescribe().getPicklistValues()) {
            if (!pe.isActive()) {
                continue;
            }
            if (pe.getValue() == 'Active') {
                return pe.getValue();
            }
            if (firstValue == null) {
                firstValue = pe.getValue();
            }
        }
        return firstValue;
    }

    /**
     * @description Creates common test data: Account, Contact (employee) and Project
     */
    @testSetup
    static void setupData() {
        Account acc = new Account(Name = 'Test Client');
        insert acc;

        // Employee Status is required by a validation rule on Contact
        String empStatus = getPicklistValue(Contact.Status__c);

        Contact emp = new Contact(
            FirstName = 'Test',
            LastName = 'Employee',
            Email = 'test.employee@example.com',
            AccountId = acc.Id,
            Status__c = empStatus
        );
        insert emp;

        // Contact with no assignments
        Contact empNoAssign = new Contact(
            FirstName = 'No',
            LastName = 'Assignments',
            Email = 'no.assign@example.com',
            AccountId = acc.Id,
            Status__c = empStatus
        );
        insert empNoAssign;

        // Handler matches Project Name (spaces -> underscores) to the config's DeveloperName
        Timesheet_Configuration__mdt cfg = [SELECT DeveloperName FROM Timesheet_Configuration__mdt LIMIT 1];
        
        Project__c proj = new Project__c(
            Name = cfg.DeveloperName,
            Account__c = acc.Id,
            Category__c = getPicklistValue(Project__c.Category__c),
            Payment_Term_Days__c = 30,
            Taxation_Country__c = getPicklistValue(Project__c.Taxation_Country__c),
            Billing_Cycle__c = getPicklistValue(Project__c.Billing_Cycle__c)
        );
        insert proj;
    }

    /**
     * @description Helper to fire the POST request with a given body and return the response
     */
    private static RestResponse callApi(String body) {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/TimesheetsAPI/';
        req.httpMethod = 'POST';
        if (body != null) {
            req.requestBody = Blob.valueOf(body);
        }
        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();
        TimesheetsAPI.AssignmentsDetails();
        Test.stopTest();

        return res;
    }

    private static String bodyOf(RestResponse res) {
        return res.responseBody == null ? '' : res.responseBody.toString();
    }

    private static ProjectAssignment__c createAssignment(Id empId, Id projId) {
        ProjectAssignment__c pa = new ProjectAssignment__c(
            Employee__c = empId,
            Project__c = projId,
            Start_Date__c = Date.today().addDays(-60),
            End_Date__c = Date.today().addDays(60),
            Standard_Hours_Per_Week__c = 40,
            Rate__c = 100,
            Status__c = getPicklistValue(ProjectAssignment__c.Status__c)
        );
        insert pa;
        return pa;
    }

    /**
     * @description Finds the lookup field on Timesheet__c that points to ProjectAssignment__c
     * (resolved via the Timesheets__r child relationship used in the API's query)
     */
    private static String getAssignmentLookupField() {
        String found = null;
        for (Schema.ChildRelationship cr : ProjectAssignment__c.SObjectType.getDescribe().getChildRelationships()) {
            if (cr.getChildSObject() == Timesheet__c.SObjectType) {
                String relName = cr.getRelationshipName();
                String fieldName = cr.getField().getDescribe().getName();
                // Prefer the relationship the API's query uses (Timesheets__r, with or without a prefix)
                if (relName != null && relName.endsWith('Timesheets__r')) {
                    return fieldName;
                }
                if (found == null) {
                    found = fieldName;
                }
            }
        }
        System.assertNotEquals(null, found,
            'No lookup from Timesheet__c to ProjectAssignment__c was found');
        return found;
    }


    @isTest
    static void testNoRequestBody() {
        RestResponse res = callApi(null);
        System.assertEquals(400, res.statusCode, 'Should return 400 for empty body');
        System.assert(bodyOf(res).contains('No Request Body Found'));
    }

    @isTest
    static void testBlankRequestBody() {
        RestResponse res = callApi('   ');
        System.assertEquals(400, res.statusCode);
        System.assert(bodyOf(res).contains('No Request Body Found'));
    }

    @isTest
    static void testMissingEmployeeId() {
        RestResponse res = callApi('{"SomethingElse":"abc"}');
        System.assertEquals(400, res.statusCode);
        System.assert(bodyOf(res).contains('No Employee Record Id Provided'));
    }

    @isTest
    static void testBlankEmployeeId() {
        RestResponse res = callApi('{"EmployeeId":""}');
        System.assertEquals(400, res.statusCode);
        System.assert(bodyOf(res).contains('No Employee Record Id Provided'));
    }

    @isTest
    static void testEmployeeNotFound() {
        // Create and delete a contact so we have a valid-format Id that no longer exists
        Contact temp = new Contact(LastName = 'Temp', Status__c = getPicklistValue(Contact.Status__c));
        insert temp;
        Id deletedId = temp.Id;
        delete temp;

        RestResponse res = callApi('{"EmployeeId":"' + deletedId + '"}');
        System.assertEquals(404, res.statusCode);
        System.assert(bodyOf(res).contains('No Such Employee With Record Id'));
    }

    @isTest
    static void testEmployeeWithNoAssignments() {
        Contact c = [SELECT Id FROM Contact WHERE LastName = 'Assignments' LIMIT 1];

        RestResponse res = callApi('{"EmployeeId":"' + c.Id + '"}');
        System.assertEquals(200, res.statusCode);
        System.assert(bodyOf(res).contains('No Assignments For Employee With Record Id'));
    }

    @isTest
    static void testAssignmentWithoutTimesheet() {
        Contact emp = [SELECT Id FROM Contact WHERE LastName = 'Employee' LIMIT 1];
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];
        ProjectAssignment__c pa = createAssignment(emp.Id, proj.Id);

        RestResponse res = callApi('{"EmployeeId":"' + emp.Id + '"}');

        System.assertNotEquals(400, res.statusCode, 'Should not error: ' + bodyOf(res));
        List<Object> result = (List<Object>) JSON.deserializeUntyped(bodyOf(res));
        System.assertEquals(1, result.size());

        Map<String, Object> first = (Map<String, Object>) result[0];
        System.assertEquals(pa.Id, (Id) first.get('assignmentId'));
        System.assertEquals(emp.Id, (Id) first.get('employeeId'));
        System.assertEquals(proj.Id, (Id) first.get('projectId'));
        System.assertEquals('Test Client', (String) first.get('clientName'));
        System.assertEquals(null, first.get('a_previousTimesheet'), 'No timesheet expected');
    }

    @isTest
    static void testAssignmentWithTimesheetAndEntries() {
        Contact emp = [SELECT Id FROM Contact WHERE LastName = 'Employee' LIMIT 1];
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];
        ProjectAssignment__c pa = createAssignment(emp.Id, proj.Id);

        // 1 Jan 1900 was a Monday, so this always lands on a Monday regardless of locale
		Date weekStart = Date.today().addDays(-Math.mod(Date.newInstance(1900, 1, 1).daysBetween(Date.today()), 7));
        Date weekEnd = weekStart.addDays(6);

        // NOTE: adjust field names / required fields (Status__c picklist values etc.) for your org
        // Week_End_Date__c is a formula (not writeable), so only set Week_Start_Date__c
        Timesheet__c olderTs = new Timesheet__c(Week_Start_Date__c = weekStart.addDays(-7), Employee__c = emp.Id);
		Timesheet__c latestTs = new Timesheet__c(Week_Start_Date__c = weekStart, Employee__c = emp.Id);
        olderTs.put(getAssignmentLookupField(), pa.Id);
        latestTs.put(getAssignmentLookupField(), pa.Id);
        insert new List<Timesheet__c>{ olderTs, latestTs };

        List<Timesheet_entry__c> entries = new List<Timesheet_entry__c>();
        for (Integer i = 0; i < 3; i++) {
            entries.add(new Timesheet_entry__c(
                Timesheet__c = latestTs.Id,
                Employee__c = emp.Id,
                Project__c = proj.Id,
                Entry_Date__c = weekStart.addDays(i + 1),
                Start_Time__c = Time.newInstance(9, 0, 0, 0),
                Finish_Time__c = Time.newInstance(17, 0, 0, 0),
                Break_Minutes__c = 30,
                Notes__c = 'Day ' + i
            ));
        }
        insert entries;

        RestResponse res = callApi('{"EmployeeId":"' + emp.Id + '"}');

        System.assertNotEquals(400, res.statusCode, 'Should not error: ' + bodyOf(res));
        List<Object> result = (List<Object>) JSON.deserializeUntyped(bodyOf(res));
        System.assertEquals(1, result.size());

        Map<String, Object> first = (Map<String, Object>) result[0];
        Map<String, Object> prev = (Map<String, Object>) first.get('a_previousTimesheet');
        System.assertNotEquals(null, prev, 'Latest timesheet should be mapped');
        System.assertEquals(latestTs.Id, (Id) prev.get('timesheetId'), 'Only the latest timesheet should be returned');

        List<Object> entryList = (List<Object>) prev.get('timesheetEntryDetails');
        System.assertEquals(3, entryList.size(), 'All 3 entries should be mapped');
    }

    @isTest
    static void testInvalidJsonHitsCatchBlock() {
        RestResponse res = callApi('this is not json');
        System.assertEquals(400, res.statusCode);
        System.assert(bodyOf(res).contains('Error:::'));
    }

    @isTest
    static void testInvalidIdFormatReturnsNotFound() {
        RestResponse res = callApi('{"EmployeeId":"not-a-real-id"}');
        System.assertEquals(404, res.statusCode);
        System.assert(bodyOf(res).contains('No Such Employee With Record Id'));
    }
}