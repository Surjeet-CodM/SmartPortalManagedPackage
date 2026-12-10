/**
 * @description Test class for ProjectsTriggerHandler.
 * @createdDate - 13/11/2026
 * @createdBy - Surjeet
 */
@IsTest
private class mgmt_test_ProjectsTriggerHandler {

    private static Integer recordCounter = 0;

    // Generate unique values.
    private static String getUniqueValue() {
        recordCounter++;
        return String.valueOf(DateTime.now().getTime()) + '_' + recordCounter;
    }

    // Get Monday of the current week.
    private static Date getMonday() {
        Date today = Date.today();
        Date knownMonday = Date.newInstance(1900, 1, 1);

        Integer daysSinceMonday = Math.mod(
            knownMonday.daysBetween(today), 7
        );

        return today.addDays(-daysSinceMonday);
    }

    // Create Employee.
    private static Contact createEmployee() {
        Contact con = new Contact(
            FirstName = 'Test',
            LastName = 'Employee',
            Email = 'testemployee' + getUniqueValue() + '@example.com',
            Status__c = 'Active'
        );

        insert con;
        return con;
    }

    // Create Project.
    private static Project__c createProject() {
        Project__c project = new Project__c(
            Name = 'Test Project ' + getUniqueValue(),
            Category__c = 'Development',
            Payment_Term_Days__c = 30,
            Taxation_Country__c = 'India',
            Billing_Cycle__c = 'Monthly'
        );

        insert project;
        return project;
    }

    // Create Project Assignment.
    private static ProjectAssignment__c createAssignment(
        Id employeeId,
        Id projectId
    ) {
        ProjectAssignment__c assignment = new ProjectAssignment__c(
            Employee__c = employeeId,
            Project__c = projectId,
            Standard_Hours_Per_Week__c = 20,
            Status__c = 'Active',
            Rate__c = 100,
            Start_Date__c = Date.today().addDays(-30),
            End_Date__c = Date.today().addDays(30)
        );

        insert assignment;
        return assignment;
    }

    // Create an Approved Timesheet.
    private static Timesheet__c createApprovedTimesheet(
        Id employeeId,
        Id assignmentId
	) {
    Timesheet__c sheet = new Timesheet__c(
        Assignment__c = assignmentId,
        Employee__c = employeeId,
        Week_Start_Date__c = getMonday(),
        Status__c = 'Draft'
    );
    insert sheet;

    // Update ONLY the fields that change (no Assignment__c here).
    Timesheet__c approval = new Timesheet__c(
        Id = sheet.Id,
        Status__c = 'Approved',
        Approved_DateTime__c = System.now()
    );

    Database.SaveResult result = Database.update(approval, false);

    if (!result.isSuccess()) {
        String errorDetails = '';
        for (Database.Error err : result.getErrors()) {
            errorDetails +=
                '\nStatus: ' + String.valueOf(err.getStatusCode()) +
                '\nMessage: ' + err.getMessage() +
                '\nFields: ' + String.valueOf(err.getFields());
        }
        System.assert(result.isSuccess(), 'TIMESHEET APPROVAL FAILED:' + errorDetails);
    }

    // Keep the in-memory record in sync
    sheet.Status__c = 'Approved';
    sheet.Approved_DateTime__c = approval.Approved_DateTime__c;
    return sheet;
}

    // Test 1: Project with Approved Timesheet should not be deleted.
    @IsTest
    static void testPreventProjectDeletionWithApprovedTimesheets() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id,
            project.Id
        );

        createApprovedTimesheet(employee.Id, assignment.Id);

        Test.startTest();

        ProjectsTriggerHandler.preventDeleteWithApprovedTimesheets(
            new List<Project__c>{ project }
        );

        Test.stopTest();

        System.assertEquals(
            1,
            project.getErrors().size(),
            'Project deletion should be prevented when an Approved Timesheet exists.'
        );

        System.assert(
            project.getErrors()[0].getMessage().contains(
                GLOBAL_CONSTANTS.projects_ERROR_HAS_APPROVED_TIMESHEETS
            )
        );
    }

    // Test 2: Project without Approved Timesheets should be allowed.
    @IsTest
    static void testAllowProjectDeletionWithoutApprovedTimesheets() {

        Project__c project = createProject();

        Test.startTest();

        ProjectsTriggerHandler.preventDeleteWithApprovedTimesheets(
            new List<Project__c>{ project }
        );

        Test.stopTest();

        System.assertEquals(
            0,
            project.getErrors().size(),
            'Project deletion should be allowed when no Approved Timesheet exists.'
        );
    }

    // Test 3: Draft Timesheet should not prevent project deletion.
    @IsTest
    static void testAllowProjectDeletionWithDraftTimesheet() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id,
            project.Id
        );

        Timesheet__c sheet = new Timesheet__c(
            Assignment__c = assignment.Id,
            Employee__c = employee.Id,
            Week_Start_Date__c = getMonday(),
            Status__c = 'Draft'
        );

        insert sheet;

        Test.startTest();

        ProjectsTriggerHandler.preventDeleteWithApprovedTimesheets(
            new List<Project__c>{ project }
        );

        Test.stopTest();

        System.assertEquals(
            0,
            project.getErrors().size(),
            'Draft Timesheet should not prevent project deletion.'
        );
    }
}