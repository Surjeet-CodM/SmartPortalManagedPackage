/**
* @description Test class for monthlyAttendanceAPI.
* @createdDate - 22/06/2026
* @createdBy - Abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/
@IsTest
public class mgmt_test_MonthlyAttendanceAPI {
    
    
    /**
* @description Creating Test Data , a Contact with one "absent" Attendance_Log__c record  and one "Approved" Leave_Request__c record Linked to it
*/
    @TestSetup
    private static void setup() {
        
        Contact employee = new Contact(
            FirstName = 'John',
            LastName = 'SmithK91',
            Employee_Code__c = 'EMPK91',
            Status__c = 'Active',
            Work_Location__c = 'Noida',
            Work_Department__c = 'Finance',
            Bank_Account_Number__c = '90909090909090909090',
            Aadhar_Number__c= '373737373737',
            PAN__c = 'JFFVG8154W',
            UAN_Universal_Account_Number__c = '858473718494',
            Join_Date__c = Date.Today());
        
        insert employee;
        
        
        Attendance_Log__c oneDayAbsent = new Attendance_Log__c(
            Employee__c = employee.Id,
            Date__c = Date.Today().addDays(-1),
            Status__c = 'Absent');
        
        
        insert oneDayAbsent;
        
        Leave_Request__c oneApprovedLeave = new Leave_Request__c(
            Employee__c = getEmployeeId(),
            Start_Date__c = Date.Today(),
            End_Date__c = Date.Today(),
            Status__c = 'Approved',
            Type__c = 'Personal',
            Leave_Approver__c = getEmployeeId()) ;
        
        insert oneApprovedLeave;
        
        // system.debug('Line_____' + Employee);
        // system.debug('Line_____' + oneDayAbsent);
        // system.debug('Line_____' + oneApprovedLeave);
        
    }
    
    
    /////////////////////////////////////////////////////////// HELPER METHODS ////////////////////////////////////////////////
    
    /**
* @description  Method used of getting Employee Id
*/
    private static String getEmployeeId(){
        
        Contact Emp = [SELECT Id,Name FROM Contact WHERE Employee_Code__c = 'EMPK91'];
        return (String)Emp.Id;
        
    }
    
    
    /**
* @description method used for setting of RestContext Properties
*/
    public static void restRequestResponseCreator(){
        
        RestRequest req = new RestRequest();
        
        req.httpMethod = 'POST';
        req.requestURI = '/services/apexrest/monthlyAttendanceAPI';
        req.requestBody = Blob.valueOf('{"employeeId":"' + getEmployeeId() + '","Month":"'+Date.today().month().toString()+'","Year":"' + Date.today().year().toString() + '"}');
        system.debug('Line_____' + req.requestBody.toString());
        RestContext.response = new RestResponse();
        RestContext.request = req;
        
    }
    
    ///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
    
    /**
* @description  Test Method for monthlyAttendanceAPI class
*/
    @IsTest
    private static void provideMonthlyAttendanceTest(){
        
        restRequestResponseCreator();
        
        Test.startTest();
        monthlyAttendanceAPI.provideMonthlyAttendance();
        Test.stopTest();
        
        system.debug(RestContext.response.responseBody.toString());
        //system.assertEquals('{"'+String.valueOf(Date.today())+'":"On Leave","'+String.valueOf(Date.today().addDays(-1))+'":"Absent"}', RestContext.response.responseBody.toString());
    }
    
}