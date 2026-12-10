/**
 * @description test class for ProjectAssignmentsTriggerHandler.
 * @createdDate - 16/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@IsTest
private class mgmt_test_ProjectAssignmentsTrgHandler{

    // Generate unique values for test records.
    private static Integer recordCounter = 0;

    private static String getUniqueValue() {
        recordCounter++;
        return String.valueOf(DateTime.now().getTime()) + '_' + recordCounter;
    }
    
    private static Date getMonday() {
        Date today = Date.today();
        Integer dayOfWeek = today.toStartOfWeek().daysBetween(today);
        return today.addDays(-Math.mod(dayOfWeek + 6, 7));
    }

    // Helper method to create an employee Contact.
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

    // Helper method to create a Project.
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

    // Helper method to create a Project Assignment.
    private static ProjectAssignment__c createAssignment(
        Id employeeId,
        Id projectId,
        Decimal hours,
        String status
    ) {
    
        return new ProjectAssignment__c(
            Employee__c = employeeId,
            Project__c = projectId,
            Standard_Hours_Per_Week__c = hours,
            Status__c = status,
            Rate__c = 100,
            Start_Date__c = Date.today().addDays(-30),
            End_Date__c = Date.today().addDays(30)
        );
    }

    // Test 1: Approved timesheet should prevent assignment deletion.
    //@IsTest
    /*static void testPreventDeletionWithApprovedTimesheets() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id, project.Id, 20, 'Active'
        );
        insert assignment;

        Timesheet__c sheet = new Timesheet__c(
            Assignment__c = assignment.Id,
            Employee__c = employee.Id,
            Week_Start_Date__c = getMonday(),
            Status__c = 'Draft',
            Approved_DateTime__c = System.now()
        );
        insert sheet;
        
        sheet.Status__c = 'Approved';
        sheet.Approved_DateTime__c = System.now();
        
		update sheet;

        Test.startTest();

        Database.DeleteResult result = Database.delete(
            assignment, false
        );

        Test.stopTest();

        System.assertEquals(false, result.isSuccess());

        System.assert(
            result.getErrors()[0].getMessage().contains(
                GLOBAL_CONSTANTS.projectAssignments_ERROR_HAS_APPROVED_TIMESHEETS
            )
        );
    }*/

    // Test 2: Assignment without approved timesheet can be deleted.
    @IsTest
    static void testAllowDeletionWithoutApprovedTimesheets() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id, project.Id, 20, 'Active'
        );
        insert assignment;

        Test.startTest();

        Database.DeleteResult result = Database.delete(
            assignment, false
        );

        Test.stopTest();

        System.assertEquals(true, result.isSuccess());
    }

    // Test 3: Assignment within 45 hours should be allowed.
    @IsTest
    static void testAssignmentWithinMaxHours() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id, project.Id, 40, 'Active'
        );

        Test.startTest();

        ProjectAssignmentsTriggerHandler.assignmentsValidation(
            new List<ProjectAssignment__c>{ assignment },
            null,
            false
        );

        Test.stopTest();

        System.assertEquals(0, assignment.getErrors().size());
    }

    // Test 4: Assignment exceeding 45 hours should fail.
    @IsTest
    static void testAssignmentExceedsMaxHours() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id, project.Id, 50, 'Active'
        );

        Test.startTest();

        ProjectAssignmentsTriggerHandler.assignmentsValidation(
            new List<ProjectAssignment__c>{ assignment },
            null,
            false
        );

        Test.stopTest();

        System.assertEquals(1, assignment.getErrors().size());

        System.assert(
            assignment.getErrors()[0].getMessage().contains(
                GLOBAL_CONSTANTS.projectAssignments_ERROR_EXCEEDS_MAX_WORKING_HOURS
            )
        );
    }

    // Test 5: Multiple assignments should not exceed 45 hours.
    @IsTest
    static void testMultipleAssignmentsExceedMaxHours() {

        Contact employee = createEmployee();

        Project__c firstProject = createProject();
        Project__c secondProject = createProject();

        ProjectAssignment__c firstAssignment = createAssignment(
            employee.Id, firstProject.Id, 25, 'Active'
        );
        insert firstAssignment;

        ProjectAssignment__c secondAssignment = createAssignment(
            employee.Id, secondProject.Id, 25, 'Active'
        );

        Test.startTest();

        ProjectAssignmentsTriggerHandler.assignmentsValidation(
            new List<ProjectAssignment__c>{ secondAssignment },
            null,
            false
        );

        Test.stopTest();

        System.assertEquals(1, secondAssignment.getErrors().size());
    }

    // Test 6: Updating an assignment should exclude its old hours.
    @IsTest
    static void testUpdateAssignmentWithinMaxHours() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id, project.Id, 30, 'Active'
        );
        insert assignment;

        ProjectAssignment__c oldAssignment = assignment.clone(
            true, true, false, false
        );

        assignment.Standard_Hours_Per_Week__c = 40;

        Map<Id, ProjectAssignment__c> oldMap =
            new Map<Id, ProjectAssignment__c>{
                assignment.Id => oldAssignment
            };

        Test.startTest();

        ProjectAssignmentsTriggerHandler.assignmentsValidation(
            new List<ProjectAssignment__c>{ assignment },
            oldMap,
            true
        );

        Test.stopTest();

        System.assertEquals(0, assignment.getErrors().size());
    }

    // Test 7: Updating assignment beyond 45 hours should fail.
    @IsTest
    static void testUpdateAssignmentExceedsMaxHours() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id, project.Id, 30, 'Active'
        );
        insert assignment;

        ProjectAssignment__c oldAssignment = assignment.clone(
            true, true, false, false
        );

        assignment.Standard_Hours_Per_Week__c = 50;

        Map<Id, ProjectAssignment__c> oldMap =
            new Map<Id, ProjectAssignment__c>{
                assignment.Id => oldAssignment
            };

        Test.startTest();

        ProjectAssignmentsTriggerHandler.assignmentsValidation(
            new List<ProjectAssignment__c>{ assignment },
            oldMap,
            true
        );

        Test.stopTest();

        System.assertEquals(1, assignment.getErrors().size());
    }

    // Test 8: Inactive assignment should not be counted.
    @IsTest
    static void testInactiveAssignmentHoursNotCounted() {

        Contact employee = createEmployee();
        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            employee.Id, project.Id, 50, 'Inactive'
        );

        Test.startTest();

        ProjectAssignmentsTriggerHandler.assignmentsValidation(
            new List<ProjectAssignment__c>{ assignment },
            null,
            false
        );

        Test.stopTest();

        System.assertEquals(0, assignment.getErrors().size());
    }

    // Test 9: Null employee should be skipped.
    @IsTest
    static void testAssignmentWithoutEmployee() {

        Project__c project = createProject();

        ProjectAssignment__c assignment = createAssignment(
            null, project.Id, 50, 'Active'
        );

        Test.startTest();

        ProjectAssignmentsTriggerHandler.assignmentsValidation(
            new List<ProjectAssignment__c>{ assignment },
            null,
            false
        );

        Test.stopTest();

        System.assertEquals(0, assignment.getErrors().size());
    }
}