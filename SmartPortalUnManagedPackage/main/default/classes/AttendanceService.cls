/**
 * @description Service class handling business logic for Employee Attendance.
 *              Processes ClockIn and ClockOut requests received from AttendanceAPI.
 * @createdDate 5/5/2026
 * @createdBy Aditya Rai
 * @LastModifiedDate 15/05/2026
 * @LastModifiedBy   Aditya Rai
 */
public class AttendanceService {
    
    // CLOCK IN
    /**
     * @description method for service class handling business logic for ClockIn requests received from AttendanceAPI.
     */
    public static AttendanceWrapper.ClockInResponse clockIn(AttendanceWrapper.ClockInRequest req) {
        
        AttendanceWrapper.ClockInResponse res = new AttendanceWrapper.ClockInResponse();
        
        if (String.isBlank(req.employeeId)) {
            res.message = 'EmployeeId is missing!';
            return res;
        }
        
        if (isOnLeave(req.employeeId)) {
            res.message    = 'You cannot Clock In today, You are on Leave!';
            res.employeeId = req.employeeId;
            res.action     = req.action;
            return res;
        }
        
        // Fetch office IP from custom metadata and validate against request IP
        // String officeIP = fetchOfficeIP();
        // if (req.loggedIP != officeIP) {
            //     res.message    = 'Access Denied! You are not in Office Network';
            //     res.loggedIP   = req.loggedIP;
            //     res.employeeId = req.employeeId;
            //     res.action     = req.action;
            //     res.workMode   = req.workMode;
            //     return res;
        // }
        
        Attendance_Log__c existing = fetchExistingAttendanceLog(req.employeeId);
        if (existing != null) {
            res.message    = 'Attendance already logged in';
            res.employeeId = req.employeeId;
            res.action     = req.action;
            return res;
        }
        
        Attendance_Log__c log = new Attendance_Log__c();
        log.Employee__c      = req.employeeId;
        log.Date__c          = Date.today();
        log.Clock_In_Time__c = parseTime(req.clockInTime);
        
        try {
            insert log;
            res.message         = 'Logged in successfully';
            res.attendanceLogId = log.Id;
            res.employeeId      = req.employeeId;
            res.action          = req.action;
            res.clockInTime     = req.clockInTime;
            res.workMode        = req.workMode;
            // res.loggedIP     = req.loggedIP;
        } catch (DmlException e) {
            EventLogger.errorLog(e, 'AttendanceService' ,'clockIn' , 'Critical', log.Id);
        res.message = 'Error while logging in';               }
        
        return res;
    }
    
    // CLOCK OUT
    /**
     * @description method for service class handling business logic for ClockOut requests received from AttendanceAPI.
     */
    public static AttendanceWrapper.ClockOutResponse clockOut(AttendanceWrapper.ClockOutRequest req) {
        
        AttendanceWrapper.ClockOutResponse res = new AttendanceWrapper.ClockOutResponse();
        
        if (String.isBlank(req.employeeId)) {
            res.message = 'EmployeeId is missing!';
            return res;
        }
        
        Attendance_Log__c existing = fetchExistingAttendanceLog(req.employeeId);
        if (existing == null) {
            res.message = 'You have not Logged In for Today!';
            return res;
        }
        
        existing.Clock_Out_Time__c     = parseTime(req.clockOutTime);
        existing.Total_Working_Time__c = req.totalWorkingTime;
        existing.Total_Hours__c        = totalHoursCalculation(existing.Total_Working_Time__c);
        // existing.Status__c          = existing.Total_Hours__c < 6 ? 'Half Day' : 'Full Day';
        // if(existing.Total_Hours__c < 4){
            //     existing.Status__c = 'Absent';
        // } else if(existing.Total_Hours__c < 8 & existing.Total_Hours__c > 4){
            //     existing.Status__c = 'Half Day';
        // } else {
            //     existing.Status__c = 'Full Day';
        // }
        
        try {
            update existing;
            res.message          = 'Logged out successfully';
            res.attendanceLogId  = existing.Id;
            res.totalHours       = existing.Total_Hours__c;
            res.totalWorkingTime = existing.Total_Working_Time__c;
            res.employeeId       = req.employeeId;
            res.action           = req.action;
            res.workMode         = req.workMode;
            // res.loggedIP      = req.loggedIP;
            res.clockOutTime     = req.clockOutTime;
        } catch (DmlException e) {
            EventLogger.errorLog(e, 'AttendanceService' ,'clockOut' , 'Critical', existing.Id);
            res.message = 'Error while logging out:::::' +  e.getMessage() + '____' + e.getStackTraceString() + '____' + e.getDmlFieldNames(0) + '____' + e.getLineNumber() + '____' + e.getTypeName();
        }
        
        return res;
    }
    
    // HELPER METHODS
    
    // public static String fetchOfficeIP() {
        //     Office_IP_Address__mdt setting = Office_IP_Address__mdt.getInstance('Office_IP');
        //     return setting != null ? setting.Office_IP__c : null;
    // }
    /*
     * @description method checking that if the the employee is on leave.
     */
    public static Boolean isOnLeave(String employeeId) {
        List<Leave_Request__c> leaves = [ SELECT Id FROM Leave_Request__c WHERE Employee__c = :employeeId  AND   Status__c     = 'Approved'
            AND   Start_Date__c <= :Date.today() AND   End_Date__c   >= :Date.today()  LIMIT 1 ];
        return !leaves.isEmpty();
    }
    public static Decimal totalHoursCalculation(String totalWorkingTime) {
        if (String.isBlank(totalWorkingTime)) return 0;
        
        List<String> parts = totalWorkingTime.split(':');
        Integer hours   = Integer.valueOf(parts[0]);
        Integer minutes = Integer.valueOf(parts[1]);
        Integer seconds = Integer.valueOf(parts[2]);
        
        Decimal totalHours = hours + (minutes / 60.0) + (seconds / 3600.0);
        System.debug('Total Hours: ' + totalHours);
        return totalHours;
    }
    
    public static Time parseTime(String timeStr) {
        if (String.isBlank(timeStr)) return null;
        
        List<String> parts = timeStr.split(':');
        Integer hours   = Integer.valueOf(parts[0]);
        Integer minutes = Integer.valueOf(parts[1]);
        Integer seconds = Integer.valueOf(parts[2]);
        
        return Time.newInstance(hours, minutes, seconds, 0);
    }
    
    public static Attendance_Log__c fetchExistingAttendanceLog(String employeeId) {
        List<Attendance_Log__c> logs = [SELECT Id, Total_Hours__c, Clock_In_Time__c, Clock_Out_Time__c, Total_Working_Time__c
            FROM   Attendance_Log__c WHERE  Employee__c = :employeeId AND Date__c = :Date.today() LIMIT  1 ];
        return logs.isEmpty() ? null : logs[0];
    }
    
    /**
     * @description :
     * @param  employeeId  Employee__c field value (Salesforce Record Id)
     * @return             List of Attendance_Log__c, max 5 records
     */
    public static List<Attendance_Log__c> getLast5DaysAttendance(String employeeId) {
        
        return [SELECT Id, Date__c, Clock_In_Time__c, Clock_Out_Time__c, Total_Working_Time__c, Total_Hours__c FROM Attendance_Log__c WHERE Employee__c = :employeeId ORDER BY CreatedDate
         DESC ];
    }
}