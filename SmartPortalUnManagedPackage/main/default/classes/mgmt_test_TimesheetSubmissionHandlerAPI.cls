/**
 * @description - Test class for TimesheetSubmissionHandlerAPI.
 * @createdDate - 12/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@isTest
private class mgmt_test_TimesheetSubmissionHandlerAPI {

    // Assignment runs 2026-07-01 -> 2026-12-31 (same data pattern as the trigger handler tests)
    private static final Date ASSIGNMENT_START = Date.newInstance(2026, 7, 1);
    private static final Date ASSIGNMENT_END   = Date.newInstance(2026, 12, 31);
    private static final Date WEEK_START       = Date.newInstance(2026, 7, 13);  // Monday, inside the assignment

    // ------------------------------------------------------------------
    // Test data
    // ------------------------------------------------------------------
    @testSetup
	static void setup() {
    List<Contact> contacts = new List<Contact>();
    for (Integer i = 0; i < 2; i++) {
        contacts.add(new Contact(LastName = 'TestEmployee' + i, Status__c = 'Active'));
    }
    insert contacts;

    // Manager contact: the submission flow emails the approver (Project Manager)
    Contact manager = new Contact(
        LastName       = 'TestManager',
        Status__c      = 'Active',
        Work_Department__c = 'Management',
        Designation__c = 'Manager',         
        Email          = 'testmanager@example.com'
    );
    insert manager;

    Project__c project = new Project__c(
        Name                 = 'EMP_Portal',
        Category__c          = 'Development',
        Taxation_Country__c  = 'India',
        Billing_Cycle__c     = 'Monthly',
        Payment_Term_Days__c = 30,
        Project_Manager__c   = manager.Id
    );
    insert project;

    List<ProjectAssignment__c> assignments = new List<ProjectAssignment__c>();
    for (Contact c : contacts) {
        assignments.add(new ProjectAssignment__c(
            Employee__c   = c.Id,
            Start_Date__c = ASSIGNMENT_START,
            End_Date__c   = ASSIGNMENT_END,
            Project__c    = project.Id,
            Status__c     = 'Active',
            Rate__c       = 500
        ));
    }
    insert assignments;
}

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------
    private static Contact getEmployee(String lastName) {
        return [SELECT Id FROM Contact WHERE LastName = :lastName LIMIT 1];
    }

    private static Project__c getProject() {
        return [SELECT Id FROM Project__c LIMIT 1];
    }

    private static ProjectAssignment__c getAssignment(Id employeeId) {
        return [SELECT Id FROM ProjectAssignment__c WHERE Employee__c = :employeeId LIMIT 1];
    }

    private static Map<String, Object> buildEntry(String entryId, Date entryDate) {
        return new Map<String, Object>{
            'entryId'           => entryId,
            'entryDate'         => entryDate,
            'entryStartTime'    => '09:00',
            'entryFinishTime'   => '17:00',
            'entryBreakMinutes' => 30
        };
    }

    private static Map<String, Object> buildBody(Id employeeId, Id assignmentId, Id projectId,
                                                 String timesheetId, String status,
                                                 List<Map<String, Object>> entries) {
        return new Map<String, Object>{
            'timesheetId'     => timesheetId,
            'assignmentId'    => assignmentId,
            'employeeId'      => employeeId,
            'projectId'       => projectId,
            'weekStartDate'   => WEEK_START,
            'TimesheetStatus' => status,
            'allEntries'      => entries
        };
    }

    // Standard valid body for TestEmployee0 with one entry
    private static Map<String, Object> validBody(String status) {
        Contact emp = getEmployee('TestEmployee0');
        return buildBody(emp.Id, getAssignment(emp.Id).Id, getProject().Id, null, status,
            new List<Map<String, Object>>{ buildEntry(null, WEEK_START) });
    }

    // Calls the POST endpoint and returns the raw response body
    private static String callApi(Map<String, Object> body) {
        RestRequest req = new RestRequest();
        req.requestUri  = '/services/apexrest/TimesheetSubmissionHandlerAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(body));
        RestContext.request  = req;
        RestContext.response = new RestResponse();

        TimesheetSubmissionHandlerAPI.TimesheetSubmission();

        return RestContext.response.responseBody.toString();
    }

    private static Map<String, Object> asMap(String responseBody) {
        return (Map<String, Object>) JSON.deserializeUntyped(responseBody);
    }

    // ------------------------------------------------------------------
    // Validation failures
    // ------------------------------------------------------------------
    @isTest
    static void blankIds_returns400() {
        Map<String, Object> body = validBody('Draft');
        body.put('assignmentId', '');

        Test.startTest();
        String result = callApi(body);
        Test.stopTest();

        System.assertEquals(400, RestContext.response.statusCode);
        System.assert(result.contains('Bad Request With Blank Details'), 'Unexpected response: ' + result);
        System.assertEquals(0, [SELECT COUNT() FROM Timesheet__c]);
    }

    @isTest
    static void recordsNotFound_returns400() {
        Map<String, Object> body = validBody('Draft');
        // A Contact Id is never a valid ProjectAssignment__c Id, so the lookup finds nothing
        body.put('assignmentId', getEmployee('TestEmployee1').Id);

        Test.startTest();
        String result = callApi(body);
        Test.stopTest();

        System.assertEquals(400, RestContext.response.statusCode);
        System.assert(result.contains('Records Not Found In Database'), 'Unexpected response: ' + result);
    }

    @isTest
    static void assignmentBelongsToDifferentEmployee_returns400() {
        Contact emp0 = getEmployee('TestEmployee0');
        Contact emp1 = getEmployee('TestEmployee1');
        // Employee 0 sent with Employee 1's assignment
        Map<String, Object> body = buildBody(emp0.Id, getAssignment(emp1.Id).Id, getProject().Id, null, 'Draft',
            new List<Map<String, Object>>{ buildEntry(null, WEEK_START) });

        Test.startTest();
        String result = callApi(body);
        Test.stopTest();

        System.assertEquals(400, RestContext.response.statusCode);
        System.assert(result.contains('Do Not Match'), 'Unexpected response: ' + result);
    }

    @isTest
    static void malformedJson_returns400() {
        RestRequest req = new RestRequest();
        req.requestUri  = '/services/apexrest/TimesheetSubmissionHandlerAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf('this is not json');
        RestContext.request  = req;
        RestContext.response = new RestResponse();

        Test.startTest();
        TimesheetSubmissionHandlerAPI.TimesheetSubmission();
        Test.stopTest();

        System.assertEquals(400, RestContext.response.statusCode);
        System.assert(RestContext.response.responseBody.toString().contains('ERROR'), 'Expected an error message');
    }

    @isTest
    static void unknownEntryId_returns400AndRemovesNewTimesheet() {
        Contact emp = getEmployee('TestEmployee0');
        // A Contact Id is not a valid Timesheet_entry__c Id, so the existence check fails
        Map<String, Object> body = buildBody(emp.Id, getAssignment(emp.Id).Id, getProject().Id, null, 'Draft',
            new List<Map<String, Object>>{ buildEntry(String.valueOf(emp.Id), WEEK_START) });

        Test.startTest();
        String result = callApi(body);
        Test.stopTest();

        System.assertEquals(400, RestContext.response.statusCode);
        System.assert(result.contains('error no existing entries'), 'Unexpected response: ' + result);
        System.assertEquals(0, [SELECT COUNT() FROM Timesheet__c], 'The new timesheet should be rolled back');
    }

    // ------------------------------------------------------------------
    // Save / submit
    // ------------------------------------------------------------------
    @isTest
    static void saveNewTimesheet_createsDraftWithEntries() {
        Test.startTest();
        String result = callApi(validBody('Draft'));
        Test.stopTest();

        Map<String, Object> response = asMap(result);
        System.assertEquals(true, response.get('success'), 'Expected success. Response: ' + result);
        System.assertEquals(1, response.get('entriesSaved'));
        System.assertEquals(1, response.get('entriesCreated'));
        System.assertEquals(0, response.get('entriesUpdated'));

        List<Timesheet__c> sheets = [SELECT Id, Status__c, Week_Start_Date__c, Timesheet_Approver__c FROM Timesheet__c];
        System.assertEquals(1, sheets.size());
        System.assertEquals('Draft', sheets[0].Status__c);
        System.assertEquals(WEEK_START, sheets[0].Week_Start_Date__c);
        System.assertEquals(1, [SELECT COUNT() FROM Timesheet_entry__c WHERE Timesheet__c = :sheets[0].Id]);
    }

    @isTest
	static void submitNewTimesheet_setsSubmittedStatus() {
    Test.startTest();
    String result = callApi(validBody('Submitted'));
    Test.stopTest();

    // If the API returned an error string, show it instead of failing on the JSON conversion
    System.assertEquals(200, RestContext.response.statusCode == null ? 200 : RestContext.response.statusCode,
        'API error: ' + result);

    Map<String, Object> response = asMap(result);
    System.assertEquals(true, response.get('success'), 'Expected success. Response: ' + result);
    System.assertEquals('Submitted', response.get('timesheetStatus'));

    Timesheet__c sheet = [SELECT Status__c, Submitted_DateTime__c FROM Timesheet__c LIMIT 1];
    System.assertNotEquals(null, sheet.Submitted_DateTime__c, 'Submitted date/time should be stamped');
}

    @isTest
    static void updateExistingTimesheetAndEntry_updatesInPlace() {
        // 1st call creates the timesheet + one entry
        callApi(validBody('Draft'));
        Timesheet__c sheet = [SELECT Id FROM Timesheet__c LIMIT 1];
        Timesheet_entry__c entry = [SELECT Id FROM Timesheet_entry__c WHERE Timesheet__c = :sheet.Id LIMIT 1];

        // 2nd call re-sends the same timesheet and entry with a changed break
        Contact emp = getEmployee('TestEmployee0');
        Map<String, Object> changedEntry = buildEntry(entry.Id, WEEK_START);
        changedEntry.put('entryBreakMinutes', 60);
        Map<String, Object> body = buildBody(emp.Id, getAssignment(emp.Id).Id, getProject().Id, sheet.Id, 'Draft',
            new List<Map<String, Object>>{ changedEntry });

        Test.startTest();
        String result = callApi(body);
        Test.stopTest();

        Map<String, Object> response = asMap(result);
        System.assertEquals(true, response.get('success'), 'Expected success. Response: ' + result);
        System.assertEquals(0, response.get('entriesCreated'));
        System.assertEquals(1, response.get('entriesUpdated'));

        System.assertEquals(1, [SELECT COUNT() FROM Timesheet__c], 'No second timesheet should be created');
        System.assertEquals(1, [SELECT COUNT() FROM Timesheet_entry__c], 'No second entry should be created');
        System.assertEquals(60, [SELECT Break_Minutes__c FROM Timesheet_entry__c WHERE Id = :entry.Id].Break_Minutes__c);
    }

    @isTest
    static void saveWithMultipleEntries_createsAll() {
        Contact emp = getEmployee('TestEmployee0');
        Map<String, Object> body = buildBody(emp.Id, getAssignment(emp.Id).Id, getProject().Id, null, 'Draft',
            new List<Map<String, Object>>{
                buildEntry(null, WEEK_START),
                buildEntry(null, WEEK_START.addDays(1)),
                buildEntry(null, WEEK_START.addDays(2))
            });

        Test.startTest();
        String result = callApi(body);
        Test.stopTest();

        Map<String, Object> response = asMap(result);
        System.assertEquals(true, response.get('success'), 'Expected success. Response: ' + result);
        System.assertEquals(3, response.get('entriesSaved'));
        System.assertEquals(3, [SELECT COUNT() FROM Timesheet_entry__c]);
    }

    // ------------------------------------------------------------------
    // parseTime
    // ------------------------------------------------------------------
    @isTest
    static void parseTime_handlesBlankAndFormats() {
        System.assertEquals(null, TimesheetSubmissionHandlerAPI.parseTime(null));
        System.assertEquals(null, TimesheetSubmissionHandlerAPI.parseTime(''));
        System.assertEquals(Time.newInstance(9, 30, 0, 0), TimesheetSubmissionHandlerAPI.parseTime('09:30'));
        System.assertEquals(Time.newInstance(17, 5, 15, 0), TimesheetSubmissionHandlerAPI.parseTime('17:05:15'));
    }
}