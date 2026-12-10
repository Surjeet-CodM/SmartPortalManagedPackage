/**
*  @description       : Test class for AttendanceAPI REST endpoint.
* @createdDate       : 03/06/2026
* @createdBy         : Abhay Sharma
* @LastModifiedDate  : 05/06/2026
* @LastModifiedBy    : Abhay Sharma
*/
@isTest
private class mgmt_test_AttendanceAPI {
    
    
    /**
* @description : A static List (reqList) that contains test http request strings
*                Creates common test data used across all test methods.
*                Includes Contact (Employee), List of 5 Attendance Logs (attendanceLogs),
*
*/
    
    private static List<String> reqList = new List<String>{'{"action":""}',
        '{"action":"ClockIn","EmployeeId":""}',
        '{"action":"ClockOut","EmployeeId":""}',
        '{"action":"GetLast5Days","EmployeeId":""}'};
            
            @testSetup 
            static void setup() {
                
                Contact Employee = new Contact(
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
                
                insert Employee;
                
                
                List<Attendance_Log__c> attendanceLogs = new List<Attendance_Log__c>();
                
                Date today_date = Date.Today();
                
                for(Integer i=1;i<=5;i++){
                    Attendance_Log__c Log = new Attendance_Log__c();
                    Log.Name = 'testClassLog' + i;
                    Log.Employee__c = Employee.Id;
                    Log.Date__c = today_date.addDays(-i);
                    attendanceLogs.add(Log);
                }
                
                insert attendanceLogs;
                
            }
    
    
    
    ///////////////////////////////////////////////                HELPER METHODS                ///////////////////////////////////////
    
    
    
    /**
* @description : returns the Employee Id as a String
*                so it can be concatinated to the test http request.
*                return tpye — string.
*/
    private static String getEmployeeId(){
        
        Contact Emp = [SELECT Id,Name,Employee_Code__c FROM Contact WHERE Employee_Code__c = 'EMPK91' LIMIT 1];
        return  Emp.Id.toString();
        
    }
    
    /**
* @description : method used for generating RestRequest
*
*/
    private static void generateRequest(String body) {
        RestRequest req  = new RestRequest();
        
        req.requestURI  = '/services/apexrest/AttendanceAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf(body);
        
        RestContext.request  = req;
        RestContext.response = new RestResponse();
    }
    
    /**
* @description : method used for calling generateRequest,manageAttendance methods for  Action,No Action, that have no employee Id
*                and return the response Message as a string
*
*/
    private static String getMessage(String req){
        
        system.debug('getMessage ran with argument' + req);
        
        generateRequest(req);
        AttendanceAPI.manageAttendance();
        
        String resBody = RestContext.response.responseBody.toString() ;
        Map<String,Object> json_Map = (Map<String,Object>) JSON.deserializeUntyped(resBody);
        return (String)json_Map.get('message');
        
    }
    
    /**
* @description : method used to return the response Message as a string
*                for test cases that have an Employee Id
*
*/
    private static String getMessage(){
        
        system.debug('getMessage ran without argument');
        
        String resBody = RestContext.response.responseBody.toString() ;
        Map<String,Object> json_Map = (Map<String,Object>) JSON.deserializeUntyped(resBody);
        return (String)json_Map.get('message');
        
    }
    
    
    /**************************************Testing with No action or  Action With No Employee Id*****************************************/
    
    /**
* @description : method used to test assertion in case of No Action and Action without Employee Id using a for loop that iterates over reqList values
*                and asserting for each case one by one
*
*/
    @isTest static void testActions() {
        
        Test.startTest();
        for(String req : reqList){
            
            if(reqList.get(0) == req){
                
                system.assertEquals('Invalid Action', getMessage(req),'assertion for No action ');
            }
            else if(reqList.get(1) == req){
                
                system.assertEquals('Employee Id is required', getMessage(req),'assertion for No EmployeeID');
                
            }else if(reqList.get(2) == req){
                
                system.assertEquals('Employee Id is required', getMessage(req),'assertion for No EmployeeID');
                
            }else if(reqList.get(3) == req){
                
                system.assertEquals('Employee Id is required', getMessage(req),'assertion for No EmployeeID');
                
            }
            
        }
        Test.stopTest();
        
    }
    
    
    
    /**************************************Testing Action With Employee Id***************************************************************/
    
    
    
    /**
* @description : method used to assert if User Can Clock In Successfully
*
*
*/
    @isTest static void testSuccessfulLogin() {
        
        generateRequest('{"action":"ClockIn","EmployeeId":"' + getEmployeeId() + '","clockInTime":"","workMode":""}');
        
        Test.startTest();
        AttendanceAPI.manageAttendance();
        Test.stopTest();
        
        
        system.assertEquals('Logged in successfully', getMessage());
    }
    
    
    /**********************************************************************************************************************************/
    
    
    /**
* @description : test method used  for inserting a Attendance Log record -
*                with Date as today's date and assert if user can Clock Out successfully
*
*/
    @isTest static void testSuccessfulLogout() {
        
        Attendance_Log__c testAttendanceLog = new Attendance_Log__c(
            Name = 'testClassLog',
            Employee__c = (Id)getEmployeeId(),
            Date__c = Date.Today());
        
        insert testAttendanceLog;
        
        generateRequest('{"action":"ClockOut","EmployeeId":"' + getEmployeeId() + '","clockOutTime":"","workMode":""}');
        
        Test.startTest();
        AttendanceAPI.manageAttendance();
        Test.stopTest();
        
        system.assertEquals('Logged out successfully', getMessage());
    }
    
    
    /**********************************************************************************************************************************/
    
    /**
* @description : method used Assert if Recent 5 Attendance Logs are fetched successfully
*
*
*/
    @isTest static void testSuccessfulFetch() {
        
        generateRequest('{"action":"GetLast5Days","employeeId":"' + getEmployeeId() + '"}');
        
        Test.startTest();
        AttendanceAPI.manageAttendance();
        Test.stopTest();
        
        system.assertEquals('Records fetched successfully', getMessage());
    }
}