/**
* @description Test class for monthlyAttendanceService.
* @createdDate - 22/06/2026
* @createdBy - Abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/
@IsTest
public class mgmt_test_MonthlyAttendanceService {
    
    /**
* @description Creating Test Data , a Contact with one "absent" Attendance_Log__c record  and one "Approved" Leave_Request__c record Linked to it
*/
    @TestSetup
    public static void setup() {
        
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
        
        
        Attendance_Log__c oneDayAbsent = new Attendance_Log__c(
            Employee__c = Employee.Id,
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
        
        system.debug('Line_____' + Employee);
        system.debug('Line_____' + oneDayAbsent);
        system.debug('Line_____' + oneApprovedLeave);
        
    }
    
    ////////////////////////////////////////////////////////// 	HELPER METHODS //////////////////////////////////////////////////////
    
    /**
* @description  Method used of getting Employee Id
*/
    private static String getEmployeeId(){
        
        Contact Emp = [SELECT Id,Name FROM Contact WHERE Employee_Code__c = 'EMPK91'];
        return (String)Emp.Id;
        
    }
    
    
    
    /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
    
    /**
* @description  Test Method for monthlyAttendanceService class
*/
    @IsTest
    private static void attendanceMappingTest(){
        
        Map<Date,String> testAttendance = new Map<Date,String>();
        Integer currentMonth = Date.Today().month();
        Integer currentYear = Date.Today().year();
        
        Test.startTest();
        testAttendance = monthlyAttendanceService.attendanceMapping(getEmployeeId(),currentMonth,currentYear);
        Test.stopTest();
        
        system.debug('Line____' + testAttendance);
        
        //system.assertEquals(2,testAttendance.values().Size());
        
        
    }
    
    
    
}