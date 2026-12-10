/**
 * @description - Test class for TimesheetsHistoryAPI.
 * @createdDate - 12/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@isTest
private class mgmt_test_TimesheetsHistoryAPI {

    @testSetup
    static void setup() {
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Contact emp = new Contact(LastName = 'Employee', Email = 'emp@test.com', Status__c = 'Active', Join_Date__c = Date.today().addYears(-1));
        insert emp;

        Project__c proj = new Project__c(
            Name = 'Alpha Project', 
            Account__c = acc.Id, 
            Category__c = 'Development',
            Payment_Term_Days__c = 30,
            Taxation_Country__c  = Project__c.Taxation_Country__c.getDescribe().getPicklistValues()[0].getValue(),
            Billing_Cycle__c     = Project__c.Billing_Cycle__c.getDescribe().getPicklistValues()[0].getValue()
        );
        insert proj;

        ProjectAssignment__c pa = new ProjectAssignment__c(
            Project__c = proj.Id, 
            Employee__c = emp.Id,
            Start_Date__c = Date.today().addMonths(-3),
    		End_Date__c   = Date.today().addMonths(3)
        );
        insert pa;

        Date monday = Date.newInstance(1900, 1, 1);
        Date thisMonday = Date.today().addDays(-Math.mod(monday.daysBetween(Date.today()), 7));
        
        List<Timesheet__c> sheets = new List<Timesheet__c>();
        for (Integer i = 0; i < 3; i++) {
            sheets.add(new Timesheet__c(
                Employee__c        = emp.Id,
                Assignment__c      = pa.Id,
                Week_Start_Date__c = thisMonday.addDays(-7 * (i + 1)),
                Status__c          = 'Pending For Approval'
            ));
        }
        insert sheets;
        
        Timesheet__c toApprove = new Timesheet__c(
            Id                   = sheets[0].Id,
            Status__c            = 'Approved',
            Approved_DateTime__c = System.now()
        );
        Timesheet__c toReject = new Timesheet__c(
            Id         = sheets[1].Id,
            Status__c  = 'Rejected',
            Comments__c  = 'Rejected in test'
        );

        Database.SaveResult r0 = Database.update(toApprove, false);
        Database.SaveResult r1 = Database.update(toReject, false);

        String msg = '';
        if (!r0.isSuccess()) msg += 'APPROVE FAILED: ' + r0.getErrors()[0].getMessage() + ' | ';
        if (!r1.isSuccess()) msg += 'REJECT FAILED: ' + r1.getErrors()[0].getMessage();
        System.assertEquals('', msg, msg);
    }

    // Sends the request and returns the parsed response body
    private static Object callApi(Map<String, Object> body) {
        RestRequest req = new RestRequest();
        req.requestURI  = '/services/apexrest/TimesheetsHistoryAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(body));
        RestContext.request  = req;
        RestContext.response = new RestResponse();

        TimesheetsHistoryAPI.sendTimesheetHistory();      

        return JSON.deserializeUntyped(RestContext.response.responseBody.toString());
    }

    // The API reads these booleans directly, so they must always be sent (null causes an NPE)
    private static Map<String, Object> baseBody(Id employeeId) {
        return new Map<String, Object>{
            'employeeId'         => employeeId,
            'pageActionNext'     => false,
            'pageActionPrevious' => false
        };
    }

    private static Contact getEmp() {
        return [SELECT Id FROM Contact WHERE Email = 'emp@test.com' LIMIT 1];
    }

    @isTest
    static void testFetchAll_success() {
        Map<String, Object> res = (Map<String, Object>) callApi(baseBody(getEmp().Id));

        System.assertEquals(200, RestContext.response.statusCode);
        System.assertEquals('Timesheet history retrieved successfully.', res.get('successMessage'));
        System.assertEquals(3, res.get('noOfAvailableTimesheets'));
        System.assertEquals(1, res.get('noOfApprovedTimesheets'));
        System.assertEquals(1, res.get('noOfRejectedTimesheets'));
        System.assertEquals(1, res.get('noOfPendingTimesheets'));
        System.assertEquals(3, res.get('totalTimesheetsFetched'));
        System.assertEquals(false, res.get('hasNextPage'));
        System.assertEquals(10, res.get('pageSize'));
    }

    @isTest
    static void testFilterByStatus() {
        Map<String, Object> body = baseBody(getEmp().Id);
        body.put('status', 'Approved');

        Map<String, Object> res = (Map<String, Object>) callApi(body);
        System.assertEquals(1, res.get('totalTimesheetsFetched'));
    }

    @isTest
    static void testFilterByAssignment() {
        Map<String, Object> body = baseBody(getEmp().Id);
        body.put('assignmentId', [SELECT Id FROM ProjectAssignment__c LIMIT 1].Id);

        Map<String, Object> res = (Map<String, Object>) callApi(body);
        System.assertEquals(3, res.get('totalTimesheetsFetched'));
    }

    @isTest
    static void testSearch_match() {
        Map<String, Object> body = baseBody(getEmp().Id);
        body.put('search', 'Alpha');

        Map<String, Object> res = (Map<String, Object>) callApi(body);
        System.assertEquals(3, res.get('totalTimesheetsFetched'));
    }

    @isTest
    static void testSearch_noMatch() {
        Map<String, Object> body = baseBody(getEmp().Id);
        body.put('search', 'DoesNotExist');

        Map<String, Object> res = (Map<String, Object>) callApi(body);
        System.assertEquals(0, res.get('totalTimesheetsFetched'));
        System.assertEquals('No timesheets found matching the specified criteria.', res.get('successMessage'));
    }

    @isTest
    static void testPagination_nextPage() {
        // Page 1
        Map<String, Object> body1 = baseBody(getEmp().Id);
        body1.put('pageSize', 2);
        Map<String, Object> page1 = (Map<String, Object>) callApi(body1);

        System.assertEquals(2, page1.get('totalTimesheetsFetched'));
        System.assertEquals(true, page1.get('hasNextPage'));
        System.assertNotEquals(null, page1.get('nextCursorId'));

        // Page 2 using the cursor from page 1
        Map<String, Object> body2 = baseBody(getEmp().Id);
        body2.put('pageSize', 2);
        body2.put('pageActionNext', true);
        body2.put('cursorRecordId', page1.get('nextCursorId'));
        body2.put('cursorCreatedDate', page1.get('nextCursorDate'));
        Map<String, Object> page2 = (Map<String, Object>) callApi(body2);

        System.assertEquals(1, page2.get('totalTimesheetsFetched'));
        System.assertEquals(false, page2.get('hasNextPage'));
        System.assertNotEquals(null, page2.get('previousCursorId'));
    }

    @isTest
    static void testPagination_previousPage() {
        // Get the last page first
        Map<String, Object> body1 = baseBody(getEmp().Id);
        body1.put('pageSize', 2);
        Map<String, Object> page1 = (Map<String, Object>) callApi(body1);

        Map<String, Object> body2 = baseBody(getEmp().Id);
        body2.put('pageSize', 2);
        body2.put('pageActionNext', true);
        body2.put('cursorRecordId', page1.get('nextCursorId'));
        body2.put('cursorCreatedDate', page1.get('nextCursorDate'));
        Map<String, Object> page2 = (Map<String, Object>) callApi(body2);

        // Go back using the previous cursor
        Map<String, Object> body3 = baseBody(getEmp().Id);
        body3.put('pageSize', 2);
        body3.put('pageActionPrevious', true);
        body3.put('cursorRecordId', page2.get('previousCursorId'));
        body3.put('cursorCreatedDate', page2.get('previousCursorDate'));
        Map<String, Object> back = (Map<String, Object>) callApi(body3);

        System.assertEquals(2, back.get('totalTimesheetsFetched'));
        System.assertEquals(true, back.get('hasNextPage'));
    }

    @isTest
    static void testPageSize_clamped() {
        Map<String, Object> body = baseBody(getEmp().Id);
        body.put('pageSize', 500);
        Map<String, Object> res = (Map<String, Object>) callApi(body);
        System.assertEquals(100, res.get('pageSize'));

        body.put('pageSize', 0);
        res = (Map<String, Object>) callApi(body);
        System.assertEquals(10, res.get('pageSize'));
    }

    @isTest
    static void testEmployeeIdMissing() {
        Object res = callApi(baseBody(null));
        System.assertEquals(400, RestContext.response.statusCode);
        System.assertEquals('Employee ID is required.', (String) res);
    }

    @isTest
    static void testEmployeeNotFound() {
        // A valid Contact Id format that doesn't exist
        Id fakeId = Id.valueOf(Contact.SObjectType.getDescribe().getKeyPrefix() + '000000000001');
        Object res = callApi(baseBody(fakeId));
        System.assertEquals(400, RestContext.response.statusCode);
        System.assertEquals('Employee not found.', (String) res);
    }

    @isTest
    static void testException_missingBooleans() {
        // pageActionNext not sent -> null -> NPE -> caught, 400 returned
        Map<String, Object> body = new Map<String, Object>{ 'employeeId' => getEmp().Id };
        callApi(body);
        System.assertEquals(400, RestContext.response.statusCode);
    }
}