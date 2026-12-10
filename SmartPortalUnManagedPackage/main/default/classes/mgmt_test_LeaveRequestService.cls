/**
* @description       : Test class for LeaveRequestService class.
* @createdDate       : 28/05/2026
* @createdBy         : Avantika Dataulia
* @LastModifiedDate  : 1/06/2026
* @LastModifiedBy    : Avantika Dataulia
*/
@isTest
private class mgmt_test_LeaveRequestService {
    /*
* @description - this method checks the test scenaiors when start date != end Date
*/
    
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
    static void testcase1CreateLeaveRequest() {
        //Arrange
        
        String employeeId = getEmployeeId('EMPT0333');
        Contact emp = [Select Id, Name From Contact WHERE Id =: employeeId   LIMIT 1 ];
        
        LeaveRequestWrapper.LeaveRequest requestData = new LeaveRequestWrapper.LeaveRequest();
        requestData.startDate = Date.today();
        requestData.endDate = Date.today().addDays(3);
        requestData.leaveType = 'Sick';
        requestData.reason = 'not well';
        requestData.employeeCode = emp.Id;
        requestData.startDuration = 'Full Day';
        requestData.endDuration = 'Full Day';
        
        //Act
        Test.startTest();
        LeaveRequestService.createLeaveRequest(requestData);
        Test.stopTest();
        
        //Assert
        Leave_Request__c result = [Select Start_Date__c, End_Date__c, Type__c, Reason__c, Employee__c, Duration_Type_Start_Date__c, Duration_Type_End_Date__c From Leave_Request__c LIMIT 1 ];
        
        System.assertEquals(requestData.employeeCode, result.Employee__c, 'field not matched');
        System.assertEquals(requestData.startDate, result.Start_Date__c, 'field not matched');
        System.assertEquals(requestData.endDate, result.End_Date__c, 'field not matched');
        System.assertEquals(requestData.reason, result.Reason__c, 'field not matched');
        System.assertEquals(requestData.leaveType, result.Type__c, 'field not matched');
        System.assertEquals(requestData.startDuration, result.Duration_Type_Start_Date__c, 'field not matched');
        System.assertEquals(requestData.endDuration, result.Duration_Type_End_Date__c, 'field not matched');
        
    }
    
    /**
* @description - this method checks the test scenaiors when start date = end Date
* @param
*/
    @isTest
    static void testcase2CreateLeaveRequest() {
        //Arrange
        
        String employeeId = getEmployeeId('EMPT0333');
        Contact emp = [Select Id, Name From Contact WHERE Id =: employeeId   LIMIT 1 ];
        
        LeaveRequestWrapper.LeaveRequest requestData = new LeaveRequestWrapper.LeaveRequest();
        requestData.startDate = Date.today();
        requestData.endDate = Date.today();
        requestData.leaveType = 'Sick';
        requestData.reason = 'not well';
        requestData.employeeCode = emp.Id;
        requestData.startDuration = 'Full Day';
        //requestData.endDuration = 'Full Day';
        
        //Act
        Test.startTest();
        LeaveRequestService.createLeaveRequest(requestData);
        Test.stopTest();
        
        //Assert
        Leave_Request__c result = [Select Start_Date__c, End_Date__c, Type__c, Reason__c, Employee__c, Duration_Type_Start_Date__c, Duration_Type_End_Date__c From Leave_Request__c LIMIT 1 ];
        //System.debug('debugging :: line 64' + requestData.endDuration );
        System.assertEquals(requestData.employeeCode, result.Employee__c, 'field not matched');
        System.assertEquals(requestData.startDate, result.Start_Date__c, 'field not matched');
        System.assertEquals(requestData.endDate, result.End_Date__c, 'field not matched');
        System.assertEquals(requestData.reason, result.Reason__c, 'field not matched');
        System.assertEquals(requestData.leaveType, result.Type__c, 'field not matched');
        System.assertEquals(requestData.startDuration, result.Duration_Type_Start_Date__c, 'field not matched');
        System.assertEquals(requestData.endDuration, result.Duration_Type_End_Date__c, 'field not matched');
        
    }
    /**
* @description - this method checks the test scenaiors when employeeCode = null
* @param
*/
    @isTest
    static void testcase3CreateLeaveRequest() {
        
        //Arrange
        LeaveRequestWrapper.LeaveRequest requestData = new LeaveRequestWrapper.LeaveRequest();
        requestData.employeeCode = null;
        
        //Act
        Test.startTest();
        LeaveRequestWrapper.LeaveResponse resMessage = LeaveRequestService.createLeaveRequest(requestData);
        Test.stopTest();
        
        //Assert
        System.assertEquals('EmployeeId is missing!',resMessage.message ,'Output mismatch');
        
    }
    
    /**
* @description - this method checks the test scenaiors when employeeCode = null
* @param
*/
    @isTest
    static void exceptionCaseTest() {
        
        //Arrange
        String managerId = getEmployeeId('EMPT0334');
        String employeeId = getEmployeeId('EMPT0333');
        Contact empManager = [Select Id, Name From Contact WHERE Id =: managerId LIMIT 1 ];
        Contact emp = [Select Id, Name From Contact WHERE Id =: employeeId   LIMIT 1 ];
        
        Delete empManager;
        
        LeaveRequestWrapper.LeaveRequest requestData = new LeaveRequestWrapper.LeaveRequest();
        requestData.startDate = Date.today();
        requestData.endDate = Date.today();
        requestData.leaveType = 'Sick';
        requestData.reason = 'not well';
        requestData.employeeCode = emp.Id;
        requestData.startDuration = 'Full Day';
        
        //Act
        Test.startTest();
        LeaveRequestService.createLeaveRequest(requestData);
        Test.stopTest();           
    }
}