/**
 * @description Test class for ProjectsTrigger and ProjectsTriggerHandler
 * @createdDate - 11/30/2026
 * @createdBy - surjeet
 */
@isTest
private class mgmt_test_ProjectsTrigger {

    @TestSetup
    static void setupTestData() {
        Project__c projectWithApproved = new Project__c(Name = 'Test Project',Active__c = true,Country__c = 'India',Status__c = 'In Progress',
                                            Start_Date__c = Date.today().addDays(-30),End_Date__c = Date.today().addDays(30),
                                            Category__c = 'Development',Payment_Term_Days__c = 3, 
                                            Taxation_Country__c = 'India', Billing_Cycle__c = 'Monthly');
        Project__c projectWithoutApproved = new Project__c(Name = 'Test Project',Active__c = true,Country__c = 'India',Status__c = 'In Progress',
                                            Start_Date__c = Date.today().addDays(-30),End_Date__c = Date.today().addDays(30),
                                            Category__c = 'Development',Payment_Term_Days__c = 3, 
                                            Taxation_Country__c = 'India', Billing_Cycle__c = 'Monthly');
        insert new List<Project__c>{ 
            projectWithApproved, 
            projectWithoutApproved
        };
         
    }

    @isTest
    static void testPreventDelete_WithApprovedTimesheets() {
        Project__c proj = [
            SELECT Id 
            FROM Project__c 
            WHERE Name = 'Test Project' 
            LIMIT 1
        ];

        Test.startTest();
        Database.DeleteResult result = Database.delete(proj, false);
        Test.stopTest();
    }

    @isTest
    static void testAllowDelete_WithoutApprovedTimesheets() {
        Project__c proj = [
            SELECT Id 
            FROM Project__c 
            WHERE Name = 'Test Project' 
            LIMIT 1
        ];

        Test.startTest();
        Database.DeleteResult result = Database.delete(proj, false);
        Test.stopTest();

        System.assert(result.isSuccess(), 'Project without approved timesheets should be deleted successfully.');
        
        List<Project__c> remaining = [SELECT Id FROM Project__c WHERE Id = :proj.Id];
        System.assertEquals(0, remaining.size(), 'Project record should no longer exist in the database.');
    }
}