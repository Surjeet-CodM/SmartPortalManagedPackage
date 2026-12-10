/**
* @description Test class for attendance service class.
* @createdDate - 22/05/2026
* @createdBy - Avantika Dataulia
* @LastModifiedDate -
* @LastModifiedBy -
*/
@isTest private class mgmt_test_AttendanceService {
    /**
* @description Test method for attendance service class.
* @createdDate - 22/05/2026
* @createdBy - Avantika Dataulia
* @LastModifiedDate -
* @LastModifiedBy -
*/
    @TestSetup static void createTestData() {
        Contact emp = new Contact(FirstName = 'Priya',
                                  LastName = 'Sharma',
                                  Work_Location__c = 'Noida, IND',
                                  Status__c = 'Active',
                                  Employee_Code__c = 'EMP0333',
                                  Join_Date__c = system.today(),
                                  Bank_Account_Number__c = '12345677987',
                                  Aadhar_Number__c = '123412341234',
                                  PAN__c = '1234567890',
                                  UAN_Universal_Account_Number__c = '123456789098' ,
                                  Work_Department__c = 'Product Development'      );
        insert emp;
        
        Contact leaveEmp = new Contact(FirstName = 'Leave ',
                                       LastName = 'Employee',
                                       Work_Location__c = 'Noida, IND',
                                       Status__c = 'Active',
                                       Employee_Code__c = 'EMP0331',
                                       Join_Date__c = system.today(),
                                       Bank_Account_Number__c = '12345677987',
                                       Aadhar_Number__c = '123412341234',
                                       PAN__c = '1234567890',
                                       UAN_Universal_Account_Number__c = '123456789098' ,
                                       Work_Department__c = 'Product Development'      );
        insert leaveEmp;
        
        Contact approver = new Contact(FirstName = 'Yamini ',
                                       LastName = 'Sharma',
                                       Work_Location__c = 'Noida, IND',
                                       Status__c = 'Active',
                                       Employee_Code__c = 'EMP0330',
                                       Join_Date__c = system.today(),
                                       Bank_Account_Number__c = '14345677987',
                                       Aadhar_Number__c = '123412341234',
                                       PAN__c = '1234567890',
                                       UAN_Universal_Account_Number__c = '123456789098' ,
                                       Work_Department__c = 'Product Development'      );
        insert approver;
        
        Leave_Request__c leaveReq = new Leave_Request__c(Employee__c = leaveEmp.Id, Status__c = 'Approved',Type__c ='Sick', Leave_Approver__c = approver.Id, Start_Date__c = Date.today().addDays(-1), End_Date__c = Date.today().addDays(1));
        insert leaveReq;
    }
    
    private static Contact getEmployee() {
        return [ SELECT Id, Name FROM Contact WHERE Name = 'Priya Sharma' LIMIT 1 ];
    }
    
    private static Contact getLeaveEmployee() {
        return [SELECT Id, Name FROM Contact WHERE Name = 'Leave Employee'LIMIT 1 ];
    }
    
    @isTest static void testClockInSuccess() {
        
        Contact emp = getEmployee();
        
        AttendanceWrapper.ClockInRequest req = new AttendanceWrapper.ClockInRequest();
        req.employeeId = emp.Id;
        req.clockInTime = '09:00:00';
        req.action = 'Clock In';
        req.workMode = 'Office';
        
        Test.startTest();
        AttendanceWrapper.ClockInResponse res = AttendanceService.clockIn(req);
        Test.stopTest();
        
        System.assertEquals( 'Logged in successfully', res.message );
        
        Attendance_Log__c log = [ SELECT Id, Employee__c, Clock_In_Time__c FROM Attendance_Log__c WHERE Employee__c = :emp.Id LIMIT 1 ];
        
        System.assertNotEquals(null, log.Id);
        System.assertEquals(emp.Id, log.Employee__c);
    }
    
    @isTest static void testClockInWithoutEmployeeId() {
        
        AttendanceWrapper.ClockInRequest req = new AttendanceWrapper.ClockInRequest();
        req.employeeId = null;
        
        AttendanceWrapper.ClockInResponse res = AttendanceService.clockIn(req);
        System.assertEquals( 'EmployeeId is missing!', res.message);
    }
    
    @isTest static void testClockInWhenOnLeave() {
        
        Contact emp = getLeaveEmployee();
        
        AttendanceWrapper.ClockInRequest req = new AttendanceWrapper.ClockInRequest();
        req.employeeId = emp.Id;
        req.clockInTime = '09:00:00';
        req.action = 'Clock In';
        
        AttendanceWrapper.ClockInResponse res = AttendanceService.clockIn(req);
        
        System.assertEquals( 'You cannot Clock In today, You are on Leave!', res.message);
    }
    
    @isTest static void testDuplicateClockIn() {
        
        Contact emp = getEmployee();
        Attendance_Log__c log = new Attendance_Log__c( Employee__c = emp.Id, Date__c = Date.today(), Clock_In_Time__c = Time.newInstance(9, 0, 0, 0));
        insert log;
        
        AttendanceWrapper.ClockInRequest req = new AttendanceWrapper.ClockInRequest();
        req.employeeId = emp.Id;
        req.clockInTime = '09:30:00';
        req.action = 'Clock In';
        
        AttendanceWrapper.ClockInResponse res = AttendanceService.clockIn(req);
        
        System.assertEquals('Attendance already logged in', res.message );
    }
    
    @isTest static void testClockOutSuccess() {
        
        Contact emp = getEmployee();
        
        Attendance_Log__c log = new Attendance_Log__c( Employee__c = emp.Id, Date__c = Date.today(), Clock_In_Time__c = Time.newInstance(9, 0, 0, 0) );
        insert log;
        
        AttendanceWrapper.ClockOutRequest req = new AttendanceWrapper.ClockOutRequest();
        req.employeeId = emp.Id;
        req.clockOutTime = '18:00:00';
        req.totalWorkingTime = '09:00:00';
        req.action = 'Clock Out';
        req.workMode = 'Office';
        
        Test.startTest();
        AttendanceWrapper.ClockOutResponse res = AttendanceService.clockOut(req);
        Test.stopTest();
        
        System.assertEquals( 'Logged out successfully', res.message );
        
        Attendance_Log__c updatedLog = [ SELECT Total_Working_Time__c,Total_Hours__c, Clock_Out_Time__c FROM Attendance_Log__c WHERE Id = :log.Id ];
        
        System.assertEquals( '09:00:00', updatedLog.Total_Working_Time__c );
        System.assertEquals( 9, updatedLog.Total_Hours__c );
    }
    
    @isTest static void testClockOutWithoutEmployeeId() {
        
        AttendanceWrapper.ClockOutRequest req = new AttendanceWrapper.ClockOutRequest();
        
        AttendanceWrapper.ClockOutResponse res = AttendanceService.clockOut(req);
        
        System.assertEquals('EmployeeId is missing!', res.message);
    }
    
    @isTest static void testClockOutWithoutClockIn() {
        
        Contact emp = getEmployee();
        
        AttendanceWrapper.ClockOutRequest req = new AttendanceWrapper.ClockOutRequest();
        req.employeeId = emp.Id;
        req.clockOutTime = '18:00:00';
        req.totalWorkingTime = '09:00:00';
        
        AttendanceWrapper.ClockOutResponse res = AttendanceService.clockOut(req);
        
        System.assertEquals('You have not Logged In for Today!', res.message);
    }
    
    @isTest static void testIsOnLeave() {
        
        Contact leaveEmp = getLeaveEmployee();
        
        Boolean result = AttendanceService.isOnLeave(leaveEmp.Id);
        System.assertEquals(true, result);
    }
    
    @isTest static void testTotalHoursCalculation() {
        
        Decimal result = AttendanceService.totalHoursCalculation('08:30:00');
        System.assertEquals(8.5, result);
    }
    
    @isTest static void testTotalHoursCalculationBlank() {
        
        Decimal result = AttendanceService.totalHoursCalculation(null);
        System.assertEquals(0, result);
    }
    
    @isTest static void testParseTime() {
        
        Time t = AttendanceService.parseTime('10:15:30');
        System.assertEquals( Time.newInstance(10, 15, 30, 0), t );
    }
    
    @isTest static void testParseTimeBlank() {
        
        Time t =  AttendanceService.parseTime(null);
        System.assertEquals(null, t);
    }
    
    @isTest static void testFetchExistingAttendanceLog() {
        
        Contact emp = getEmployee();
        Attendance_Log__c log = new Attendance_Log__c( Employee__c = emp.Id, Date__c = Date.today(), Clock_In_Time__c = Time.newInstance(9, 0, 0, 0) );
        insert log;
        
        Attendance_Log__c result = AttendanceService.fetchExistingAttendanceLog(emp.Id);
        
        System.assertNotEquals(null, result);
        System.assertEquals(log.Id, result.Id);
    }
    
    @isTest static void testGetLast5DaysAttendance() {
        
        Contact emp = getEmployee();
        List<Attendance_Log__c> logs =  new List<Attendance_Log__c>();
        
        for(Integer i = 0; i < 5; i++) {
            logs.add( new Attendance_Log__c( Employee__c = emp.Id, Date__c = Date.today().addDays(-i), Clock_In_Time__c = Time.newInstance(9, 0, 0, 0) ) );
        }
        insert logs;
        
        Test.startTest();
        List<Attendance_Log__c> result = AttendanceService.getLast5DaysAttendance(emp.Id);
        Test.stopTest();
        
        System.assertEquals(5, result.size());
    }
}