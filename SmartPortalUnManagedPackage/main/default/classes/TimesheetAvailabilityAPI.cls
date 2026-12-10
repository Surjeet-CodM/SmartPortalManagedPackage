/**
 * @description REST API endpoint send contracts details.
 * @createdDate - 03/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@RestResource(urlMapping = '/TimesheetAvailabilityAPI/*')
global class TimesheetAvailabilityAPI {
    @TestVisible private static List<Timesheet_Configuration__mdt> testConfigs;
    
    class singleDayStatus{
        Date entryDate;
        String entryDay;
        Boolean isEditable;
        String editableReason;
        Decimal hoursLogged;
        Decimal hoursRemaining;
        Decimal breakMinutes;/////////
    }
    class availabilityResponse{
        
        Boolean allowedWeekendEntries;
        Boolean allowedFutureEntries;
        Boolean allowedHolidayEntries;
        Date weekDate_Start;
        Date weekDate_End ;
        Decimal dailyHourLimit;
        Decimal weeklyStandardHourLimit;
        Decimal weeklyHoursLogged;
        Decimal weeklyHoursRemaining;
        List<singleDayStatus> allDays = new List<singleDayStatus>();
    }
    
    @HttpPost
    global static void checkAvailability() {
        
        try {
            
            /**
             * @description return if request body is not a valid JSON
             */
            if(RestContext.request.requestBody == null || String.isBlank(RestContext.request.requestBody.toString())){
                RestContext.response.statusCode = 400;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('No Request Body Found'));
                return;
            }
            
            
            Map<String,Object> ReqMap = (Map<String,Object>) JSON.deserializeUntyped(RestContext.request.requestBody.toString());
            /**
             * @description return if Map is null or has empty values
             */
            if (ReqMap == null || ReqMap.values().isEmpty() ) {
                
                RestContext.response.statusCode = 400;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('Invalid Data Provided in Request Body'));
                return;
            }
            
            
            String assignmentId = (String) ReqMap.get('assignmentId');
            String employeeId = (String) ReqMap.get('employeeId');
            Date startDate,endDate;
            try {
                startDate = Date.valueOf((String) ReqMap.get('startDate'));
                endDate = Date.valueOf((String) ReqMap.get('endDate'));
            } catch (Exception e) {
                RestContext.response.statusCode = 400;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('FORMAT_ERROR:::' + e.getMessage()));
                return;
            }
            
            
            List<ProjectAssignment__c> currentAssignment = [SELECT Id, Name, Status__c, Project__r.Name,Project__r.Country__c FROM ProjectAssignment__c WHERE Id = :assignmentId AND Employee__c = :employeeId LIMIT 1];
            List<Contact> Emp = [SELECT Id, Name FROM Contact WHERE Id = :employeeId LIMIT 1];
            
            /**
             * @description return if incorrect employee Id or Assignment Id provided
             */
            if(Emp.isEmpty() ||  currentAssignment.isEmpty()) {
                
                RestContext.response.statusCode = 404;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('No Such Employee or Assignment With Record Id : ' + (Emp.isEmpty() ? employeeId : assignmentId)));
                return;
            }
            
            
            /**
             * @description return if start date and end date are not in the same week (Monday to Sunday)
             */
            if(startDate != endDate.toStartOfWeek() || endDate != startDate.toStartOfWeek().addDays(6)){
                
                RestContext.response.statusCode = 400;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('Invalid date range. Timesheet week must be from a Monday to next Sunday.'));
                return;
            }
            
            
            List<Timesheet__c> allTimesheets = [SELECT Id, Name, Week_Start_Date__c, Week_End_Date__c, Weekly_Working_Hours__c,Assignment__r.Project__r.Name,
                                                (SELECT Id, Entry_Date__c, Daily_Working_Hours__c,Break_Minutes__c FROM Timesheet_entries__r)   
                                                FROM Timesheet__c WHERE Employee__c = :employeeId AND Week_Start_Date__c = :startDate AND Week_End_Date__c = :endDate];
            
            String devName = (currentAssignment[0].Project__r.Name).replaceAll(' ', '_');
            List<Timesheet_Configuration__mdt> TimesheetConfigs = testConfigs != null ? testConfigs : [SELECT MasterLabel,DeveloperName,Daily_Hour_Limit__c,Weekly_Hours_Limit__c,Allow_Future_Dates__c,Allow_Weekend_Entries__c,Allow_Holiday_Entries__c 
                                    FROM Timesheet_Configuration__mdt 
                                    WHERE DeveloperName = :devName LIMIT 1];
            
            /**
             * @description return if request body is not a valid JSON
             */
            if(TimesheetConfigs.isEmpty()) {
                // need to change and create proper response
                RestContext.response.statusCode = 404;
                Restcontext.response.responseBody = Blob.valueOf(JSON.serialize('No Timesheet Configuration Found for the Given Project'));
                return;
            }
            
            Set<Date> LeaveDates = TimesheetLeaveAndHolidayService.getEmployeeLeaves(employeeId, startDate, endDate, null);
            Map<Date,String> holidays = TimesheetLeaveAndHolidayService.getProjectHolidaysMap(currentAssignment[0].Project__r.Country__c, startDate, endDate, null);
            Set<Date> holidayDates = holidays == null? null : holidays.keySet();
            
            
            availabilityResponse Res = new availabilityResponse();
            Res.weekDate_Start = startDate;
            Res.weekDate_End = endDate;
            Res.weeklyHoursLogged = 0;
            Res.weeklyHoursRemaining = 0;
            Res.allowedWeekendEntries = TimesheetConfigs[0].Allow_Weekend_Entries__c;
            Res.allowedFutureEntries = TimesheetConfigs[0].Allow_Future_Dates__c;
            Res.allowedHolidayEntries = TimesheetConfigs[0].Allow_Holiday_Entries__c;
            Res.dailyHourLimit = TimesheetConfigs[0].Daily_Hour_Limit__c;
            Res.weeklyStandardHourLimit = TimesheetConfigs[0].Weekly_Hours_Limit__c;
            
            
            for(Date d = startDate; d<=endDate; d = d.addDays(1)){
                
                DateTime dt = DateTime.newInstance(d, Time.newInstance(0, 0, 0, 0));
                singleDayStatus dayStatus = new singleDayStatus();
                
                
                dayStatus.entryDate = d;
                dayStatus.entryDay = dt.format('EEEE');
                dayStatus.hoursLogged = 0;
                dayStatus.hoursRemaining = TimesheetConfigs[0].Daily_Hour_Limit__c;
                dayStatus.breakMinutes = 0;//////
                
                if(currentAssignment[0].Status__c == 'Inactive'){
                    dayStatus.isEditable = false;
                    dayStatus.editableReason = 'Project Assignment is not Active';
                }else if(TimesheetConfigs[0].Allow_Future_Dates__c == false && d > Date.today()){
                    dayStatus.isEditable = false;
                    dayStatus.editableReason = 'Future Dates are not allowed';
                }else if(TimesheetConfigs[0].Allow_Weekend_Entries__c == false && (dayStatus.entryDay == 'Saturday' || dayStatus.entryDay == 'Sunday')){
                    dayStatus.isEditable = false;
                    dayStatus.editableReason = 'Weekend Entries are not allowed';
                }else if(TimesheetConfigs[0].Allow_Holiday_Entries__c == false && holidayDates != null && holidayDates.contains(d)){
                    dayStatus.isEditable = false;
                    dayStatus.editableReason = 'Holiday Entries are not allowed';
                }else if(LeaveDates != null && LeaveDates.contains(d)){
                    dayStatus.isEditable = false;
                    dayStatus.editableReason = 'Employee is on Leave';
                }else{
                    dayStatus.isEditable = true;
                    dayStatus.editableReason = 'PROJECT_ACTIVE';
                }
                
                
                if (!allTimesheets.isEmpty()) {
                    for(Timesheet__c eachSheet : allTimesheets){
                        for(Timesheet_Entry__c eachEntry : eachSheet.Timesheet_entries__r){
                            if(eachEntry.Entry_Date__c == d){
                                
                                dayStatus.breakMinutes += eachEntry.Break_Minutes__c;////////
                                dayStatus.hoursLogged += eachEntry.Daily_Working_Hours__c;
                                dayStatus.hoursRemaining = TimesheetConfigs[0].Daily_Hour_Limit__c - dayStatus.hoursLogged;
                            }
                        }
                    }
                }
                
                
                if(Res.allowedWeekendEntries == false && dayStatus.entryDay != 'Saturday' && dayStatus.entryDay != 'Sunday') {
                    Res.weeklyHoursRemaining += dayStatus.hoursRemaining;
                } else if(Res.allowedWeekendEntries == true){
                    Res.weeklyHoursRemaining += dayStatus.hoursRemaining;
                }
                
                Res.weeklyHoursLogged += dayStatus.hoursLogged;
                Res.allDays.add(dayStatus);
            }
            
            
            
            RestContext.response.statusCode = 200;
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize(Res));
        } catch (Exception e) {
            
            RestContext.response.statusCode = 400;
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize('ERROR:::' + e.getMessage() +' :::: ' + e.getStackTraceString()));
        }
    }
}