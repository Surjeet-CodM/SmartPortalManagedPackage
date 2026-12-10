/**
* @description       : Test class for LeaveRequestAPI REST endpoint.
* @createdDate       : 28/05/2026
* @createdBy         : Avantika Dataulia
* @LastModifiedDate  : 
* @LastModifiedBy    : 
*/
@isTest
private class mgmt_test_LeaveRequestAPI {
    
    @TestSetup
    static void createTestData(){
        
        Contact empManager = new Contact();
        empManager.FirstName = 'Priya';
        empManager.LastName = 'manager';
        empManager.Email = 'abhaysharmak91+testclassmanager@gmail.com';
        empManager.Work_Location__c = 'Noida, IND';
        empManager.Status__c = 'Active';
        empManager.Employee_Code__c = 'EMPT0334';
        empManager.Join_Date__c = system.today();
        empManager.Bank_Account_Number__c = '12345677987';
        empManager.Aadhar_Number__c = '123412341234';
        empManager.PAN__c = '1234567890';
        empManager.UAN_Universal_Account_Number__c = '123456789098' ;
        empManager.Work_Department__c = 'Product Development';
        
        insert empManager;
        
        Contact objContact = new Contact();
        objContact.FirstName = 'Priya';
        objContact.LastName = 'Sharma';
        objContact.Email = 'abhaysharmak91+testclass@gmail.com';
        objContact.Work_Location__c = 'Noida, IND';
        objContact.Status__c = 'Active';
        objContact.Employee_Code__c = 'EMPT0333';
        objContact.Join_Date__c = system.today();
        objContact.Bank_Account_Number__c = '12345677987';
        objContact.Aadhar_Number__c = '123412341234';
        objContact.PAN__c = '1234567890';
        objContact.UAN_Universal_Account_Number__c = '123456789098' ;
        objContact.Work_Department__c = 'Product Development';
        objContact.Manager__c = empManager.Id;
        
        insert objContact;
    }
    
    
    private static String getEmployeeId(String empCode){
        
        Contact Emp = [SELECT Id,Name,Employee_Code__c FROM Contact WHERE Employee_Code__c = :empCode LIMIT 1];
        return  Emp.Id.toString();
        
    }
    
    
    @isTest
    static void TestingLeaveRequestApi() {
        
        String JsonReq ='{"startDate": "'+String.valueOf(Date.Today())+'", "endDate": "'+String.valueOf(Date.Today())+'", "leaveType": "Personal",  "reason": "vacation", "employeeCode":"'+getEmployeeId('EMPT0333')+'", "startDuration":"Full Day", "endDuration": null }';
        
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/LeaveRequestAPI';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(JsonReq);
        RestContext.request = req;
        RestContext.Response = res;
        
        //Act
        Test.startTest();
        LeaveRequestWrapper.LeaveResponse result =  LeaveRequestAPI.LeaveRequest();
        Test.stopTest();
        
        //Assert
        System.assertEquals('The Leave Request has been created.', result.message, 'Not the expected output');
    }
}