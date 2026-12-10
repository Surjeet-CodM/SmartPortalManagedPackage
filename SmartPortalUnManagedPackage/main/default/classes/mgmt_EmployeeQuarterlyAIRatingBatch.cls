/**
 * @description REST API ENDPOINT FOR APPROVAL OF LEAVE REQUESTS AND TIMESHEETS
 * @createdDate - 12/10/2026
 * @createdBy - abhay
 *
 */
public class mgmt_EmployeeQuarterlyAIRatingBatch implements Database.Batchable<SObject>, Database.Stateful {
    
    public mgmt_EmployeeQuarterlyAIRatingBatch(String Quarter, String Year, Date QuarterStartDate, Date QuarterEndDate){
        this.Quarter = Quarter;
        this.Year = Year;
        this.QuarterStartDate = QuarterStartDate;
        this.QuarterEndDate = QuarterEndDate;
    }
    
    public mgmt_EmployeeQuarterlyAIRatingBatch(String Quarter, String Year, Date QuarterStartDate, Date QuarterEndDate, Set<Id> employeeIdSet){
        this.Quarter = Quarter;
        this.Year = Year;
        this.QuarterStartDate = QuarterStartDate;
        this.QuarterEndDate = QuarterEndDate;
        this.employeeIdSet = employeeIdSet;
    }
    
    String Quarter;
    String Year;
    Date QuarterStartDate;
    Date QuarterEndDate;
    Set<Id> employeeIdSet = new Set<Id>();
    
    class EmployeeData {
        
        public EmployeeData(String employee_id) {
            this.employee_id = employee_id;
        }
        
        String employee_id;
        List<LeaveRequestData> leaveRequests;
        Integer leaveRequestsSize;
        List<ProjectAssignmentData> projectAssignments;
        Integer projectAssignmentsSize;
        List<TimesheetData> timesheets;
        Integer timesheetsSize;
        List<AttendanceLogData> attendanceLogs;
        Integer attendanceLogsSize;
    }
    class LeaveRequestData {
        String leaveType;
        String leaveReason;
        String leaveStart_Date;
        String leaveEnd_Date;
        String Number_of_Days;
        String leaveStatus;
        String leaveCreatedDate;
    }
    class ProjectAssignmentData {
        
        String projectName;
        String projectAssignmentName;
        String Start_Date;
        String End_Date;
        String Status;
        String Standard_Hours_Per_Week;
        String CreatedDate;
    }
    class TimesheetData {
        
        String projectName;
        String projectAssignmentName;
        String Week_Start_Date;
        String Week_End_Date;
        String Weekly_Working_Hours;
        String Total_Break_Minutes;
        String Status;
        String Submitted_DateTime;
        String Approved_DateTime;
        String CreatedDate;
    }
    class AttendanceLogData {
        
        String attendanceDate;
        String Status;
        String Clock_In_Time;
        String Clock_Out_Time;
        String Total_Working_Time;
        String CreatedDate;
    }
    
    
    public Database.QueryLocator start(Database.BatchableContext bc){
        
        system.debug('mgmt_EmployeeQuarterlyAIRatingBatch start');
        system.debug(DateTime.now().time());
        // if (employeeIdSet == null || employeeIdSet.isEmpty()) {
            //     return Database.getQueryLocator('Select ID FROM Contact Limit 8');
        // }else {
            return Database.getQueryLocator('SELECT Id FROM Contact WHERE Id IN :employeeIdSet');
        // }
    }
    
    public void execute(Database.BatchableContext bc, List<Contact> employees){
        
        system.debug('mgmt_EmployeeQuarterlyAIRatingBatch execute');
        system.debug(DateTime.now().time());
        
        List<EmployeeData> employeeDataList = new List<EmployeeData>();
        Map<String,String> employeeDataStringMap = new Map<String,String>();
        Map<String,String> employeeRatingsMap= new Map<String,String>();
        Set<Id> employeeIdSet = new Set<Id>();
        for(contact emp : employees){
            employeeIdSet.add(emp.Id);
            employeeDataList.add(new EmployeeData(emp.Id));
        }
        
        List<Leave_Request__c> leaveRequests = [SELECT Employee__c,Type__c,Reason__c,Start_Date__c,End_Date__c,Number_of_Days__c,Status__c,CreatedDate FROM Leave_Request__c WHERE Employee__c IN :employeeIdSet AND Start_Date__c < :QuarterEndDate AND End_Date__c > :QuarterStartDate ORDER BY Start_Date__c ASC];
        List<ProjectAssignment__c> projectAssignments = [SELECT Employee__c,Project__r.Name,Name,Start_Date__c,End_Date__c,Status__c,CreatedDate,Standard_Hours_Per_Week__c FROM ProjectAssignment__c WHERE Employee__c IN :employeeIdSet AND Start_Date__c < :QuarterEndDate AND End_Date__c > :QuarterStartDate ORDER BY Start_Date__c ASC];
        List<Timesheet__c> timesheetsData = [SELECT Employee__c,Project__r.Name,Assignment__r.Name,Week_Start_Date__c,Week_End_Date__c,Weekly_Working_Hours__c,Total_Break_Minutes__c,Status__c,Submitted_DateTime__c,Approved_DateTime__c,CreatedDate FROM Timesheet__c WHERE Employee__c IN :employeeIdSet AND Week_End_Date__c < :QuarterEndDate AND Week_End_Date__c > :QuarterStartDate ORDER BY Week_End_Date__c ASC];
        List<Attendance_Log__c> attendanceLogs = [SELECT Employee__c,Date__c,CreatedDate,Status__c,Clock_In_Time__c,Clock_Out_Time__c,Total_Working_Time__c FROM Attendance_Log__c WHERE Employee__c IN :employeeIdSet AND Date__c >= :QuarterStartDate AND Date__c <= :QuarterEndDate ORDER BY Date__c ASC];
        
        mapAttendanceLogs(attendanceLogs, employeeDataList);
        mapLeaveRequests(leaveRequests, employeeDataList);
        mapProjectAssignments(projectAssignments, employeeDataList);
        mapTimesheets(timesheetsData, employeeDataList);
        
        generateJSONStrings(employeeDataList, employeeDataStringMap);
        generateAiRating(employeeDataStringMap,employeeRatingsMap);
        
        saveAiRatings(employeeRatingsMap, Quarter, Year, QuarterStartDate, QuarterEndDate);
        
        // for(String each : employeeRatingsMap.keySet()){
            //     system.debug('Employee ID: ' + each + ' AI Rating: ' + employeeRatingsMap.get(each));
        // }
        // for (String employeeJSON : employeeDataStringMap.values()) {
            //     system.debug('Employee JSON: ' + employeeJSON);
        // }
        system.debug('employees: ' + employeeRatingsMap.size());
        system.debug('employees: ' + employeeIdSet.size());
        system.debug('employees: ' + employeeIdSet.toString());
        system.debug('leaveRequests: ' + leaveRequests.size());
        system.debug('projectAssignments: ' + projectAssignments.size());
        system.debug('timesheetsData: ' + timesheetsData.size());
        system.debug('attendanceLogs: ' + attendanceLogs.size());
    }
    
    public void finish(Database.BatchableContext bc){
        system.debug('mgmt_EmployeeQuarterlyAIRatingBatch finish');
        system.debug(DateTime.now().time());
    }
    
    public static void mapAttendanceLogs(List<Attendance_Log__c> attendanceLogs,List<EmployeeData> employeeDataList){
        
        Map<Id, List<AttendanceLogData>> employeeAttendanceLogsMap = new Map<Id, List<AttendanceLogData>>();
        for(Attendance_Log__c attendanceLog : attendanceLogs){
            if(attendanceLog.Employee__c != null){
                if(!employeeAttendanceLogsMap.containsKey(attendanceLog.Employee__c)){
                    employeeAttendanceLogsMap.put(attendanceLog.Employee__c, new List<AttendanceLogData>());
                }
                AttendanceLogData attendanceLogData = new AttendanceLogData();
                attendanceLogData.attendanceDate = String.valueOf(attendanceLog.Date__c);
                attendanceLogData.Status = attendanceLog.Status__c;
                attendanceLogData.Clock_In_Time = String.valueOf(attendanceLog.Clock_In_Time__c);
                attendanceLogData.Clock_Out_Time = String.valueOf(attendanceLog.Clock_Out_Time__c);
                attendanceLogData.Total_Working_Time = String.valueOf(attendanceLog.Total_Working_Time__c);
                attendanceLogData.CreatedDate = String.valueOf(attendanceLog.CreatedDate);
                
                employeeAttendanceLogsMap.get(attendanceLog.Employee__c).add(attendanceLogData);
            }
        }
        
        for(EmployeeData employeeData : employeeDataList){
            if(employeeAttendanceLogsMap.containsKey(employeeData.employee_id)){
                employeeData.attendanceLogs = employeeAttendanceLogsMap.get(employeeData.employee_id);
                employeeData.attendanceLogsSize = employeeAttendanceLogsMap.get(employeeData.employee_id).size();
            } else {
                employeeData.attendanceLogs = new List<AttendanceLogData>();
                employeeData.attendanceLogsSize = 0;
            }
        }
    }
    
    public static void mapLeaveRequests(List<Leave_Request__c> leaveRequests,List<EmployeeData> employeeDataList){
        
        Map<Id, List<LeaveRequestData>> employeeLeaveRequestsMap = new Map<Id, List<LeaveRequestData>>();
        for(Leave_Request__c leaveRequest : leaveRequests){
            if(leaveRequest.Employee__c != null){
                if(!employeeLeaveRequestsMap.containsKey(leaveRequest.Employee__c)){
                    employeeLeaveRequestsMap.put(leaveRequest.Employee__c, new List<LeaveRequestData>());
                }
                LeaveRequestData leaveRequestData = new LeaveRequestData();
                leaveRequestData.leaveType = leaveRequest.Type__c;
                leaveRequestData.leaveReason = leaveRequest.Reason__c;
                leaveRequestData.leaveStart_Date = String.valueOf(leaveRequest.Start_Date__c);
                leaveRequestData.leaveEnd_Date = String.valueOf(leaveRequest.End_Date__c);
                leaveRequestData.Number_of_Days = String.valueOf(leaveRequest.Number_of_Days__c);
                leaveRequestData.leaveStatus = leaveRequest.Status__c;
                leaveRequestData.leaveCreatedDate = String.valueOf(leaveRequest.CreatedDate);
                
                employeeLeaveRequestsMap.get(leaveRequest.Employee__c).add(leaveRequestData);
            }
        }
        
        for(EmployeeData employeeData : employeeDataList){
            if(employeeLeaveRequestsMap.containsKey(employeeData.employee_id)){
                employeeData.leaveRequests = employeeLeaveRequestsMap.get(employeeData.employee_id);
                employeeData.leaveRequestsSize = employeeLeaveRequestsMap.get(employeeData.employee_id).size();
            } else {
                employeeData.leaveRequests = new List<LeaveRequestData>();
                employeeData.leaveRequestsSize = 0;
            }
        }
    }
    
    public static void mapProjectAssignments(List<ProjectAssignment__c> projectAssignments,List<EmployeeData> employeeDataList){
        
        Map<Id, List<ProjectAssignmentData>> employeeProjectAssignmentsMap = new Map<Id, List<ProjectAssignmentData>>();
        for(ProjectAssignment__c projectAssignment : projectAssignments){
            if(projectAssignment.Employee__c != null){
                if(!employeeProjectAssignmentsMap.containsKey(projectAssignment.Employee__c)){
                    employeeProjectAssignmentsMap.put(projectAssignment.Employee__c, new List<ProjectAssignmentData>());
                }
                ProjectAssignmentData projectAssignmentData = new ProjectAssignmentData();
                projectAssignmentData.projectName = projectAssignment.Project__r.Name;
                projectAssignmentData.projectAssignmentName = projectAssignment.Name;
                projectAssignmentData.Start_Date = String.valueOf(projectAssignment.Start_Date__c);
                projectAssignmentData.End_Date = String.valueOf(projectAssignment.End_Date__c);
                projectAssignmentData.Status = projectAssignment.Status__c;
                projectAssignmentData.Standard_Hours_Per_Week = String.valueOf(projectAssignment.Standard_Hours_Per_Week__c);
                projectAssignmentData.CreatedDate = String.valueOf(projectAssignment.CreatedDate);
                
                employeeProjectAssignmentsMap.get(projectAssignment.Employee__c).add(projectAssignmentData);
            }
        }
        
        for(EmployeeData employeeData : employeeDataList){
            if(employeeProjectAssignmentsMap.containsKey(employeeData.employee_id)){
                employeeData.projectAssignments = employeeProjectAssignmentsMap.get(employeeData.employee_id);
                employeeData.projectAssignmentsSize = employeeProjectAssignmentsMap.get(employeeData.employee_id).size();
            } else {
                employeeData.projectAssignments = new List<ProjectAssignmentData>();
                employeeData.projectAssignmentsSize = 0;
            }
        }
    }
    
    public static void mapTimesheets(List<Timesheet__c> timesheets,List<EmployeeData> employeeDataList){
        
        Map<Id, List<TimesheetData>> employeeTimesheetsMap = new Map<Id, List<TimesheetData>>();
        for(Timesheet__c timesheet : timesheets){
            if(timesheet.Employee__c != null){
                if(!employeeTimesheetsMap.containsKey(timesheet.Employee__c)){
                    employeeTimesheetsMap.put(timesheet.Employee__c, new List<TimesheetData>());
                }
                TimesheetData timesheetData = new TimesheetData();
                timesheetData.projectName = timesheet.Project__r.Name;
                timesheetData.projectAssignmentName = timesheet.Assignment__r.Name;
                timesheetData.Week_Start_Date = String.valueOf(timesheet.Week_Start_Date__c);
                timesheetData.Week_End_Date = String.valueOf(timesheet.Week_End_Date__c);
                timesheetData.Weekly_Working_Hours = String.valueOf(timesheet.Weekly_Working_Hours__c);
                timesheetData.Total_Break_Minutes = String.valueOf(timesheet.Total_Break_Minutes__c);
                timesheetData.Status = timesheet.Status__c;
                timesheetData.Submitted_DateTime = String.valueOf(timesheet.Submitted_DateTime__c);
                timesheetData.Approved_DateTime = String.valueOf(timesheet.Approved_DateTime__c);
                timesheetData.CreatedDate = String.valueOf(timesheet.CreatedDate);
                
                employeeTimesheetsMap.get(timesheet.Employee__c).add(timesheetData);
            }
        }
        
        for(EmployeeData employeeData : employeeDataList){
            if(employeeTimesheetsMap.containsKey(employeeData.employee_id)){
                employeeData.timesheets = employeeTimesheetsMap.get(employeeData.employee_id);
                employeeData.timesheetsSize = employeeTimesheetsMap.get(employeeData.employee_id).size();
            } else {
                employeeData.timesheets = new List<TimesheetData>();
                employeeData.timesheetsSize = 0;
            }
        }
    }
    
    public static void generateJSONStrings(List<EmployeeData> employeeDataList, Map<String,String> employeeDataStringMap){
        for(EmployeeData employeeData : employeeDataList){
            String employeeDataJSON = JSON.serialize(employeeData);
            employeeDataStringMap.put(employeeData.employee_id, employeeDataJSON);
        }
    }
    
    public static void generateAiRating(Map<String,String> employeeDataStringMap, Map<String,String> employeeRatingsMap){
        
        system.debug('STAGE::::Generating AI Ratings for employees: ' + employeeDataStringMap.keySet().size());
        ConnectApi.EinsteinPromptTemplateGenerationsInput promptInputs = new ConnectApi.EinsteinPromptTemplateGenerationsInput();
        promptInputs.isPreview = false;
        promptInputs.additionalConfig = new ConnectApi.EinsteinLlmAdditionalConfigInput();
        promptInputs.additionalConfig.applicationName = 'PromptTemplateGenerationsInvocable';
        
        // List<Map<String, ConnectApi.WrappedValue>> inputValues = new List<Map<String, ConnectApi.WrappedValue>>();
        
        for(String employeeId : employeeDataStringMap.keySet()){
            // employeeRatingsMap.put(employeeId, null);
            ConnectApi.WrappedValue wrappedJSON = new connectApi.WrappedValue();
            wrappedJSON.value = employeeDataStringMap.get(employeeId);
            Map<String, ConnectApi.WrappedValue> wrappedValueMap = new Map<String, ConnectApi.WrappedValue>();
            wrappedValueMap.put('Input:employeeQuarterlyData', wrappedJSON);
            
            // inputValues.add(wrappedValueMap);
            // ConnectApi.WrappedValue inputVal= new ConnectApi.WrappedValue();
            // inputVal.value = employeeDataStringMap[0];
            // promptInputs.inputParams = new Map<String, ConnectApi.WrappedValue>{'Input:employeeQuarterlyData' => inputVal};
            
            // for(Map<String, ConnectApi.WrappedValue> inputValue : inputValues) {
                promptInputs.inputParams = wrappedValueMap;
                ConnectApi.EinsteinPromptTemplateGenerationsRepresentation aiRating =  ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate('Quarterly_Employee_Performance_Evaluation', promptInputs);
                employeeRatingsMap.put(employeeId, aiRating.generations[0].text);
                // system.debug('AI Rating for employee: ' + aiRating.generations[0].text);
            // }
        }
    }
    
    public static void saveAiRatings(Map<String,String> employeeRatingsMap, String Quarter, String Year, Date QuarterStartDate, Date QuarterEndDate){
        system.debug('STAGE::::AI Ratings for Quarter: ' + Quarter + ', Year: ' + Year);
        List<Quarterly_AI_Review__c> aiRatingsToInsert = new List<Quarterly_AI_Review__c>();
        for(String employeeId : employeeRatingsMap.keySet()){
            Quarterly_AI_Review__c aiRatingRecord = new Quarterly_AI_Review__c();
            aiRatingRecord.Employee__c = employeeId;
            aiRatingRecord.AI_Review_Year__c = Year;
            aiRatingRecord.AI_Review_Quarter__c = Quarter;
            aiRatingRecord.Rated_Date__c = Date.today();
            aiRatingRecord.Unique_Key__c = Date.today().toString() + '-' + Quarter + '-' + Year + '-' + employeeId;
            aiRatingRecord.Review_Period__c = String.valueOf(QuarterStartDate) + ' to ' + String.valueOf(QuarterEndDate);
            aiRatingRecord.AI_Response_JSON__c = employeeRatingsMap.get(employeeId);
            aiRatingsToInsert.add(aiRatingRecord);
        }
        if(!aiRatingsToInsert.isEmpty()){
            try{
                insert aiRatingsToInsert;
            } catch (DmlException e) {
                system.debug('Error inserting AI Ratings: ' + e.getMessage());
                EventLogger.errorLog(e, 'mgmt_EmployeeQuarterlyAIRatingBatch', 'saveAiRatings', null, null);
            }
        }else {
            system.debug('No AI Ratings to insert for Quarter: ' + Quarter + ', Year: ' + Year);
        }
    }
}