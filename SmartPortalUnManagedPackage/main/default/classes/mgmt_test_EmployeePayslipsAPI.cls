/**
* @description Test class for EmployeePayslipsAPI
* @createdDate - 12/11/2026
* @createdBy - Abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/
@isTest
public class mgmt_test_EmployeePayslipsAPI {
    
    @TestSetup
    static void setupData() {
        Contact emp = new Contact(
            LastName = 'Test Employee',
            Status__c = 'Active'
        );
        insert emp;
    }
    
    static void setRequest(String body) {
        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/mgmt_EmployeePayslipsAPI/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();
    }
    
    @IsTest
    static void testGetPayslipsSuccess() {
        Contact emp = [SELECT Id FROM Contact LIMIT 1];
        
        Employee_Salary__c salary = new Employee_Salary__c(
            Employee__c = emp.Id,
            Salary_Month__c = 'April',
            Salary_Year__c = '2026',
            Salary_Credit_Date__c = Date.newInstance(2026, 4, 30)
        );
        insert salary;
        
        setRequest('{"employeeId":"' + emp.Id + '","year":2026}');
        
        Test.startTest();
        mgmt_EmployeePayslipsAPI.getPayslips();
        Test.stopTest();
        
        System.assertEquals(200, RestContext.response.statusCode);
        System.assert(RestContext.response.responseBody.toString().contains('Fetch successfull'));
    }
    
    @IsTest
    static void testNoPayslips() {
        Contact emp = [SELECT Id FROM Contact LIMIT 1];
        
        setRequest('{"employeeId":"' + emp.Id + '","year":2026}');
        
        Test.startTest();
        mgmt_EmployeePayslipsAPI.getPayslips();
        Test.stopTest();
        
        System.assertEquals(200, RestContext.response.statusCode);
        System.assert(RestContext.response.responseBody.toString().contains('No slips'));
    }
    
    @IsTest
    static void testEmployeeNotFound() {
        setRequest('{"employeeId":"003000000000001AAA","year":2026}');
        
        Test.startTest();
        mgmt_EmployeePayslipsAPI.getPayslips();
        Test.stopTest();
        
        System.assertEquals(404, RestContext.response.statusCode);
    }
    
    @IsTest
    static void testMissingInputs() {
        setRequest('{"employeeId":null,"year":null}');
        
        Test.startTest();
        mgmt_EmployeePayslipsAPI.getPayslips();
        Test.stopTest();
        
        System.assertEquals(400, RestContext.response.statusCode);
    }
    
    @IsTest
    static void testInvalidYear() {
        Contact emp = [SELECT Id FROM Contact LIMIT 1];
        
        setRequest('{"employeeId":"' + emp.Id + '","year":26}');
        
        Test.startTest();
        mgmt_EmployeePayslipsAPI.getPayslips();
        Test.stopTest();
        
        System.assertEquals(200, RestContext.response.statusCode);
        System.assert(RestContext.response.responseBody.toString().contains('Invalid Year Value'));
    }
}