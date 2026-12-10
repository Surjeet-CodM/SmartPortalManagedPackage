/**
 * @description - Test class for TimesheetSubmissionReminderBatch.
 * @createdDate - 12/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@isTest
private class mgmt_test_TimesheetSubmissionRmndrBatch{

    // ------------------------------------------------------------------
    // Test data
    //   EmpNotStarted : Active assignment, NO timesheet for the previous week
    //   EmpDraft      : Draft timesheet for the previous week
    //   EmpSubmitted  : Submitted timesheet, has a Manager
    //   EmpApproved   : Approved timesheet
    //   EmpNoManager  : Submitted timesheet, NO Manager
    // ------------------------------------------------------------------
    @testSetup
    static void setup() {
        Date prevWeek = previousWeekStart();

        // Manager (approver of everybody except EmpNoManager)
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

        List<Contact> employees = new List<Contact>{
            new Contact(LastName = 'EmpNotStarted', Status__c = 'Active', Email = 'notstarted@example.com', Manager__c = manager.Id),
            new Contact(LastName = 'EmpDraft',      Status__c = 'Active', Email = 'draft@example.com',      Manager__c = manager.Id),
            new Contact(LastName = 'EmpSubmitted',  Status__c = 'Active', Email = 'submitted@example.com',  Manager__c = manager.Id),
            new Contact(LastName = 'EmpApproved',   Status__c = 'Active', Email = 'approved@example.com',   Manager__c = manager.Id),
            new Contact(LastName = 'EmpNoManager',  Status__c = 'Active', Email = 'nomanager@example.com')
        };
        insert employees;

        // One Active assignment per employee, covering the previous week
        List<ProjectAssignment__c> assignments = new List<ProjectAssignment__c>();
        for (Contact c : employees) {
            assignments.add(new ProjectAssignment__c(
                Employee__c   = c.Id,
                Start_Date__c = prevWeek.addDays(-30),
                End_Date__c   = prevWeek.addDays(90),
                Project__c    = project.Id,
                Status__c     = 'Active',
                Rate__c       = 500
            ));
        }
        insert assignments;

        Map<Id, Id> assignmentByEmployee = new Map<Id, Id>();
        for (ProjectAssignment__c a : assignments) {
            assignmentByEmployee.put(a.Employee__c, a.Id);
        }

        // Timesheets (EmpNotStarted deliberately gets none)
        Map<String, Contact> byName = new Map<String, Contact>();
        for (Contact c : employees) {
            byName.put(c.LastName, c);
        }

        List<Timesheet__c> sheets = new List<Timesheet__c>();
        for (String name : new List<String>{ 'EmpDraft', 'EmpSubmitted', 'EmpApproved', 'EmpNoManager' }) {
            Contact c = byName.get(name);
            sheets.add(new Timesheet__c(
                Employee__c          = c.Id,
                Assignment__c        = assignmentByEmployee.get(c.Id),
                Week_Start_Date__c   = prevWeek,
                Status__c            = 'Draft',
                Timesheet_Approver__c = manager.Id
            ));
        }
        insert sheets;

        // Move timesheets to their target status with minimal updates
        // (updating only the changed fields avoids the "fields inaccessible" error)
        List<Timesheet__c> statusUpdates = new List<Timesheet__c>();
        for (Timesheet__c ts : sheets) {
            if (ts.Employee__c == byName.get('EmpSubmitted').Id || ts.Employee__c == byName.get('EmpNoManager').Id) {
                statusUpdates.add(new Timesheet__c(
                    Id = ts.Id,
                    Status__c = 'Submitted',
                    Submitted_DateTime__c = System.now()
                ));
            } else if (ts.Employee__c == byName.get('EmpApproved').Id) {
                statusUpdates.add(new Timesheet__c(
                    Id = ts.Id,
                    Status__c = 'Approved',
                    Approved_DateTime__c = System.now()
                ));
            }
        }
        update statusUpdates;
    }

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------

    // Same calculation the batch uses (Monday of the previous week)
    private static Date previousWeekStart() {
        Date today = Date.today();
        Integer dayOfWeek = Integer.valueOf(
            DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0)).format('u')
        );
        return today.addDays(-(dayOfWeek - 1)).addDays(-7);
    }

    private static Id contactId(String lastName) {
        return [SELECT Id FROM Contact WHERE LastName = :lastName LIMIT 1].Id;
    }

    private static Integer notificationCount(Id recipientId) {
        return [SELECT COUNT() FROM Notification__c WHERE Recipient__c = :recipientId];
    }

    private static void runBatch() {
        Test.startTest();
        Database.executeBatch(new TimesheetSubmissionReminderBatch(), 200);
        Test.stopTest();
    }

    // ------------------------------------------------------------------
    // Case 1: NOT STARTED -> Draft created + employee reminded
    // ------------------------------------------------------------------
    //@isTest
    /*static void notStarted_createsDraftAndNotifiesEmployee() {
        Id empId = contactId('EmpNotStarted');
        System.assertEquals(0, [SELECT COUNT() FROM Timesheet__c WHERE Employee__c = :empId],
            'Precondition: employee has no timesheet');

        runBatch();

        List<Timesheet__c> created = [
            SELECT Id, Status__c, Week_Start_Date__c FROM Timesheet__c WHERE Employee__c = :empId
        ];
        System.assertEquals(1, created.size(), 'A Draft timesheet should be created for the previous week');
        System.assertEquals('Draft', created[0].Status__c);
        System.assertEquals(previousWeekStart(), created[0].Week_Start_Date__c);
        System.assertEquals(1, notificationCount(empId), 'Employee should get one reminder notification');
    }*/

    // ------------------------------------------------------------------
    // Case 2: NOT SUBMITTED (Draft) -> employee reminded, no new timesheet
    // ------------------------------------------------------------------
    //@isTest
    /*static void draftTimesheet_notifiesEmployee() {
        Id empId = contactId('EmpDraft');

        runBatch();

        System.assertEquals(1, notificationCount(empId), 'Employee with a Draft timesheet should be reminded');
        System.assertEquals(1, [SELECT COUNT() FROM Timesheet__c WHERE Employee__c = :empId],
            'No extra timesheet should be created');

        Notification__c n = [SELECT Type__c, Message__c FROM Notification__c WHERE Recipient__c = :empId LIMIT 1];
        System.assertEquals('Timesheet Reminder', n.Type__c);
        System.assert(n.Message__c.contains('has not been submitted'), 'Unexpected message: ' + n.Message__c);
    }*/

    // ------------------------------------------------------------------
    // Case 3: WAITING FOR APPROVAL -> manager reminded, employee not
    // ------------------------------------------------------------------
    @isTest
    static void submittedTimesheet_notifiesManagerNotEmployee() {
        Id empId = contactId('EmpSubmitted');
        Id managerId = contactId('TestManager');

        runBatch();

        System.assertEquals(0, notificationCount(empId), 'Employee already submitted, so no employee reminder');

        List<Notification__c> managerNotes = [
            SELECT Type__c, Message__c FROM Notification__c WHERE Recipient__c = :managerId
        ];
        // Manager is the approver of EmpSubmitted only (EmpNoManager has no Manager)
        System.assertEquals(1, managerNotes.size(), 'Manager should get one approval reminder');
        System.assertEquals('Approval', managerNotes[0].Type__c);
        System.assert(managerNotes[0].Message__c.contains('waiting for your approval'),
            'Unexpected message: ' + managerNotes[0].Message__c);
    }

    // ------------------------------------------------------------------
    // Case 4: APPROVED -> nothing
    // ------------------------------------------------------------------
    @isTest
    static void approvedTimesheet_noReminders() {
        Id empId = contactId('EmpApproved');

        runBatch();

        System.assertEquals(0, notificationCount(empId), 'Approved timesheets need no reminder');
    }

    // ------------------------------------------------------------------
    // Submitted but employee has no Manager -> skipped
    // ------------------------------------------------------------------
    @isTest
    static void submittedWithoutManager_noNotification() {
        Id empId = contactId('EmpNoManager');

        runBatch();

        System.assertEquals(0, notificationCount(empId), 'Employee already submitted');
        Id sheetId = [SELECT Id FROM Timesheet__c WHERE Employee__c = :empId LIMIT 1].Id;
        String sheetName = [SELECT Name FROM Timesheet__c WHERE Id = :sheetId].Name;
        
        for (Notification__c n : [SELECT Message__c FROM Notification__c]) {
            System.assert(!n.Message__c.contains(sheetName),
                'No approver exists, so nobody should be notified about this timesheet: ' + n.Message__c);
        }
    }

    // ------------------------------------------------------------------
    // Demo mode: only the given employee is processed
    // ------------------------------------------------------------------
    //@isTest
    /*static void demoMode_onlyProcessesGivenEmployee() {
        Id draftEmpId = contactId('EmpDraft');
        Id notStartedId = contactId('EmpNotStarted');

        Test.startTest();
        Database.executeBatch(new TimesheetSubmissionReminderBatch(draftEmpId), 200);
        Test.stopTest();

        System.assertEquals(1, notificationCount(draftEmpId), 'Demo employee should be reminded');
        System.assertEquals(0, notificationCount(notStartedId), 'Other employees must be left alone in demo mode');
        System.assertEquals(0, [SELECT COUNT() FROM Timesheet__c WHERE Employee__c = :notStartedId],
            'No Draft should be created for other employees in demo mode');
    }*/

    // ------------------------------------------------------------------
    // finish(): log file is saved
    // ------------------------------------------------------------------
    @isTest
    static void finish_savesLogFile() {
        runBatch();

        System.assertEquals(1, [SELECT COUNT() FROM ContentVersion WHERE Title LIKE 'TimesheetReminderLog-%'],
            'The batch should save its log as a file');
    }

    // ------------------------------------------------------------------
    // Schedulable
    // ------------------------------------------------------------------
    @isTest
    static void schedule_registersJob() {
        String cron = '0 0 8 ? * MON';

        Test.startTest();
        String jobId = System.schedule('Test Timesheet Reminder', cron, new TimesheetSubmissionReminderBatch());
        Test.stopTest();

        CronTrigger ct = [SELECT CronExpression, State FROM CronTrigger WHERE Id = :jobId];
        System.assertEquals(cron, ct.CronExpression);
    }
}