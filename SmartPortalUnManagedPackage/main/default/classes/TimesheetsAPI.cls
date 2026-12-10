/**
 * @description REST API endpoint send contracts details.
 * @createdDate - 20/07/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@RestResource(urlMapping ='/TimesheetsAPI/*')
global class TimesheetsAPI {
    
    /**
     * @description Wrapper Class For Contracts Response
     */
    class LastTimesheetDetails{
        
        String timesheetId;
        String timesheetNo;
        Date timesheetWeekStartDate;
        Date timesheetWeekEndDate;
        String timesheetStatus;
        Decimal timesheetWorkingHours;
        List<singleEntryDetails> timesheetEntryDetails = new List<singleEntryDetails>();
        
    }
    class singleEntryDetails{
        
        String entryId;
        Date entryDate;
        Time entryStartTime;
        Time entryFinishTime;
        Decimal entryBreakMinutes;
        String entryNotes;
        
    }
    class assignmentsWrapper{
        
        String assignmentId;
        String assignmentName;
        String employeeName;
        String employeeId;
        String projectName;
        String projectId;
        String clientName;
        String assignmentStatus;
        Decimal hoursPerWeek;
        Date assignmentStartDate;
        Date assignmentEndDate;
        Boolean approvedLeavesExist = false;
        Boolean projectHolidaysExist = false;
        Set<Date> approvedLeaves = new Set<Date>();
        Map<Date,String> projectHolidays = new Map<Date,String>();
        LastTimesheetDetails a_previousTimesheet = new LastTimesheetDetails();
        // List<TimesheetLeaveAndHolidayService.singleHoliday> projectHolidays = new List<TimesheetLeaveAndHolidayService.singleHoliday>();
        
    }
    
    
    /**
     * @description POST Method that sends all the contract details of an Employee
     */
    @HttpPost
    global static void AssignmentsDetails() {
        
        try {
            
            if(RestContext.request.requestBody == null || String.isBlank(RestContext.request.requestBody.toString())){
                
                RestContext.response.statusCode = 400;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('No Request Body Found'));
                return;
            }
            
            
            /**
             * @description Request Mapping and Request Data Validation Checks
             */
            Map<String,Object> Req = (Map<String,Object>)JSON.deserializeUntyped(RestContext.request.requestBody.toString());
            
            
            /**
             * @description Return if EmployeeId is Blank
             */
            if (Req == null || (Req.get('EmployeeId') == null) || String.isBlank((String)Req.get('EmployeeId'))) {
                
                RestContext.response.statusCode = 400;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('No Employee Record Id Provided'));
                return;
            }
            
            
            /**
             * @description Return if Contact(Employees) record does not exist
             */
            String EmployeeId = (String)Req.get('EmployeeId');
            List<Contact> Emp = [SELECT Id, Name,Email,Personal_Email__c FROM Contact WHERE  Id = :EmployeeId LIMIT 1];
            if (Emp.isEmpty()) {
                
                RestContext.response.statusCode = 404;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('No Such Employee With Record Id : ' + EmployeeId));
                return;
            }
            
            
            /**
             * @description Fetch all Assigned Contracts,Latest Saved/Submitted Timesheets and related Daily Entries of an Employee
             */
            List<ProjectAssignment__c> allAssignments = [SELECT Id,Name,Employee__c,Project__c,Employee__r.Name,Project__r.Name,Project__r.Account__r.Name,Project__r.Country__c,Start_Date__c,End_Date__c,Standard_Hours_Per_Week__c,Status__c,
                                                         (SELECT Id,Name,Week_Start_Date__c,Week_End_Date__c,Status__c,Weekly_Working_Hours__c,(SELECT Id,Entry_Date__c,Start_Time__c,Finish_Time__c,Notes__c,Break_Minutes__c,Timesheet__c FROM Timesheet_entries__r )
                                                          FROM Timesheets__r ORDER BY Week_End_Date__c DESC LIMIT 1)
                                                         FROM ProjectAssignment__c 
                                                         WHERE Employee__c = :Emp[0].Id] ;
            
            /**
             * @description Return if Employee has no Assignments
             */
            if (allAssignments.isEmpty()) {
                
                RestContext.response.statusCode = 200;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('No Assignments For Employee With Record Id : ' + EmployeeId));
                return;
            }
            
            
            /**
             * @description Mapping fetched data to the Response Wrapper Class
             */
            List<assignmentsWrapper> allAssignmentsDetails = new List<assignmentsWrapper>();
            for (ProjectAssignment__c each : allAssignments) {
                
                assignmentswrapper  assignment = new assignmentsWrapper();
                assignment.assignmentId = each.Id;
                assignment.assignmentName = each.Name;
                assignment.assignmentStartDate = each.Start_Date__c;
                assignment.assignmentEndDate = each.End_Date__c;
                assignment.assignmentStatus = each.Status__c;
                assignment.hoursPerWeek = each.Standard_Hours_Per_Week__c;
                assignment.employeeName = each.Employee__r.Name;
                assignment.employeeId = each.Employee__c;
                assignment.projectName = each.Project__r.Name;
                assignment.projectId = each.Project__c;
                assignment.clientName = each.Project__r.Account__r.Name;
                
                /**
                 * @description mapping project holidays and approved leaves if no timesheet records found for the assignment
                 */
                if(each.Timesheets__r.isEmpty()){
                    
                    assignment.a_previousTimesheet = null;
                    
                    // assignment.approvedLeaves = TimesheetLeaveAndHolidayService.getEmployeeLeaves(assignment.employeeId, assignment.assignmentStartDate, null, null);
                    if(assignment.approvedLeaves != null && !assignment.approvedLeaves.isEmpty()){
                        assignment.approvedLeavesExist = true;
                    }
                    // assignment.projectHolidays = TimesheetLeaveAndHolidayService.getProjectHolidaysMap(each.Project__r.Country__c, assignment.assignmentStartDate, null,null);
                    if(assignment.projectHolidays != null && !assignment.projectHolidays.isEmpty()){
                        assignment.projectHolidaysExist = true;
                    }
                    
                }
                
                
                /**
                 * @description mapping Latest saved/submitted Timesheet Record details
                 */
                for (Timesheet__c eachTimesheetRecord : each.Timesheets__r) {
                    
                    assignment.a_previousTimesheet.timesheetId = eachTimesheetRecord.Id;
                    assignment.a_previousTimesheet.timesheetNo = eachTimesheetRecord.Name;
                    assignment.a_previousTimesheet.timesheetWeekStartDate = eachTimesheetRecord.Week_Start_Date__c;
                    assignment.a_previousTimesheet.timesheetWeekEndDate = eachTimesheetRecord.Week_End_Date__c;
                    assignment.a_previousTimesheet.timesheetStatus = eachTimesheetRecord.Status__c;
                    assignment.a_previousTimesheet.timesheetWorkingHours = eachTimesheetRecord.Weekly_Working_Hours__c;
                    
                    // assignment.approvedLeaves = TimesheetLeaveAndHolidayService.getEmployeeLeaves(assignment.employeeId, assignment.a_previousTimesheet.timesheetWeekStartDate, assignment.a_previousTimesheet.timesheetWeekEndDate, assignment.a_previousTimesheet.timesheetStatus);
                    if(assignment.approvedLeaves != null && !assignment.approvedLeaves.isEmpty()){
                        assignment.approvedLeavesExist = true;
                    }
                    // assignment.projectHolidays = TimesheetLeaveAndHolidayService.getProjectHolidaysMap(each.Project__r.Country__c, assignment.a_previousTimesheet.timesheetWeekStartDate, assignment.a_previousTimesheet.timesheetWeekEndDate, assignment.a_previousTimesheet.timesheetStatus);
                    if(assignment.projectHolidays != null && !assignment.projectHolidays.isEmpty()){
                        assignment.projectHolidaysExist = true;
                    }
                    
                    
                    /**
                     * @description mapping related timesheet entry records
                     */
                    for (Timesheet_entry__c eachDayEntry : eachTimesheetRecord.Timesheet_entries__r) {
                        
                        singleEntryDetails entryDetails = new singleEntryDetails();
                        entryDetails.entryId = eachDayEntry.Id;
                        entryDetails.entryDate = eachDayEntry.Entry_Date__c;
                        entryDetails.entryStartTime = eachDayEntry.Start_Time__c;
                        entryDetails.entryFinishTime = eachDayEntry.Finish_Time__c;
                        entryDetails.entryNotes = eachDayEntry.Notes__c;
                        entryDetails.entryBreakMinutes = eachDayEntry.Break_Minutes__c;
                        
                        assignment.a_previousTimesheet.timesheetEntryDetails.add(entryDetails);
                    }
                }
                
                allAssignmentsDetails.add(assignment);
            }
            
            /**
             * @description assigning response wrapper class object to RestContext.response
             */
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize(allAssignmentsDetails));
            
        } catch (Exception e) {
            
            RestContext.response.statusCode = 400;
            Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('Error:::' + e.getMessage()+ '_____LINE:::'+ e.getLineNumber()+'_____'+ e.getCause()));
            
        }
        
    }
}