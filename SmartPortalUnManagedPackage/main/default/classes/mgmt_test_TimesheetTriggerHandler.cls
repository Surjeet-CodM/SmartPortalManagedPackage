/**
 * @description - Test class for TimesheetsTriggerHandler.
 * @createdDate - 12/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@isTest
private class mgmt_test_TimesheetTriggerHandler {

    // Status__c picklist value that is NOT 'Approved' (confirm in Object Manager)
    private static final String OPEN_STATUS = 'Draft';

    // Assignment runs 2026-07-01 -> 2026-12-31
    // Mondays are required by the org's validation rule on Week_Start_Date__c
    private static final Date ASSIGNMENT_START = Date.newInstance(2026, 7, 1);
    private static final Date ASSIGNMENT_END   = Date.newInstance(2026, 12, 31);
    private static final Date VALID_MONDAY     = Date.newInstance(2026, 7, 13);  // inside the assignment
    private static final Date VALID_MONDAY_2   = Date.newInstance(2026, 7, 20);  // inside the assignment
    private static final Date MONDAY_BEFORE    = Date.newInstance(2026, 6, 15);  // week ends 06-21, before start
    private static final Date MONDAY_AFTER     = Date.newInstance(2027, 1, 4);   // after the end date

    // ------------------------------------------------------------------
    // Test data
    // ------------------------------------------------------------------
    @testSetup
    static void setup() {
        List<Contact> contacts = new List<Contact>();
        for (Integer i = 0; i < 50; i++) {
            contacts.add(new Contact(LastName = 'TestEmployee' + i, Status__c = 'Active'));
        }
        insert contacts;

        // Parent Project record that Project__c points to
        Project__c project = new Project__c(
            Name                 = 'EMP_Portal',
            Category__c          = 'Development',
            Taxation_Country__c  = 'India',
            Billing_Cycle__c     = 'Monthly',
            Payment_Term_Days__c = 30
        );
        insert project;

        // One assignment per employee (Assignment__c lookup filter needs a matching employee)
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

    private static Contact getEmployee() {
        return [SELECT Id FROM Contact WHERE LastName = 'TestEmployee0' LIMIT 1];
    }

    private static Id getAssignmentId(Id employeeId) {
        return [SELECT Id FROM ProjectAssignment__c WHERE Employee__c = :employeeId LIMIT 1].Id;
    }

    private static Timesheet__c buildSheet(Id employeeId, Id assignmentId, Date weekStart) {
        // TODO: add any other required fields on Timesheet__c
        return new Timesheet__c(
            Employee__c        = employeeId,
            Assignment__c      = assignmentId,
            Week_Start_Date__c = weekStart,
            Status__c          = OPEN_STATUS
        );
    }

    private static Boolean hasError(Database.SaveResult result, String expectedMessage) {
        if (result.isSuccess()) {
            return false;
        }
        for (Database.Error err : result.getErrors()) {
            if (err.getMessage().contains(expectedMessage)) {
                return true;
            }
        }
        return false;
    }

    // ------------------------------------------------------------------
    // timesheetValidations - insert
    // ------------------------------------------------------------------
    @isTest
    static void insertValidTimesheet_succeeds() {
        Contact emp = getEmployee();
        Timesheet__c sheet = buildSheet(emp.Id, getAssignmentId(emp.Id), VALID_MONDAY);

        Test.startTest();
        Database.SaveResult result = Database.insert(sheet, false);
        Test.stopTest();

        System.assert(result.isSuccess(), 'A valid timesheet should insert. Errors: ' + result.getErrors());
    }

    @isTest
    static void insertWeekBeforeAssignment_fails() {
        Contact emp = getEmployee();
        Timesheet__c sheet = buildSheet(emp.Id, getAssignmentId(emp.Id), MONDAY_BEFORE);

        Test.startTest();
        Database.SaveResult result = Database.insert(sheet, false);
        Test.stopTest();

        System.assert(hasError(result, GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_UNASSIGNED_WEEK),
            'Week before the assignment start should be rejected');
    }

    @isTest
    static void insertWeekAfterAssignment_fails() {
        Contact emp = getEmployee();
        Timesheet__c sheet = buildSheet(emp.Id, getAssignmentId(emp.Id), MONDAY_AFTER);

        Test.startTest();
        Database.SaveResult result = Database.insert(sheet, false);
        Test.stopTest();

        System.assert(hasError(result, GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_UNASSIGNED_WEEK),
            'Week after the assignment end should be rejected');
    }

    @isTest
    static void insertDuplicateInSameBatch_secondFails() {
        Contact emp = getEmployee();
        Id assignmentId = getAssignmentId(emp.Id);
        List<Timesheet__c> sheets = new List<Timesheet__c>{
            buildSheet(emp.Id, assignmentId, VALID_MONDAY),
            buildSheet(emp.Id, assignmentId, VALID_MONDAY)
        };

        Test.startTest();
        List<Database.SaveResult> results = Database.insert(sheets, false);
        Test.stopTest();

        System.assert(results[0].isSuccess(), 'First record in the batch should succeed. Errors: ' + results[0].getErrors());
        System.assert(hasError(results[1], GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_DUPLICATE),
            'Second record with the same key in the batch should be flagged as a duplicate');
    }

    @isTest
    static void insertDuplicateOfExistingRecord_fails() {
        Contact emp = getEmployee();
        Id assignmentId = getAssignmentId(emp.Id);
        insert buildSheet(emp.Id, assignmentId, VALID_MONDAY);

        Test.startTest();
        Database.SaveResult result = Database.insert(buildSheet(emp.Id, assignmentId, VALID_MONDAY), false);
        Test.stopTest();

        System.assert(hasError(result, GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_DUPLICATE),
            'Inserting the same employee/assignment/week again should fail');
    }

    @isTest
    static void insertSameWeekDifferentEmployee_succeeds() {
        List<Contact> emps = [SELECT Id FROM Contact WHERE LastName LIKE 'TestEmployee%' LIMIT 2];
        insert buildSheet(emps[0].Id, getAssignmentId(emps[0].Id), VALID_MONDAY);

        Test.startTest();
        Database.SaveResult result = Database.insert(
            buildSheet(emps[1].Id, getAssignmentId(emps[1].Id), VALID_MONDAY), false);
        Test.stopTest();

        System.assert(result.isSuccess(), 'A different employee can have a timesheet for the same week. Errors: ' + result.getErrors());
    }

    // ------------------------------------------------------------------
    // timesheetValidations - update
    // ------------------------------------------------------------------
    @isTest
    static void updateWeekToDuplicate_fails() {
        Contact emp = getEmployee();
        Id assignmentId = getAssignmentId(emp.Id);
        Timesheet__c first  = buildSheet(emp.Id, assignmentId, VALID_MONDAY);
        Timesheet__c second = buildSheet(emp.Id, assignmentId, VALID_MONDAY_2);
        insert new List<Timesheet__c>{ first, second };

        Timesheet__c change = new Timesheet__c(Id = second.Id, Week_Start_Date__c = VALID_MONDAY);

        Test.startTest();
        Database.SaveResult result = Database.update(change, false);
        Test.stopTest();

        System.assert(hasError(result, GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_DUPLICATE),
            'Moving a timesheet onto an already-used week should fail');
    }

    @isTest
    static void updateWeekToOutsideAssignment_fails() {
        Contact emp = getEmployee();
        Timesheet__c sheet = buildSheet(emp.Id, getAssignmentId(emp.Id), VALID_MONDAY);
        insert sheet;

        Timesheet__c change = new Timesheet__c(Id = sheet.Id, Week_Start_Date__c = MONDAY_AFTER);

        Test.startTest();
        Database.SaveResult result = Database.update(change, false);
        Test.stopTest();

        System.assert(hasError(result, GLOBAL_CONSTANTS.timesheets_ERROR_TIMESHEET_UNASSIGNED_WEEK),
            'Moving a timesheet outside the assignment dates should fail');
    }

    @isTest
    static void updateWeekToFreeWeek_succeeds() {
        Contact emp = getEmployee();
        Timesheet__c sheet = buildSheet(emp.Id, getAssignmentId(emp.Id), VALID_MONDAY);
        insert sheet;

        Timesheet__c change = new Timesheet__c(Id = sheet.Id, Week_Start_Date__c = VALID_MONDAY_2);

        Test.startTest();
        Database.SaveResult result = Database.update(change, false);
        Test.stopTest();

        System.assert(result.isSuccess(), 'Moving to a free week inside the assignment should work. Errors: ' + result.getErrors());
    }

    // ------------------------------------------------------------------
    // preventApprovedUpdate / preventApprovedDelete
    // ------------------------------------------------------------------
    @isTest
    static void updateApprovedTimesheet_fails() {
        Contact emp = getEmployee();
        Timesheet__c sheet = buildSheet(emp.Id, getAssignmentId(emp.Id), VALID_MONDAY);
        insert sheet;

       	update new Timesheet__c(Id = sheet.Id, Status__c = 'Approved', Approved_DateTime__c = System.now());

        Timesheet__c change = new Timesheet__c(
            Id = sheet.Id,
            Status__c = 'Approved',
            Approved_DateTime__c = System.now().addDays(1)
        );
        
        Test.startTest();
        Database.SaveResult result = Database.update(change, false);
        Test.stopTest();

        System.assert(hasError(result, GLOBAL_CONSTANTS.timesheets_ERROR_APPROVED_TIMESHEET_UPDATE),
    		'Not editable check. Success: ' + result.isSuccess() + ' Errors: ' + result.getErrors());
    }

    @isTest
    static void deleteApprovedTimesheet_fails() {
        Contact emp = getEmployee();
        Timesheet__c sheet = buildSheet(emp.Id, getAssignmentId(emp.Id), VALID_MONDAY);
        insert sheet;
        update new Timesheet__c(Id = sheet.Id, Status__c = 'Approved', Approved_DateTime__c = System.now());

        Test.startTest();
        Database.DeleteResult result = Database.delete(sheet, false);
        Test.stopTest();

        System.assert(!result.isSuccess(), 'Approved timesheet delete should be blocked');
        System.assert(result.getErrors()[0].getMessage().contains(GLOBAL_CONSTANTS.timesheets_ERROR_APPROVED_TIMESHEET_DELETE),
            'Expected the approved-delete error message');
    }

    @isTest
    static void deleteNonApprovedTimesheet_succeeds() {
        Contact emp = getEmployee();
        Timesheet__c sheet = buildSheet(emp.Id, getAssignmentId(emp.Id), VALID_MONDAY);
        insert sheet;

        Test.startTest();
        Database.DeleteResult result = Database.delete(sheet, false);
        Test.stopTest();

        System.assert(result.isSuccess(), 'A non-approved timesheet should be deletable');
        System.assertEquals(0, [SELECT COUNT() FROM Timesheet__c WHERE Id = :sheet.Id]);
    }

    // ------------------------------------------------------------------
    // Bulk
    // ------------------------------------------------------------------
    @isTest
    static void bulkInsert_50Timesheets_succeeds() {
        Map<Id, Id> assignmentByEmployee = new Map<Id, Id>();
        for (ProjectAssignment__c a : [SELECT Id, Employee__c FROM ProjectAssignment__c]) {
            assignmentByEmployee.put(a.Employee__c, a.Id);
        }

        List<Timesheet__c> sheets = new List<Timesheet__c>();
        for (Contact emp : [SELECT Id FROM Contact WHERE LastName LIKE 'TestEmployee%']) {
            sheets.add(buildSheet(emp.Id, assignmentByEmployee.get(emp.Id), VALID_MONDAY));
        }

        Test.startTest();
        List<Database.SaveResult> results = Database.insert(sheets, false);
        Test.stopTest();

        for (Database.SaveResult r : results) {
            System.assert(r.isSuccess(), 'Bulk insert should succeed for every record. Errors: ' + r.getErrors());
        }
        System.assertEquals(50, [SELECT COUNT() FROM Timesheet__c]);
    }
}