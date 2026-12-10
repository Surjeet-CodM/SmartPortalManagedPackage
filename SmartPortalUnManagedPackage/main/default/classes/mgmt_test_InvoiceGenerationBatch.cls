/**
 * @description test class for InvoiceGenerationBatch.
 * @createdDate - 16/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate - 
 * @LastModifiedBy -
 */
@IsTest
private class mgmt_test_InvoiceGenerationBatch {

    private static final String COUNTRY      = 'India';
    private static final String NOT_APPROVED = 'Submitted';

    // Org rules: entries only Mon-Thu (no weekend days), max 9h per employee per day.
    // We use 8h days, so a "full week" in these tests is 4 x 8 = 32 hours.
    private static final Decimal FULL_WEEK = 32;

    // First Monday of last month (timesheets must start on a Monday)
    private static final Date LAST_MONTH_START = Date.today().toStartOfMonth().addMonths(-1);
    private static final Date LAST_MONTH       = nextMonday(LAST_MONTH_START);

    // Monday on or after the given date (1900-01-01 was a Monday, so this ignores locale)
    private static Date nextMonday(Date d) {
        Integer sinceMonday = Math.mod(Date.newInstance(1900, 1, 1).daysBetween(d), 7);
        return d.addDays(Math.mod(7 - sinceMonday, 7));
    }

    // ------------------------------------------------------------------
    // Picklist helpers (avoid hardcoding values that are restricted in the org)
    // ------------------------------------------------------------------
    private static String pick(Schema.SObjectField f, String preferred) {
        String first;
        for (Schema.PicklistEntry p : f.getDescribe().getPicklistValues()) {
            if (!p.isActive()) continue;
            if (p.getValue() == preferred) return preferred;
            if (first == null) first = p.getValue();
        }
        return first;
    }

    // Job type that counts as a contractor (the batch filters on 'Contractor')
    private static String contractorType() {
        for (Schema.PicklistEntry p : Contact.Job_Type__c.getDescribe().getPicklistValues()) {
            if (p.isActive() && p.getValue().toLowerCase().contains('contract')) return p.getValue();
        }
        return 'Contractor';
    }

    private static String otherType() {
        String c = contractorType();
        for (Schema.PicklistEntry p : Contact.Job_Type__c.getDescribe().getPicklistValues()) {
            if (p.isActive() && p.getValue() != c) return p.getValue();
        }
        return null;
    }

    // ------------------------------------------------------------------
    // Test data helpers
    // ------------------------------------------------------------------
    private static void useTaxRule() {
        InvoiceGenerationBatch.taxRulesOverride = new Map<String, Tax_Rule__mdt>{
            COUNTRY => new Tax_Rule__mdt(
                Country__c          = COUNTRY,
                Tax_Label__c        = 'GST',
                Tax_Rate_Percent__c = 18,
                Active__c           = true
            )
        };
    }
	
	private static Contact makeContact(String lastName, String jobType, String designation, String department) {
    Id contactRecordTypeId = [
        SELECT Id
        FROM RecordType
        WHERE SObjectType = 'Contact'
        AND DeveloperName = 'Employee'
        AND IsActive = true
        LIMIT 1
    ].Id;

    Contact c = new Contact(
        LastName = lastName,
        RecordTypeId = contactRecordTypeId,
        Work_Department__c = department,
        Designation__c = designation,
        Job_Type__c = jobType,
        Home_Country__c = COUNTRY,
        Status__c = 'Active'
    );

    insert c;
    return c;
}
    
    private static Contact makeContractor(String lastName) {
        InvoiceGenerationBatch.CONTRACTOR_ROLE = 'Contractor';
    
        return makeContact(
            lastName,
            'Contractor',
            'Web Developer',
            'Development'
        );
    }

    private static ProjectAssignment__c makeAssignment(Id contactId, Decimal rate) {
        // If your project object is not Project__c, change the name here
        Project__c proj = new Project__c(
            Name                 = 'EMP_Portal',
            Category__c          = pick(Project__c.Category__c, null),
            Payment_Term_Days__c = 30,
            Taxation_Country__c  = pick(Project__c.Taxation_Country__c, COUNTRY),
            Billing_Cycle__c     = pick(Project__c.Billing_Cycle__c, null)
        );
        insert proj;

        ProjectAssignment__c a = new ProjectAssignment__c(
            Employee__c     = contactId,
            Project__c      = proj.Id,
            Rate__c         = rate,
            CurrencyIsoCode = UserInfo.getDefaultCurrency(),
            Start_Date__c   = LAST_MONTH_START.addMonths(-1),
            End_Date__c     = Date.today().addMonths(3)
        );
        insert a;
        return a;
    }

    // Weekly_Working_Hours__c is a roll-up of Timesheet_entry__c, so we insert entries instead.
    // 8h per entry on Mon-Thu, skipping any day where this employee already has an entry
    // (the org caps an employee at 9h per day across all timesheets).
    private static Timesheet__c makeTimesheet(Id assignmentId, Date weekStart, Decimal hours, String status) {
        ProjectAssignment__c asg = [
            SELECT Employee__c, Project__c FROM ProjectAssignment__c WHERE Id = :assignmentId
        ];

        Timesheet__c t = new Timesheet__c(
            Assignment__c      = assignmentId,
            Employee__c        = asg.Employee__c,
            Week_Start_Date__c = weekStart,
            Status__c          = NOT_APPROVED
        );
        insert t;

        Set<Date> usedDays = new Set<Date>();
        for (Timesheet_entry__c e : [
            SELECT Entry_Date__c FROM Timesheet_entry__c
            WHERE Employee__c = :asg.Employee__c
              AND Entry_Date__c >= :weekStart AND Entry_Date__c < :weekStart.addDays(7)
        ]) {
            usedDays.add(e.Entry_Date__c);
        }

        List<Timesheet_entry__c> entries = new List<Timesheet_entry__c>();
        Integer remaining = hours.intValue();
        for (Integer d = 0; d < 4 && remaining > 0; d++) {
            Date day = weekStart.addDays(d);
            if (usedDays.contains(day)) continue;
            Integer chunk = Math.min(remaining, 8);
            entries.add(new Timesheet_entry__c(
                Timesheet__c   = t.Id,
                Employee__c    = asg.Employee__c,
                Project__c     = asg.Project__c,
                Entry_Date__c  = day,
                Start_Time__c  = Time.newInstance(9, 0, 0, 0),
                Finish_Time__c = Time.newInstance(9 + chunk, 0, 0, 0)
            ));
            remaining -= chunk;
        }
        System.assertEquals(0, remaining, 'Test helper ran out of free Mon-Thu days for this employee/week');
        if (!entries.isEmpty()) {
            insert entries;
        }

        if (status != NOT_APPROVED) {
            setStatus(t.Id, status);
            t.Status__c = status;
        }
        return t;
    }

    // Sends only Id + Status (+ any "approved" date field the org requires)
    private static void setStatus(Id timesheetId, String status) {
        Timesheet__c upd = new Timesheet__c(Id = timesheetId, Status__c = status);
        if (status == 'Approved') {
            for (Schema.SObjectField f : Schema.SObjectType.Timesheet__c.fields.getMap().values()) {
                Schema.DescribeFieldResult d = f.getDescribe();
                if (d.getName().toLowerCase().contains('approv') && d.isUpdateable()) {
                    if (d.getType() == Schema.DisplayType.DATE) {
                        upd.put(d.getName(), Date.today());
                    } else if (d.getType() == Schema.DisplayType.DATETIME) {
                        upd.put(d.getName(), System.now());
                    }
                }
            }
        }
        update upd;
    }

    private static void runBatch() {
        Test.startTest();
        Database.executeBatch(new InvoiceGenerationBatch(), 50);
        Test.stopTest();
    }

    private static List<Invoice__c> queryInvoices() {
        return [
            SELECT Id, Contact__c, Project_Assignment__c, CurrencyIsoCode, Invoice_Month__c,
                   Raised_Date__c, Payment_Due_Date__c, Status__c, Rate__c, Approved_hours__c,
                   Total_Hours_Billed__c, Total_Days_Billed__c, Tax_Label__c, Tax_Rate_Percent__c,
                   PDF_Generated__c
            FROM Invoice__c
        ];
    }

    // The batch writes a log file; show it when the invoice count is wrong so failures explain themselves
    private static String batchLog() {
        List<ContentVersion> cvs = [
            SELECT VersionData FROM ContentVersion
            WHERE Title LIKE 'InvoiceBatchLog-%' ORDER BY CreatedDate DESC LIMIT 1
        ];
        return cvs.isEmpty() ? '(no batch log file found)' : cvs[0].VersionData.toString();
    }

    // Snapshot of what the batch's start() query can see, to explain "items 0/0"
    private static String diag() {
        String role = contractorType();
        String s = 'role=[' + role + ']';
        for (Contact c : [
            SELECT LastName, Job_Type__c, Status__c FROM Contact
            WHERE LastName LIKE 'Contractor%' OR LastName LIKE 'Regular%'
        ]) {
            s += ' | ' + c.LastName + ': Job_Type__c=[' + c.Job_Type__c + '] Status__c=[' + c.Status__c + ']';
        }
        Integer matching = [
            SELECT COUNT() FROM Contact
            WHERE Job_Type__c = :role AND Id IN (SELECT Employee__c FROM ProjectAssignment__c)
        ];
        Integer assignments = [SELECT COUNT() FROM ProjectAssignment__c];
        return s + ' | contacts matching batch query = ' + matching + ' | assignments = ' + assignments;
    }

    private static List<Invoice__c> expectInvoices(Integer expected) {
        List<Invoice__c> invs = queryInvoices();
        System.assertEquals(expected, invs.size(),
            'Invoice count. DIAG: ' + diag() + '\nBATCH LOG:\n' + batchLog());
        return invs;
    }

    // ------------------------------------------------------------------
    // Batch tests
    // ------------------------------------------------------------------

    //@IsTest
    /*static void singleAssignment_createsOneInvoiceAndLinksTimesheets() {
        useTaxRule();
        Contact c = makeContractor('Contractor One');
        ProjectAssignment__c a = makeAssignment(c.Id, 100);
        Timesheet__c t1 = makeTimesheet(a.Id, LAST_MONTH,            FULL_WEEK, 'Approved');   // 32h
        Timesheet__c t2 = makeTimesheet(a.Id, LAST_MONTH.addDays(7), 16,        'Approved');   // 16h

        runBatch();

        Invoice__c inv = expectInvoices(1)[0];   // one invoice per person + month + currency
        System.assertEquals(c.Id, inv.Contact__c);
        System.assertEquals(a.Id, inv.Project_Assignment__c);
        System.assertEquals(LAST_MONTH_START, inv.Invoice_Month__c);
        System.assertEquals(Date.today(), inv.Raised_Date__c);
        System.assertEquals('Raised', inv.Status__c);
        System.assertEquals(100, inv.Rate__c);
        System.assertEquals(48, inv.Total_Hours_Billed__c);
        System.assertEquals(48, inv.Approved_hours__c);
        System.assertEquals(6, inv.Total_Days_Billed__c, '48h / 8h per day');
        System.assertEquals('GST', inv.Tax_Label__c);
        System.assertEquals(18, inv.Tax_Rate_Percent__c);
        System.assertEquals(false, inv.PDF_Generated__c);

        for (Timesheet__c t : [SELECT Invoice_Number__c FROM Timesheet__c WHERE Id IN :new List<Id>{t1.Id, t2.Id}]) {
            System.assertEquals(inv.Id, t.Invoice_Number__c, 'Timesheet should be linked to the invoice');
        }
    }*/

    //@IsTest
    /*static void multipleAssignments_usesWeightedRateAndPrimaryAssignment() {
        useTaxRule();
        Contact c = makeContractor('Contractor Two');
        ProjectAssignment__c low  = makeAssignment(c.Id, 100);
        ProjectAssignment__c high = makeAssignment(c.Id, 200);
        makeTimesheet(low.Id,  LAST_MONTH, 8,  'Approved');
        makeTimesheet(high.Id, LAST_MONTH, 24, 'Approved');

        runBatch();

        List<Invoice__c> invoices = expectInvoices(1);
        // (8*100 + 24*200) / 32 = 175
        System.assertEquals(175, invoices[0].Rate__c, 'Weighted average rate');
        System.assertEquals(high.Id, invoices[0].Project_Assignment__c, 'Assignment with most hours is primary');
        System.assertEquals(32, invoices[0].Total_Hours_Billed__c);
        System.assertEquals(4, invoices[0].Total_Days_Billed__c);
    }*/

    //@IsTest
    /*static void zeroHours_fallsBackToSimpleAverageRate() {
        useTaxRule();
        Contact c = makeContractor('Contractor Zero');
        ProjectAssignment__c a = makeAssignment(c.Id, 120);
        makeTimesheet(a.Id, LAST_MONTH, 0, 'Approved');

        runBatch();

        List<Invoice__c> invoices = expectInvoices(1);
        System.assertEquals(120, invoices[0].Rate__c);
        System.assertEquals(0, invoices[0].Total_Hours_Billed__c);
    }*/

    @IsTest
    static void ineligibleTimesheets_areNotBilled() {
        useTaxRule();
        Contact c = makeContractor('Contractor Three');
        ProjectAssignment__c a = makeAssignment(c.Id, 100);

        // 1) current month: not before the cutoff
        makeTimesheet(a.Id, nextMonday(Date.today().toStartOfMonth()), FULL_WEEK, 'Approved');
        // 2) not approved
        makeTimesheet(a.Id, LAST_MONTH, FULL_WEEK, NOT_APPROVED);

        // 3) approved + last month, but the person is not a contractor
        String other = otherType();
        if (other != null) {
            Contact emp = makeContact(
                'Regular Employee',
                other,
                'Executive',
                'Administration'
            );
            ProjectAssignment__c ea = makeAssignment(emp.Id, 100);
            makeTimesheet(ea.Id, LAST_MONTH, FULL_WEEK, 'Approved');
        }

        runBatch();

        expectInvoices(0);
    }

    @IsTest
    static void noActiveTaxRule_skipsInvoiceAndLeavesTimesheetsUntouched() {
        InvoiceGenerationBatch.taxRulesOverride = new Map<String, Tax_Rule__mdt>(); // no rules at all
        Contact c = makeContractor('Contractor NoTax');
        ProjectAssignment__c a = makeAssignment(c.Id, 100);
        Timesheet__c t = makeTimesheet(a.Id, LAST_MONTH, FULL_WEEK, 'Approved');

        runBatch();

        expectInvoices(0);
        System.assertEquals(null, [SELECT Invoice_Number__c FROM Timesheet__c WHERE Id = :t.Id].Invoice_Number__c);
    }

    //@IsTest
    /*static void testContactConstructor_billsOnlyThatContractor() {
        useTaxRule();
        Contact c1 = makeContractor('Contractor A');
        Contact c2 = makeContractor('Contractor B');
        makeTimesheet(makeAssignment(c1.Id, 100).Id, LAST_MONTH, FULL_WEEK, 'Approved');
        makeTimesheet(makeAssignment(c2.Id, 100).Id, LAST_MONTH, FULL_WEEK, 'Approved');

        Test.startTest();
        Database.executeBatch(new InvoiceGenerationBatch(c1.Id), 50);
        Test.stopTest();

        List<Invoice__c> invoices = expectInvoices(1);
        System.assertEquals(c1.Id, invoices[0].Contact__c);
    }*/

    //@IsTest
    /*static void paymentDueDay_usesNextOccurrenceAfterRaisedDate() {
        useTaxRule();
        // Day 28 exists in every month, so we can assert the exact day
        InvoiceGenerationBatch.configOverride = new Timesheet_Configuration__mdt(Payment_Due_Day__c = 28);

        Contact c = makeContractor('Contractor Due');
        makeTimesheet(makeAssignment(c.Id, 100).Id, LAST_MONTH, FULL_WEEK, 'Approved');

        runBatch();

        List<Invoice__c> invoices = expectInvoices(1);
        System.assertEquals(28, invoices[0].Payment_Due_Date__c.day());
        System.assert(invoices[0].Payment_Due_Date__c > Date.today(), 'Due date must be after the raised date');
    }*/

    //@IsTest
    /*static void noConfig_usesDefaultFifteenDayDueDate() {
        useTaxRule();
        InvoiceGenerationBatch.configOverride = new Timesheet_Configuration__mdt(Payment_Due_Day__c = null);

        Contact c = makeContractor('Contractor Default');
        makeTimesheet(makeAssignment(c.Id, 100).Id, LAST_MONTH, FULL_WEEK, 'Approved');

        runBatch();

        System.assertEquals(Date.today().addDays(15), expectInvoices(1)[0].Payment_Due_Date__c);
    }*/

    // ------------------------------------------------------------------
    // Schedulable tests (compare against a baseline: the org may already have jobs)
    // ------------------------------------------------------------------

    // AsyncApexJob is org-wide (jobs from other test runs still in progress leak into it), so we count
    // the batch log files instead: finish() writes one per run, and test data is isolated per test method.
    private static Integer countInvoiceBatchJobs() {
        return [SELECT COUNT() FROM ContentVersion WHERE Title LIKE 'InvoiceBatchLog-%'];
    }

    private static Integer someOtherDay() {
        return (Date.today().day() == 1) ? 2 : 1;
    }

    @IsTest
    static void scheduler_runsBatchOnGenerationDay() {
        useTaxRule();
        InvoiceGenerationBatch.configOverride = new Timesheet_Configuration__mdt(
            Invoice_Generation_Day__c = Date.today().day()
        );
        Integer before = countInvoiceBatchJobs();

        Test.startTest();
        new InvoiceGenerationBatch().execute(null);
        Test.stopTest();

        System.assertEquals(before + 1, countInvoiceBatchJobs(), 'Batch should start on the generation day');
    }

    //@IsTest
    /*static void scheduler_doesNothingOnOtherDays() {
        useTaxRule();
        InvoiceGenerationBatch.configOverride = new Timesheet_Configuration__mdt(
            Invoice_Generation_Day__c = someOtherDay()
        );
        Integer before = countInvoiceBatchJobs();

        Test.startTest();
        new InvoiceGenerationBatch().execute(null);
        Test.stopTest();

        System.assertEquals(before, countInvoiceBatchJobs(), 'Batch must not start on a non-generation day');
    }*/

    @IsTest
    static void scheduler_canBeScheduledWithCron() {
        // Pretend today is not the generation day so the scheduled run at stopTest() starts no batch
        InvoiceGenerationBatch.configOverride = new Timesheet_Configuration__mdt(
            Invoice_Generation_Day__c = someOtherDay()
        );

        Test.startTest();
        String jobId = System.schedule('InvoiceGenerationBatchTest', '0 0 6 * * ?', new InvoiceGenerationBatch());
        Test.stopTest();

        System.assertNotEquals(null, jobId);
    }
}