/**
* @description REST API endpoint for Attendance management (ClockIn / ClockOut / GetLast5Days).
*              Handles incoming POST requests, validates input, delegates to AttendanceService,
*              and returns a clean JSON response with only non-null fields.
* @createdDate      05/05/2026
* @createdBy        Aditya Rai
* @LastModifiedDate 21/05/2026
* @LastModifiedBy   Aditya Rai
*/
@RestResource(urlMapping='/AttendanceAPI/*')
global with sharing class AttendanceAPI {
    /**
    * @description REST API endpoint for Attendance management (ClockIn / ClockOut / GetLast5Days).
    *              Handles incoming POST requests, validates input, delegates to AttendanceService,
    *              and returns a clean JSON response with only non-null fields.
    * @createdDate      05/05/2026
    * @createdBy        Aditya Rai
    * @LastModifiedDate 21/05/2026
    * @LastModifiedBy   Aditya Rai
    */
    @HttpPost global static void manageAttendance() {
        AttendanceWrapper res = new AttendanceWrapper();
        try {
            String body = RestContext.request.requestBody.toString();
            Map<String, Object> rawMap = (Map<String, Object>) JSON.deserializeUntyped(body);
            String action = (String) rawMap.get('action');
            
            if (action == 'ClockIn') {
                handleClockIn(body, res);
            } else if (action == 'ClockOut') {
                handleClockOut(body, res);
                // ADDED : GetLast5Days action handle karne ke liye
            } else if (action == 'GetLast5Days') {
                handleGetLast5Days(body, res);
                // ADDED END
            } else {
                res.message = 'Invalid Action';
            }
        } catch (Exception e) {
            res.message = 'Error : ' + e.getMessage();
        }
        sendResponse(res);
    }
    
    private static void handleClockIn(String body, AttendanceWrapper res) {
        AttendanceWrapper.ClockInRequest reqObj =
            (AttendanceWrapper.ClockInRequest) JSON.deserialize(body, AttendanceWrapper.ClockInRequest.class);
        
        if (String.isBlank(reqObj.employeeId)) {
            res.message = 'Employee Id is required';
            sendResponse(res);
            return;
        }
        
        AttendanceWrapper.ClockInResponse clockInRes = AttendanceService.clockIn(reqObj);
        res.message         = clockInRes.message;
        res.employeeId      = clockInRes.employeeId;
        res.action          = clockInRes.action;
        res.clockInTime     = clockInRes.clockInTime;
        res.workMode        = clockInRes.workMode;
        // res.loggedIP     = clockInRes.loggedIP;
        res.attendanceLogId = clockInRes.attendanceLogId;
    }
    
    private static void handleClockOut(String body, AttendanceWrapper res) {
        AttendanceWrapper.ClockOutRequest reqObj =
            (AttendanceWrapper.ClockOutRequest) JSON.deserialize(body, AttendanceWrapper.ClockOutRequest.class);
        
        if (String.isBlank(reqObj.employeeId)) {
            res.message = 'Employee Id is required';
            sendResponse(res);
            return;
        }
        
        AttendanceWrapper.ClockOutResponse clockOutRes = AttendanceService.clockOut(reqObj);
        res.message          = clockOutRes.message;
        res.employeeId       = clockOutRes.employeeId;
        res.action           = clockOutRes.action;
        res.clockOutTime     = clockOutRes.clockOutTime;
        res.workMode         = clockOutRes.workMode;
        // res.loggedIP      = clockOutRes.loggedIP;
        res.attendanceLogId  = clockOutRes.attendanceLogId;
        res.totalWorkingTime = clockOutRes.totalWorkingTime;
        res.totalHours       = clockOutRes.totalHours;
    }
    
    // last 5 days attendance
    private static void handleGetLast5Days(String body, AttendanceWrapper res) {
        Map<String, Object> rawMap = (Map<String, Object>) JSON.deserializeUntyped(body);
        String employeeId = (String) rawMap.get('employeeId');
        
        if (String.isBlank(employeeId)) {
            res.message = 'Employee Id is required';
            return;
        }
        
        List<Attendance_Log__c> logs = AttendanceService.getLast5DaysAttendance(employeeId);
        
        res.employeeId        = employeeId;
        res.message           = logs.isEmpty() ? 'No records found' : 'Records fetched successfully';
        res.attendanceRecords = new List<AttendanceWrapper.AttendanceDayRecord>();
        
        for (Attendance_Log__c log : logs) {
            AttendanceWrapper.AttendanceDayRecord rec = new AttendanceWrapper.AttendanceDayRecord();
            rec.attendanceDate   = String.valueOf(log.Date__c);    
            rec.clockInTime      = String.valueOf(log.Clock_In_Time__c);
            rec.clockOutTime     = String.valueOf(log.Clock_Out_Time__c);
            rec.totalWorkingTime = log.Total_Working_Time__c;
            rec.totalHours       = log.Total_Hours__c;
            
            // Status Total_Hours
            if (log.Total_Hours__c == null || log.Total_Hours__c < 4) {
                rec.status = 'Absent';
            } else if (log.Total_Hours__c < 8) {
                rec.status = 'Half Day';
            } else {
                rec.status = 'Full Day';
            }
            
            res.attendanceRecords.add(rec);
        }
    }
    //end
    private static void sendResponse(AttendanceWrapper res) {
        Map<String, Object> resMap = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(res));
        Map<String, Object> cleanMap = new Map<String, Object>();
        
        for (String key : resMap.keySet()) {
            if (resMap.get(key) != null) {
                cleanMap.put(key, resMap.get(key));
            }
        }
        
        RestContext.response.addHeader('Content-Type', 'application/json');
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(cleanMap));
    }
}