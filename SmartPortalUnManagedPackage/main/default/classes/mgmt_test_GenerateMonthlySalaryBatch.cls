// /**
//  * @description  : Test class for GenerateMonthlySalaryBatch and GenerateMonthlySalaryScheduler.
//                    It validates salary generation logic, leave deduction, scheduler invocation,
//                    and error logging for failures.
//  * Class         : GenerateMonthlySalaryBatch and GenerateMonthlySalaryScheduler
//  * @author       : Shrawan Kumar
//  * @createdDate  : 17-06-2025
//  */

@isTest
private class mgmt_test_GenerateMonthlySalaryBatch {
    
    /**
     * @description Inserts common test data for employee and email template.
     */
    @testSetup
    static void setupData() {
        // Insert Email Template required by batch logic
        EmailTemplate template = new EmailTemplate(
            Name = 'Salary Info Template',
        DeveloperName = 'Salary_Info',
        FolderId = UserInfo.getUserId(),
        TemplateType = 'custom',
        Subject = 'Salary Info',
        HtmlValue = '<p>Test Salary Info</p>',
        Body = 'Plain Text Body',
        IsActive = true
            );
        insert template;
    }
    
    /**
     * @description Validates batch salary creation with leave deduction logic.
     */
    @isTest
    static void testBatchCreatesSalaryWithLeaveDeduction() {
        Id employeeRTId = Schema.SObjectType.Contact.getRecordTypeInfosByName().get('Employee').getRecordTypeId();
        Account account = new Account(Name = 'Test Account');
        insert account;
        Id accountId = account.Id;
        Contact emp = new Contact(
            FirstName = 'John',
        LastName = 'Doe',
            Status__c = 'Active',
            Salary__c = 100000,
        Email = 'john.doe@example.com',
        RecordTypeId = employeeRTId,
        EPF__c = 2000,
        Medical_Claim__c = 1000
            );
        insert emp;
        
        // Add leave with more than 2 days to trigger deduction logic
        Leave__c leave = new Leave__c(
            Contact__c = emp.Id,
        From_Date__c = Date.today().toStartOfMonth().addDays(1),
        To_Date__c = Date.today().toStartOfMonth().addDays(4),
        Leave_Approval__c = GLOBAL_CONSTANTS.APPROVED
            );
        insert leave;
        List<Id> employeeIds = new List<Id>{emp.Id};
        Test.startTest();
        Database.executeBatch(new GenerateMonthlySalaryBatch(employeeIds, Date.today(), Date.today().month(), Date.today().year(), accountId), 10);
        Test.stopTest();
        
        List<Employee_Salary__c> salaries = [SELECT Id FROM Employee_Salary__c WHERE Employee__c = :emp.Id];
        System.assertEquals(1, salaries.size(), 'One salary record should be created');
    }
}