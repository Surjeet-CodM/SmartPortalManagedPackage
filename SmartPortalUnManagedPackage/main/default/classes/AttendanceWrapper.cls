/**
* @description Wrapper class for AttendanceAPI
* @createdDate - 08/05/2026
* @createdBy - Aditya Rai
* @LastModifiedDate - 13/05/2026
* @LastModifiedBy - Yamini Sharma
*/
global class AttendanceWrapper {
    public String  message;
    public String  employeeId;
    public String  action;
    public String  clockInTime;
    public String  clockOutTime;
    public String  workMode;
    // public String loggedIP;
    public String  attendanceLogId;
    public String  totalWorkingTime;
    public Decimal totalHours;
    public String  status;

    // Last 5 days
    public List<AttendanceDayRecord> attendanceRecords;

    // Request Subclasses
    global class ClockInRequest {
        public String employeeId;
        public String action;
        public String clockInTime;
        public String workMode;
        // public String loggedIP;
    }

    global class ClockOutRequest {
        public String employeeId;
        public String action;
        public String clockOutTime;
        public String workMode;
        // public String loggedIP;
        public String totalWorkingTime;
    }

    // Response Subclasses
    global class ClockInResponse {
        public String message;
        public String employeeId;
        public String action;
        public String clockInTime;
        public String workMode;
        // public String loggedIP;
        public String attendanceLogId;
    }

    global class ClockOutResponse {
        public String  message;
        public String  employeeId;
        public String  action;
        public String  clockOutTime;
        public String  workMode;
        // public String loggedIP;
        public String  attendanceLogId;
        public String  totalWorkingTime;
        public Decimal totalHours;
    }
    
    global class AttendanceDayRecord {
        public String  attendanceDate;   
        public String  clockInTime;       
        public String  clockOutTime;      
        public String  totalWorkingTime;  
        public Decimal totalHours;       
        public String  status;            
    }
}