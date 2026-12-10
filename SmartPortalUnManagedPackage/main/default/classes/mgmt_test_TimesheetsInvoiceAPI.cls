/**
 * @description - Test class for TimesheetsInvoiceAPI.
 * @createdDate - 12/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@isTest
private class mgmt_test_TimesheetsInvoiceAPI {

    @testSetup
    static void setup() {
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Contact emp = new Contact(
            LastName     = 'Employee',
            Email        = 'emp@test.com',
            Status__c    = 'Active',
            Join_Date__c = Date.today().addYears(-1)
        );
        insert emp;

        Project__c proj = new Project__c(
            Name                 = 'EMP Portal',
            Account__c           = acc.Id,
            Category__c          = 'Development',
            Payment_Term_Days__c = 30,
            Taxation_Country__c  = Project__c.Taxation_Country__c.getDescribe().getPicklistValues()[0].getValue(),
            Billing_Cycle__c     = Project__c.Billing_Cycle__c.getDescribe().getPicklistValues()[0].getValue()
        );
        insert proj;

        insert new ProjectAssignment__c(
            Project__c    = proj.Id,
            Employee__c   = emp.Id,
            Start_Date__c = Date.today().addMonths(-3),
            End_Date__c   = Date.today().addMonths(3)
        );
    }

    // ---------- helpers ----------

    private static Object callApi(String rawBody) {
        RestRequest req = new RestRequest();
        req.requestURI  = '/services/apexrest/TimesheetsInvoiceAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf(rawBody);
        RestContext.request  = req;
        RestContext.response = new RestResponse();

        TimesheetsInvoiceAPI.fetchEntryAndInvoice();

        return JSON.deserializeUntyped(RestContext.response.responseBody.toString());
    }

    private static Object callApiWithId(Id timesheetId) {
        return callApi(JSON.serialize(new Map<String, Object>{ 'timesheetId' => timesheetId }));
    }

    private static Timesheet__c makeTimesheet() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'emp@test.com' LIMIT 1];
        ProjectAssignment__c pa = [SELECT Id FROM ProjectAssignment__c LIMIT 1];

        // Monday of last week (week start must be a Monday)
        Date monday = Date.newInstance(1900, 1, 1);
        Date thisMonday = Date.today().addDays(-Math.mod(monday.daysBetween(Date.today()), 7));

        Timesheet__c ts = new Timesheet__c(
            Employee__c        = emp.Id,
            Assignment__c      = pa.Id,
            Week_Start_Date__c = thisMonday.addDays(-7),
            Status__c          = 'Pending For Approval'
        );
        insert ts;
        return ts;
    }

    private static void addEntries(Timesheet__c ts, Integer count) {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'emp@test.com' LIMIT 1];
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];

        List<Timesheet_entry__c> entries = new List<Timesheet_entry__c>();
        for (Integer i = 0; i < count; i++) {
            entries.add(new Timesheet_entry__c(
                Timesheet__c     = ts.Id,
                Employee__c      = emp.Id,
                Project__c       = proj.Id,
                Entry_Date__c    = ts.Week_Start_Date__c.addDays(i),
                Start_Time__c    = Time.newInstance(9, 0, 0, 0),
                Finish_Time__c   = Time.newInstance(17, 0, 0, 0),
                Break_Minutes__c = 30
            ));
        }
        insert entries;
    }

    private static Invoice__c makeInvoiceAndLink(Timesheet__c ts) {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'emp@test.com' LIMIT 1];
        ProjectAssignment__c pa = [SELECT Id FROM ProjectAssignment__c LIMIT 1];

        Invoice__c inv = new Invoice__c(
            Contact__c            = emp.Id,
            Project_Assignment__c = pa.Id
        );
        insert inv;

        // Update with a fresh record (only Id + changed field) to avoid
        // re-sending fields the org blocks on update
        update new Timesheet__c(Id = ts.Id, Invoice_Number__c = inv.Id);
        return inv;
    }

    // ---------- tests ----------

    @isTest
    static void testBlankTimesheetId() {
        Object res = callApi('{"timesheetId":""}');
        System.assertEquals(400, RestContext.response.statusCode);
        System.assertEquals('timesheetId is required.', (String) res);
    }

    @isTest
    static void testTimesheetNotFound() {
        Id fakeId = Id.valueOf(Timesheet__c.SObjectType.getDescribe().getKeyPrefix() + '000000000001');
        Object res = callApiWithId(fakeId);
        System.assertEquals(404, RestContext.response.statusCode);
        System.assertEquals('Timesheet not found.', (String) res);
    }

    @isTest
    static void testNoEntries_noInvoice() {
        Timesheet__c ts = makeTimesheet();

        Map<String, Object> res = (Map<String, Object>) callApiWithId(ts.Id);

        System.assertEquals(200, RestContext.response.statusCode);
        System.assertEquals(0, res.get('noOfEntries'));
        String msg = (String) res.get('msg');
        System.assert(msg.contains('No Entries Found'), msg);
        System.assert(msg.contains('No Invoice is linked'), msg);
    }

    @isTest
    static void testWithEntries_noInvoice() {
        Timesheet__c ts = makeTimesheet();
        addEntries(ts, 3);

        Map<String, Object> res = (Map<String, Object>) callApiWithId(ts.Id);

        System.assertEquals(200, RestContext.response.statusCode);
        System.assertEquals(3, res.get('noOfEntries'));
        String msg = (String) res.get('msg');
        System.assert(msg.contains('Timesheet entries fetched successfully'), msg);
        System.assert(msg.contains('No Invoice is linked'), msg);
    }

    @isTest
    static void testWithInvoice_noPdf() {
        Timesheet__c ts = makeTimesheet();
        addEntries(ts, 2);
        makeInvoiceAndLink(ts);

        Map<String, Object> res = (Map<String, Object>) callApiWithId(ts.Id);

        System.assertEquals(200, RestContext.response.statusCode);
        String msg = (String) res.get('msg');
        System.assert(msg.contains('Invoice fetched successfully'), msg);
        System.assert(msg.contains('PDF is not generated yet.'), msg);
        System.assertEquals(null, res.get('pdfDocumentId'));
        System.assertEquals(1, ((List<Object>) res.get('invoice')).size());
    }

    @isTest
    static void testWithInvoice_andPdf() {
        Timesheet__c ts = makeTimesheet();
        addEntries(ts, 2);
        Invoice__c inv = makeInvoiceAndLink(ts);

        // PDF attached to the invoice (FileExtension is derived from PathOnClient)
        insert new ContentVersion(
            Title                   = 'Invoice',
            PathOnClient            = 'invoice.pdf',
            VersionData             = Blob.valueOf('dummy pdf'),
            FirstPublishLocationId  = inv.Id
        );

        Map<String, Object> res = (Map<String, Object>) callApiWithId(ts.Id);

        System.assertEquals(200, RestContext.response.statusCode);
        System.assertNotEquals(null, res.get('pdfDocumentId'));
        String msg = (String) res.get('msg');
        System.assert(!msg.contains('PDF is not generated yet.'), msg);
    }

    @isTest
    static void testInvalidJson_exceptionPath() {
        callApi('this is not json');
        System.assertEquals(404, RestContext.response.statusCode);
    }
}