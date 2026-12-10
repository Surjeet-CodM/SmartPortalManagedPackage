/**
 * @description - Test class for ReportsAPI (REST endpoint /ReportsAPI/*).
 * @createdDate - 13/11/2026
 * @createdBy -
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@isTest
private class mgmt_test_ReportsAPI {

    // ============================================================
    // QUARTER / DATE HELPERS
    // ============================================================
    private static Integer testYear() {
        return Date.today().year() - 1;
    }

    // First Review_Cycle_Setting__mdt record in the org
    private static Review_Cycle_Setting__mdt quarterSetting() {
        List<Review_Cycle_Setting__mdt> settings = [
            SELECT DeveloperName, Quarter_Start_Day__c, Quarter_Start_Month__c,
                   Quarter_End_Day__c, Quarter_End_Month__c
            FROM Review_Cycle_Setting__mdt
            LIMIT 1
        ];
        System.assert(!settings.isEmpty(), 'No Review_Cycle_Setting__mdt record exists in this org');
        return settings[0];
    }

    private static Date quarterStart(Review_Cycle_Setting__mdt q) {
        return Date.newInstance(
            testYear(),
            Integer.valueOf(String.valueOf(q.Quarter_Start_Month__c)),
            Integer.valueOf(String.valueOf(q.Quarter_Start_Day__c))
        );
    }

    // First Monday on or after the given date
    private static Date mondayOnOrAfter(Date d) {
        Integer dow = Integer.valueOf(
            DateTime.newInstance(d, Time.newInstance(0, 0, 0, 0)).format('u')
        );
        return (dow == 1) ? d : d.addDays(8 - dow);
    }

    // ============================================================
    // TEST DATA HELPERS
    // ============================================================
    private static Contact makeContact(String lastName) {
        Contact c = new Contact(
            LastName = lastName,
            Email = lastName.toLowerCase() + '@tests.com',
            Personal_Email__c = lastName.toLowerCase() + '@test.com',
            Status__c = 'Active'
        );
        insert c;
        return c;
    }

    private static String firstPicklistValue(Schema.SObjectType objType, String fieldName) {
        List<Schema.PicklistEntry> entries = objType.getDescribe().fields.getMap()
            .get(fieldName).getDescribe().getPicklistValues();
        return entries.isEmpty() ? null : entries[0].getValue();
    }

    // The very wide date range keeps the "timesheets for unassigned weeks" rule happy
    // and keeps the contract's End Date in the future (needed for the expiry card).
    private static ProjectAssignment__c makeContract(Id employeeId, Id managerId, String status) {
        Schema.SObjectType projType = Schema.SObjectType.ProjectAssignment__c.fields.Project__c.getReferenceTo()[0];
        SObject proj = projType.newSObject();
        proj.put('Category__c', 'Internal');
        proj.put('Payment_Term_Days__c', 30);
        proj.put('Taxation_Country__c', firstPicklistValue(projType, 'Taxation_Country__c'));
        proj.put('Billing_Cycle__c',    firstPicklistValue(projType, 'Billing_Cycle__c'));
        insert proj;

        ProjectAssignment__c a = new ProjectAssignment__c(
            Employee__c = employeeId,
            Assignment_Manager__c = managerId,
            Status__c = status,
            Rate__c = 10,
            Start_Date__c = Date.newInstance(testYear() - 1, 1, 1),
            End_Date__c = Date.newInstance(Date.today().year() + 2, 12, 31),
            Project__c = proj.Id
        );
        insert a;
        return a;
    }

    // Approved / Rejected cannot be inserted directly (validation rules),
    // so those timesheets are inserted as Draft and then updated.
    private static Timesheet__c makeTimesheet(Id employeeId, Id assignmentId, Date weekStart, String status) {
        Boolean needsUpdate = (status == 'Approved' || status == 'Rejected');

        Timesheet__c ts = new Timesheet__c(
            Employee__c = employeeId,
            Assignment__c = assignmentId,
            Week_Start_Date__c = weekStart,
            Status__c = needsUpdate ? 'Draft' : status
        );
        insert ts;

        if (status == 'Approved') {
            update new Timesheet__c(
                Id = ts.Id,
                Status__c = 'Approved',
                Approved_DateTime__c = System.now()
            );
        } else if (status == 'Rejected') {
            Timesheet__c upd = new Timesheet__c(Id = ts.Id, Status__c = 'Rejected');
            // Rejection needs a comment. If you know the real field name, replace this loop with
            // upd.Your_Comments_Field__c = 'Test rejection';
            for (String f : Schema.SObjectType.Timesheet__c.fields.getMap().keySet()) {
                if (f.contains('comment') && f.endsWith('__c')) {
                    upd.put(f, 'Test rejection');
                    break;
                }
            }
            update upd;
        }
        return ts;
    }

    // ============================================================
    // CALL / PARSE HELPERS
    // ============================================================
    private static RestResponse callApi(String employeeId, String year, String quarter) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/ReportsAPI/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JSON.serialize(new Map<String, Object>{
            'employeeId' => employeeId,
            'annualYear' => year,
            'quarter'    => quarter
        }));
        RestResponse res = new RestResponse();
        RestContext.request = req;
        RestContext.response = res;

        ReportsAPI.getMyReport();
        return res;
    }

    private static Map<String, Object> bodyOf(RestResponse res) {
        return (Map<String, Object>) JSON.deserializeUntyped(res.responseBody.toString());
    }

    private static Map<String, Object> card(Map<String, Object> body, String cardName) {
        return (Map<String, Object>) body.get(cardName);
    }

    private static Integer num(Map<String, Object> cardMap, String key) {
        return Integer.valueOf(String.valueOf(cardMap.get(key)));
    }

    private static Map<String, Object> firstRating(Map<String, Object> body, String listName) {
        List<Object> ratings = (List<Object>) body.get(listName);
        return (Map<String, Object>) ratings[0];
    }

    // ============================================================
    // 1. HAPPY PATH: timesheet + contract cards
    // ============================================================
    /*@isTest
    static void report_returnsTimesheetAndContractCards() {
        Review_Cycle_Setting__mdt q = quarterSetting();
        Contact manager  = makeContact('Manager');
        Contact employee = makeContact('Employee');
        ProjectAssignment__c contract = makeContract(employee.Id, manager.Id, 'Active');
        makeContract(employee.Id, manager.Id, 'Inactive'); // assigned, but not active

        // Three different weeks inside the quarter (one timesheet per week is allowed)
        Date week1 = mondayOnOrAfter(quarterStart(q));
        makeTimesheet(employee.Id, contract.Id, week1,               'Submitted');
        makeTimesheet(employee.Id, contract.Id, week1.addDays(7),    'Approved');
        makeTimesheet(employee.Id, contract.Id, week1.addDays(14),   'Draft');   // Draft is not "submitted"

        RestResponse res = callApi(employee.Id, String.valueOf(testYear()), q.DeveloperName);

        System.assertEquals(200, res.statusCode, 'Body: ' + res.responseBody.toString());
        Map<String, Object> body = bodyOf(res);

        Map<String, Object> ts = card(body, 'timesheetCard');
        System.assertEquals(2, num(ts, 'submittedTimesheets'), 'Submitted + Approved count, Draft does not');
        System.assertEquals(1, num(ts, 'approvedTimesheets'));

        Map<String, Object> contracts = card(body, 'contractCard');
        System.assertEquals(2, num(contracts, 'assignedContracts'));
        System.assertEquals(1, num(contracts, 'activeContracts'));

        Map<String, Object> expiry = card(body, 'contractExpiryCard');
        System.assertNotEquals('No active contract found.', expiry.get('nextExpiringContract'));
        System.assert(num(expiry, 'daysToNextContractExpiry') > 0, 'Contract ends in the future');
        System.assertNotEquals('N/A', expiry.get('nextExpiringContractEndDate'));
    }*/

    // ============================================================
    // 2. EMPLOYEE WITH NO DATA: every card falls back to its default
    // ============================================================
    @isTest
    static void report_employeeWithNoData_returnsDefaults() {
        Review_Cycle_Setting__mdt q = quarterSetting();
        Contact employee = makeContact('Empty');

        RestResponse res = callApi(employee.Id, String.valueOf(testYear()), q.DeveloperName);

        System.assertEquals(200, res.statusCode, 'Body: ' + res.responseBody.toString());
        Map<String, Object> body = bodyOf(res);

        System.assertEquals(0, num(card(body, 'timesheetCard'), 'submittedTimesheets'));
        System.assertEquals(0, num(card(body, 'timesheetCard'), 'approvedTimesheets'));
        System.assertEquals(0, num(card(body, 'contractCard'), 'assignedContracts'));
        System.assertEquals(0, num(card(body, 'contractCard'), 'activeContracts'));
        System.assertEquals(0, num(card(body, 'pendingCard'), 'pendingTimesheets'));
        System.assertEquals(0, num(card(body, 'pendingCard'), 'pendingLeaveRequests'));
        System.assertEquals(0, num(card(body, 'rejectedCard'), 'rejectedTimesheets'));
        System.assertEquals(0, num(card(body, 'rejectedCard'), 'rejectedLeaveRequests'));

        Map<String, Object> expiry = card(body, 'contractExpiryCard');
        System.assertEquals('No active contract found.', expiry.get('nextExpiringContract'));
        System.assertEquals('N/A', expiry.get('nextExpiringContractEndDate'));
        System.assertEquals(0, num(expiry, 'daysToNextContractExpiry'));

        System.assertEquals('No Manager Rating Found For This Quarter',
            firstRating(body, 'RatingsManagerType').get('Message'));
        System.assertEquals('No AI Rating Found For This Quarter',
            firstRating(body, 'RatingsAiType').get('Message'));
    }

    // ============================================================
    // 3. RATINGS FOUND
    // If these inserts fail with REQUIRED_FIELD_MISSING, add the missing fields below.
    // ============================================================
    @isTest
    static void report_ratingsFound_returnsRatingCards() {
        Review_Cycle_Setting__mdt q = quarterSetting();
        Contact employee = makeContact('Rated');
        String year = String.valueOf(testYear());
        String cycleKey = q.DeveloperName + '_' + year; // same key the API builds

        insert new Quarterly_Review_Form__c(
            Reviewee__c = employee.Id,
            Review_Cycle__c = cycleKey,
            Unique_Key__c = employee.Id + '_' + cycleKey
        );
        insert new Quarterly_AI_Review__c(
            Employee__c = employee.Id,
            AI_Review_Quarter__c = q.DeveloperName,
            AI_Review_Year__c = year,
            AI_Response_JSON__c = '4.5',
            Unique_Key__c = employee.Id + '_' + cycleKey   // only if this object also asks for it
        );

        RestResponse res = callApi(employee.Id, year, q.DeveloperName);

        System.assertEquals(200, res.statusCode, 'Body: ' + res.responseBody.toString());
        Map<String, Object> body = bodyOf(res);
        System.assertEquals('Ratings Found', firstRating(body, 'RatingsManagerType').get('Message'));
        System.assertEquals('Ratings Found', firstRating(body, 'RatingsAiType').get('Message'));
        System.assertEquals('4.5', firstRating(body, 'RatingsAiType').get('Rating'));
    }

    // ============================================================
    // 4. PENDING / REJECTED TIMESHEETS
    // The API filters on CALENDAR_YEAR(CreatedDate), so Test.setCreatedDate moves
    // the records into the requested year.
    // ============================================================
    //@isTest
    /*static void report_pendingAndRejectedTimesheets_areCounted() {
        Review_Cycle_Setting__mdt q = quarterSetting();
        Contact manager  = makeContact('Manager');
        Contact employee = makeContact('Employee');
        ProjectAssignment__c contract = makeContract(employee.Id, manager.Id, 'Active');

        Date week = mondayOnOrAfter(Date.newInstance(testYear(), 6, 1));
        Datetime createdInTestYear = Datetime.newInstance(testYear(), 6, 15, 10, 0, 0);

        Timesheet__c pending  = makeTimesheet(employee.Id, contract.Id, week,             'Pending');
        Timesheet__c rejected = makeTimesheet(employee.Id, contract.Id, week.addDays(7),  'Rejected');
        Test.setCreatedDate(pending.Id,  createdInTestYear);
        Test.setCreatedDate(rejected.Id, createdInTestYear);

        RestResponse res = callApi(employee.Id, String.valueOf(testYear()), q.DeveloperName);

        System.assertEquals(200, res.statusCode, 'Body: ' + res.responseBody.toString());
        Map<String, Object> body = bodyOf(res);
        System.assertEquals(1, num(card(body, 'pendingCard'),  'pendingTimesheets'));
        System.assertEquals(1, num(card(body, 'rejectedCard'), 'rejectedTimesheets'));
    }*/

    // ============================================================
    // 5. PENDING / REJECTED LEAVE REQUESTS
    // If these inserts fail with REQUIRED_FIELD_MISSING, add the missing fields below
    // (for example start / end date or leave type).
    // ============================================================
    //@isTest
    /*static void report_pendingAndRejectedLeaveRequests_areCounted() {
        Review_Cycle_Setting__mdt q = quarterSetting();
        Contact employee = makeContact('Leaver');

        Leave_Request__c pendingLeave  = new Leave_Request__c(
            Employee__c = employee.Id, Status__c = 'Pending',
            Type__c = firstPicklistValue(Schema.SObjectType.Leave_Request__c.getSObjectType(), 'Type__c'),
            Start_Date__c = Date.today().addDays(1),
            End_Date__c   = Date.today().addDays(2));
        Leave_Request__c rejectedLeave = new Leave_Request__c(
            Employee__c = employee.Id, Status__c = 'Rejected',
            Type__c = firstPicklistValue(Schema.SObjectType.Leave_Request__c.getSObjectType(), 'Type__c'),
            Start_Date__c = Date.today().addDays(3),
            End_Date__c   = Date.today().addDays(4));
        
        insert new List<Leave_Request__c>{ pendingLeave, rejectedLeave };

        Datetime createdInTestYear = Datetime.newInstance(testYear(), 6, 15, 10, 0, 0);
        Test.setCreatedDate(pendingLeave.Id,  createdInTestYear);
        Test.setCreatedDate(rejectedLeave.Id, createdInTestYear);

        RestResponse res = callApi(employee.Id, String.valueOf(testYear()), q.DeveloperName);

        System.assertEquals(200, res.statusCode, 'Body: ' + res.responseBody.toString());
        Map<String, Object> body = bodyOf(res);
        System.assertEquals(1, num(card(body, 'pendingCard'),  'pendingLeaveRequests'));
        System.assertEquals(1, num(card(body, 'rejectedCard'), 'rejectedLeaveRequests'));
    }*/

    // ============================================================
    // 6. ERROR RESPONSES (all return status 400)
    // ============================================================
    @isTest
    static void report_blankEmployeeId_returnsError() {
        Review_Cycle_Setting__mdt q = quarterSetting();

        RestResponse res = callApi(null, String.valueOf(testYear()), q.DeveloperName);

        System.assertEquals(400, res.statusCode);
        System.assert(res.responseBody.toString().contains('Employee record ID is required'));
    }

    @isTest
    static void report_unknownEmployee_returnsError() {
        Review_Cycle_Setting__mdt q = quarterSetting();
        Contact gone = makeContact('Gone');
        Id goneId = gone.Id;
        delete gone; // a valid Contact Id that no longer exists

        RestResponse res = callApi(goneId, String.valueOf(testYear()), q.DeveloperName);

        System.assertEquals(400, res.statusCode);
        System.assert(res.responseBody.toString().contains('Employee not found'));
    }

    @isTest
    static void report_unknownQuarter_returnsError() {
        Contact employee = makeContact('Employee');

        RestResponse res = callApi(employee.Id, String.valueOf(testYear()), 'NO_SUCH_QUARTER');

        System.assertEquals(400, res.statusCode);
        System.assert(res.responseBody.toString().contains('Quarter metadata details not found'));
    }

    // A non-numeric year makes Integer.valueOf throw, which the catch block turns into a 400
    @isTest
    static void report_invalidYear_returnsError() {
        Review_Cycle_Setting__mdt q = quarterSetting();
        Contact employee = makeContact('Employee');

        RestResponse res = callApi(employee.Id, 'abc', q.DeveloperName);

        System.assertEquals(400, res.statusCode);
    }
}