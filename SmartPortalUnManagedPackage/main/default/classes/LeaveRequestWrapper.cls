/**
* @description Wrapper class of LeaveRequestApi
* @createdDate - 22/5/2026
* @createdBy - Avantika Dataulia
* @LastModifiedDate  - 
* @LastModifiedBy  - 
*/
global class LeaveRequestWrapper {
    //Request class
    global class LeaveRequest {
        public date startDate;
        public date endDate;
        public string reason;  
        public string leaveType;
        public Id employeeCode;
        public string startDuration; 
        public string endDuration; 
    } 
    //Response class
    global class LeaveResponse{
        public string message;   
    } 
}