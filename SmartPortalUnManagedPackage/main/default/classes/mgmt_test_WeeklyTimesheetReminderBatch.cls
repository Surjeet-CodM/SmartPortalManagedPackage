/**
 * @description - Test class for WeeklyTimesheetReminderBatch.
 * @createdDate - 13/11/2026
 * @createdBy -
 * @LastModifiedDate -
 * @LastModifiedBy -
 *
 * How the assertions work (the batch no longer creates Notification__c records):
 *  1. start() is called directly and its query locator is read, so we assert exactly
 *     WHICH timesheets the batch picks up (week, Active assignment, not Approved, demo mode).
 *  2. execute() is then called directly in the test's own context, so
 *     Limits.getEmailInvocations() tells us whether the batch sent an email:
 *       1 = emails were sent in that chunk, 0 = nothing was sent.
 *  3. One test runs the real Database.executeBatch and checks the job finished without errors.
 *
 * NullPointerException safety:
 *  - A StubContext is passed to start()/execute() instead of null, so the batch can safely
 *    call bc.getJobId() etc.
 *  - Every schema lookup (field / object by name) is checked, so a wrong API name fails
 *    with a clear message instead of a vague NullPointerException.
 */
@isTest
private class mgmt_test_WeeklyTimesheetReminderBatch {

    // ============================================================
    // STUB BATCHABLE CONTEXT (used instead of null)
    // ============================================================
    private class StubContext implements Database.BatchableContext {
        public Id getJobId()      { return null; }
        public Id getChildJobId() { return null; }
    }

    // ============================================================
    // DATE HELPERS (same logic as the batch's start() method)
    // ============================================================
    private static Date currentMonday() {
        Date today = Date.today();
        Integer dayOfWeek = Integer.valueOf(
            DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0)).format('u')
        );
        return today.addDays(-(dayOfWeek - 1));
    }

    private static Date previousWeekStart() {
        return currentMonday().addDays(-7);
    }

    // ============================================================
    // SCHEMA HELPERS (fail loudly with a clear message, never a bare NPE)
    // ============================================================
    // The objects belong to a managed package (e.g. SmartPortal__Timesheet__c), so dynamic
    // field names must carry the same prefix (SmartPortal__Assignment__c). These helpers try
    // the plain name first, then the name with the object's namespace prefix.
    private static String nsPrefix(Schema.SObjectType objType) {
        String objName = String.valueOf(objType);
        return objName.countMatches('__') >= 2 ? objName.substringBefore('__') + '__' : '';
    }

    // Returns the real API name of a field on the given object
    private static String realFieldName(Schema.SObjectType objType, String fieldName) {
        Map<String, Schema.SObjectField> fieldMap = objType.getDescribe().fields.getMap();
        if (fieldMap.containsKey(fieldName)) {
            return fieldName;
        }
        String prefixed = nsPrefix(objType) + fieldName;
        System.assert(fieldMap.containsKey(prefixed),
            'Field not found: ' + objType + '.' + fieldName + ' (also tried ' + prefixed + ')');
        return prefixed;
    }

    private static Schema.DescribeFieldResult fieldDescribe(Schema.SObjectType objType, String fieldName) {
        return objType.getDescribe().fields.getMap().get(realFieldName(objType, fieldName)).getDescribe();
    }

    // Sets a field on an SObject using its real (namespace-aware) API name
    private static void putField(SObject rec, String fieldName, Object value) {
        rec.put(realFieldName(rec.getSObjectType(), fieldName), value);
    }

    private static String firstPicklistValue(Schema.SObjectType objType, String fieldName) {
        List<Schema.PicklistEntry> entries = fieldDescribe(objType, fieldName).getPicklistValues();
        return entries.isEmpty() ? null : entries[0].getValue();
    }

    // ============================================================
    // TEST DATA HELPERS
    // ============================================================
    private static Contact makeContact(String lastName, String email, Id managerId) {
        Contact c = new Contact(
            LastName = lastName,
            Personal_Email__c = email,
            Manager__c = managerId,
            Status__c = 'Active'
        );
        insert c;
        return c;
    }

    // The Assignment object's API name is read from the Timesheet__c.Assignment__c lookup,
    // so this works whatever the object is called in your org.
    private static SObject makeAssignment(Id employeeId, Id assignmentManagerId, String status) {
        List<Schema.SObjectType> asgTypes =
            fieldDescribe(Timesheet__c.SObjectType, 'Assignment__c').getReferenceTo();
        System.assert(!asgTypes.isEmpty(), 'Timesheet Assignment lookup has no reference target');
        Schema.SObjectType asgType = asgTypes[0];

        SObject a = asgType.newSObject();
        putField(a, 'Status__c', status);
        putField(a, 'Assignment_Manager__c', assignmentManagerId);
        putField(a, 'Rate__c', 10);
        putField(a, 'Start_Date__c', Date.today().addDays(-120));
        putField(a, 'End_Date__c',   Date.today().addDays(120));
        putField(a, 'Employee__c', employeeId);

        List<Schema.SObjectType> projTypes = fieldDescribe(asgType, 'Project__c').getReferenceTo();
        System.assert(!projTypes.isEmpty(), 'Assignment Project lookup has no reference target');
        Schema.SObjectType projType = projTypes[0];

        SObject proj = projType.newSObject();
        putField(proj, 'Category__c', 'Internal');
        putField(proj, 'Payment_Term_Days__c', 30);
        putField(proj, 'Taxation_Country__c', firstPicklistValue(projType, 'Taxation_Country__c'));
        putField(proj, 'Billing_Cycle__c',    firstPicklistValue(projType, 'Billing_Cycle__c'));
        insert proj;

        putField(a, 'Project__c', proj.Id);
        insert a;
        return a;
    }

    // Approved / Rejected cannot be inserted directly (validation rules),
    // so those timesheets are inserted as Draft and then updated.
    private static Timesheet__c makeTimesheet(
        Id employeeId, Id assignmentId, Id approverId, Date weekStart, String status
    ) {
        Boolean needsUpdate = (status == 'Approved' || status == 'Rejected');

        Timesheet__c ts = new Timesheet__c(
            Employee__c = employeeId,
            Assignment__c = assignmentId,
            Timesheet_Approver__c = approverId,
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
    // RUN HELPERS
    // ============================================================

    // The timesheets the batch's start() query would hand to execute()
    private static List<Timesheet__c> selected(WeeklyTimesheetReminderBatch batchInstance) {
        List<Timesheet__c> result = new List<Timesheet__c>();
        Database.QueryLocator locator = (Database.QueryLocator) batchInstance.start(new StubContext());
        Database.QueryLocatorIterator it = locator.iterator();
        while (it.hasNext()) {
            result.add((Timesheet__c) it.next());
        }
        return result;
    }

    /*
     * Asserts how many timesheets start() picks up, runs execute() on them and asserts
     * whether an email send happened (1 = emails sent in the chunk, 0 = none).
     */
    private static void assertRun(
        WeeklyTimesheetReminderBatch batchInstance, Integer expectedSelected, Integer expectedEmailCalls
    ) {
        List<Timesheet__c> scope = selected(batchInstance);
        System.assertEquals(expectedSelected, scope.size(),
            'Number of timesheets picked up by start()');

        Test.startTest(); // resets governor limits, so the email counter starts at 0
        batchInstance.execute(new StubContext(), scope);
        Integer emailCalls = Limits.getEmailInvocations();
        Test.stopTest();

        System.assertEquals(expectedEmailCalls, emailCalls,
            'Email send calls (1 = reminder email(s) sent, 0 = none)');
    }

    // ============================================================
    // 1. NOT SUBMITTED -> EMAIL TO THE EMPLOYEE
    // ============================================================
    @isTest
    static void draftTimesheet_sendsEmployeeEmail() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Draft');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 1);
    }

    @isTest
    static void rejectedTimesheet_sendsEmployeeEmail() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Rejected');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 1);
    }

    @isTest
    static void blankStatus_sendsEmployeeEmail() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), null);

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 1);
    }

    // Employee has no email address at all: timesheet is picked up, but no email can be sent
    @isTest
    static void employeeWithoutEmail_sendsNothing() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('NoEmail', null, manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Draft');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 0);
    }

    // ============================================================
    // 2. SUBMITTED -> EMAIL TO THE APPROVER
    // ============================================================
    @isTest
    static void submittedTimesheet_sendsApproverEmail() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Submitted');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 1);
    }

    @isTest
    static void pendingForApproval_sendsApproverEmail() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Pending For Approval');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 1);
    }

    // Approver exists but has no email address: nothing can be sent
    @isTest
    static void approverWithoutEmail_sendsNothing() {
        Contact manager  = makeContact('Manager', null, null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Submitted');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 0);
    }

    // ============================================================
    // 3. APPROVER FALLBACK ORDER
    // ============================================================
    @isTest
    static void approver_fallsBackToTimesheetApprover() {
        Contact empManager = makeContact('EmpManager', 'em@test.com', null);
        Contact tsApprover = makeContact('TsApprover', 'tsa@test.com', null);
        Contact employee   = makeContact('Employee', 'employee@test.com', empManager.Id);
        // No Assignment Manager
        SObject asg = makeAssignment(employee.Id, null, 'Active');
        makeTimesheet(employee.Id, asg.Id, tsApprover.Id, previousWeekStart(), 'Submitted');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 1);
    }

    @isTest
    static void approver_fallsBackToEmployeeManager() {
        Contact empManager = makeContact('EmpManager', 'em@test.com', null);
        Contact employee   = makeContact('Employee', 'employee@test.com', empManager.Id);
        // No Assignment Manager, no Timesheet Approver
        SObject asg = makeAssignment(employee.Id, null, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Submitted');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 1);
    }

    @isTest
    static void noApproverAnywhere_sendsNothing() {
        Contact employee = makeContact('Employee', 'employee@test.com', null);
        SObject asg = makeAssignment(employee.Id, null, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Submitted');

        assertRun(new WeeklyTimesheetReminderBatch(), 1, 0);
    }

    // ============================================================
    // 4. TIMESHEETS THE BATCH MUST NOT PICK UP
    // ============================================================
    @isTest
    static void approvedTimesheet_isNotPickedUp() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Approved');

        assertRun(new WeeklyTimesheetReminderBatch(), 0, 0);
    }

    @isTest
    static void inactiveAssignment_isNotPickedUp() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Inactive'); // adjust to a valid non-Active value
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Draft');

        assertRun(new WeeklyTimesheetReminderBatch(), 0, 0);
    }

    @isTest
    static void normalMode_ignoresOtherWeeks() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart().addDays(-7), 'Draft'); // two weeks ago
        makeTimesheet(employee.Id, asg.Id, null, currentMonday(), 'Draft');                 // current week

        assertRun(new WeeklyTimesheetReminderBatch(), 0, 0);
    }

    // ============================================================
    // 5. DEMO MODE
    // ============================================================
    @isTest
    static void demoMode_picksOneEmployee_andOlderWeeks() {
        Contact manager = makeContact('Manager', 'manager@test.com', null);
        Contact demoEmp = makeContact('DemoEmp', 'demo@test.com', manager.Id);
        Contact other   = makeContact('Other', 'other@test.com', manager.Id);
        SObject demoAsg  = makeAssignment(demoEmp.Id, manager.Id, 'Active');
        SObject otherAsg = makeAssignment(other.Id, manager.Id, 'Active');

        // Demo employee: previous week + 2 older weeks (all unapproved), 1 approved
        makeTimesheet(demoEmp.Id, demoAsg.Id, null, previousWeekStart(), 'Draft');
        makeTimesheet(demoEmp.Id, demoAsg.Id, null, previousWeekStart().addDays(-7), 'Draft');
        makeTimesheet(demoEmp.Id, demoAsg.Id, null, previousWeekStart().addDays(-14), 'Submitted');
        makeTimesheet(demoEmp.Id, demoAsg.Id, null, previousWeekStart().addDays(-21), 'Approved');
        // Another employee: must be ignored in demo mode
        makeTimesheet(other.Id, otherAsg.Id, null, previousWeekStart(), 'Draft');

        WeeklyTimesheetReminderBatch demoBatch = new WeeklyTimesheetReminderBatch(demoEmp.Id);

        for (Timesheet__c ts : selected(demoBatch)) {
            System.assertEquals(demoEmp.Id, ts.Employee__c, 'Only the demo employee is processed');
            System.assertNotEquals('Approved', ts.Status__c, 'Approved timesheets are excluded');
        }

        // 2 Draft + 1 Submitted picked up; employee and approver emails go out in one send call
        assertRun(demoBatch, 3, 1);
    }

    // ============================================================
    // 6. REAL BATCH RUN + SCHEDULER
    // ============================================================
    @isTest
    static void executeBatch_completesWithoutErrors() {
        Contact manager   = makeContact('Manager', 'manager@test.com', null);
        Contact employee1 = makeContact('Employee1', 'employee1@test.com', manager.Id);
        Contact employee2 = makeContact('Employee2', 'employee2@test.com', manager.Id);
        SObject asg1 = makeAssignment(employee1.Id, manager.Id, 'Active');
        SObject asg2 = makeAssignment(employee2.Id, manager.Id, 'Active');
        makeTimesheet(employee1.Id, asg1.Id, null, previousWeekStart(), 'Draft');
        makeTimesheet(employee2.Id, asg2.Id, null, previousWeekStart(), 'Submitted');

        Test.startTest();
        Id jobId = Database.executeBatch(new WeeklyTimesheetReminderBatch(), 200);
        Test.stopTest();

        AsyncApexJob job = [
            SELECT Status, NumberOfErrors, JobItemsProcessed
            FROM AsyncApexJob WHERE Id = :jobId
        ];
        System.assertEquals('Completed', job.Status);
        System.assertEquals(0, job.NumberOfErrors, 'Batch should finish without errors');
    }

    @isTest
    static void schedulable_runsWithoutError() {
        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Draft');

        Test.startTest();
        String jobId = System.schedule(
            'mgmt_test_WeeklyTimesheetReminderBatch', '0 0 8 ? * MON', new WeeklyTimesheetReminderBatch()
        );
        Test.stopTest();

        System.assertNotEquals(null, jobId);
        System.assertEquals(1, [SELECT COUNT() FROM CronTrigger WHERE Id = :jobId]);
    }

    // ============================================================
    // 7. EMAIL TEMPLATE PATH
    // Creates the two templates (if the org does not have them yet) so the
    // setTemplateId branch of buildEmail() is covered.
    // EmailTemplate is a setup object, so it is inserted inside System.runAs
    // to avoid the MIXED_DML_OPERATION error.
    // ============================================================
    @isTest
    static void withEmailTemplates_sendsEmails() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        Id folderId = UserInfo.getUserId(); // a user Id works as the private folder

        System.runAs(me) {
            List<EmailTemplate> existing = [
                SELECT DeveloperName FROM EmailTemplate
                WHERE DeveloperName IN ('Weekly_Timesheet_Submission_Reminder',
                                        'Weekly_Timesheet_Approval_Reminder')
            ];
            Set<String> have = new Set<String>();
            for (EmailTemplate t : existing) {
                have.add(t.DeveloperName);
            }

            List<EmailTemplate> toInsert = new List<EmailTemplate>();
            if (!have.contains('Weekly_Timesheet_Submission_Reminder')) {
                toInsert.add(new EmailTemplate(
                    Name = 'Weekly Timesheet Submission Reminder',
                    DeveloperName = 'Weekly_Timesheet_Submission_Reminder',
                    TemplateType = 'text', FolderId = folderId, IsActive = true,
                    Subject = 'Submit your timesheet', Body = 'Please submit your timesheet.'
                ));
            }
            if (!have.contains('Weekly_Timesheet_Approval_Reminder')) {
                toInsert.add(new EmailTemplate(
                    Name = 'Weekly Timesheet Approval Reminder',
                    DeveloperName = 'Weekly_Timesheet_Approval_Reminder',
                    TemplateType = 'text', FolderId = folderId, IsActive = true,
                    Subject = 'Approve a timesheet', Body = 'A timesheet is waiting for approval.'
                ));
            }
            if (!toInsert.isEmpty()) {
                insert toInsert;
            }
        }

        Contact manager  = makeContact('Manager', 'manager@test.com', null);
        Contact employee = makeContact('Employee', 'employee@test.com', manager.Id);
        SObject asg = makeAssignment(employee.Id, manager.Id, 'Active');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart(), 'Draft');
        makeTimesheet(employee.Id, asg.Id, null, previousWeekStart().addDays(-7), 'Submitted');

        // Demo mode so both weeks are picked up in one run
        assertRun(new WeeklyTimesheetReminderBatch(employee.Id), 2, 1);
    }
}