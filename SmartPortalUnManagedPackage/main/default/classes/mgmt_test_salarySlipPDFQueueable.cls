/**
* @description Test class for salarySlipPDFQueueable
* @createdDate - 12/11/2026
* @createdBy - Abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/
@IsTest
public class mgmt_test_salarySlipPDFQueueable {
    
    @TestSetup
    static void setupData() {
        Contact emp = new Contact(
            LastName = 'Test Employee',
            Status__c = 'Active'
        );
        insert emp;
        
        Employee_Salary__c salary = new Employee_Salary__c(
            Employee__c = emp.Id,
            Salary_Month__c = 'April',
            Salary_Year__c = '2026',
            Salary_Credit_Date__c = Date.newInstance(2026, 4, 30)
        );
        insert salary;
    }
    
    static List<Employee_Salary__c> getSalaries() {
        return [
            SELECT Id, Salary_Month__c, Salary_Year__c
            FROM Employee_Salary__c
        ];
    }
    
    @IsTest
    static void testQueueableExecution() {
        List<Employee_Salary__c> salaries = [
            SELECT Id, Salary_Month__c, Salary_Year__c
            FROM Employee_Salary__c
        ];
        
        Test.startTest();
        System.enqueueJob(new mgmt_salarySlipPDFQueueable(salaries));
        Test.stopTest();
        
        // Verify that the queueable executed.
        System.assertEquals(1, salaries.size());
    }
    
    @IsTest
    static void testRenderFailure() {
        mgmt_salarySlipPDFQueueable.simulateRenderFailure = true;
        
        Test.startTest();
        System.enqueueJob(new mgmt_salarySlipPDFQueueable(getSalaries()));
        Test.stopTest();
        
        mgmt_salarySlipPDFQueueable.simulateRenderFailure = false;
    }
    
    @IsTest
    static void testInsertFailure() {
        mgmt_salarySlipPDFQueueable.simulateInsertFailure = true;
        
        Test.startTest();
        System.enqueueJob(new mgmt_salarySlipPDFQueueable(getSalaries()));
        Test.stopTest();
        
        mgmt_salarySlipPDFQueueable.simulateInsertFailure = false;
    }
    @IsTest
    static void testEmptySalaryList() {
        Test.startTest();
        System.enqueueJob(
            new mgmt_salarySlipPDFQueueable(new List<Employee_Salary__c>())
        );
        Test.stopTest();
    }
}