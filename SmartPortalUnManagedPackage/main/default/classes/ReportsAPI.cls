/**
 * @description REST API endpoint for My Report
 * @createdDate - 18/09/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@RestResource(urlMapping = '/ReportsAPI/*')
global with sharing class ReportsAPI {
    
    class responseData {
        List<RatingCard> RatingsAiType = new List<RatingCard>();
        List<RatingCard> RatingsManagerType = new List<RatingCard>();
        timesheetCard timesheetCard= new timesheetCard();
        rejectedCard rejectedCard= new rejectedCard();
        pendingCard pendingCard= new pendingCard();
        onTimeSummaryCard onTimeSummaryCard= new onTimeSummaryCard();
        loggedHoursCard loggedHoursCard= new loggedHoursCard();
        contractExpiryCard contractExpiryCard= new contractExpiryCard();
        contractCard contractCard= new contractCard();
        attendancePresentCard attendancePresentCard= new attendancePresentCard();
    }
    
    class RatingCard{
        String Quarter;
        String timePeriod;
        String Rating;
        String Message;
    }
    
    class timesheetCard{
        Integer submittedTimesheets;
        Integer dueTimesheets;
        Integer approvedTimesheets;
    }
    class rejectedCard{
        Integer rejectedTimesheets;
        Integer rejectedLeaveRequests;
    }
    class pendingCard{
        Integer pendingTimesheets;
        Integer pendingLeaveRequests;
    }
    class onTimeSummaryCard{
        Integer timesCheckedIn;
        Integer timesCheckedInOnTime;
        Integer noOfDaysThisQuarter;
    }
    class loggedHoursCard{
        Integer hoursContractedPerWeek;
        Integer hoursRequiredPerDay;
        Integer totalLoggedHoursThisQuarter;
    }
    class contractExpiryCard{
        Integer daysToNextContractExpiry;
        String nextExpiringContract;
        String nextExpiringContractEndDate;
    }
    class contractCard{
        Integer assignedContracts;
        Integer activeContracts;
    }
    class attendancePresentCard{
        Integer workingDaysThisQuarter;
        Integer presentDaysThisQuarter;
        Integer absentDaysThisQuarter;
        Integer leaveDaysThisQuarter;
    }
    
    class requestData {
        String employeeId;
        String annualYear;
        String quarter;
    }
    
    
    @HttpPost
    global static void getMyReport() {
        Integer statusCode = 200;
        Integer errorCode = 400;
        
        try {
            requestData req = (requestData)JSON.deserialize(RestContext.request.requestBody.toString(), requestData.class);
            responseData res = new responseData();
            
            if (!String.isBlank(req.employeeId)) {
                List<Contact> employees = [SELECT Id, Name FROM Contact WHERE Id = :req.employeeId LIMIT 1];
                if (!employees.isEmpty()) {
                    // Generate the report data for the found employee
                    Review_Cycle_Setting__mdt quarterDetails = Review_Cycle_Setting__mdt.getInstance(req.quarter);
                    if (quarterDetails != null) {
                        
                        Integer year = Integer.valueOf(req.annualYear);
                        Integer endDay = Integer.valueOf(quarterDetails.Quarter_End_Day__c);
                        Integer endMonth = Integer.valueOf(quarterDetails.Quarter_End_Month__c);
                        Integer startDay = Integer.valueOf(quarterDetails.Quarter_Start_Day__c);
                        Integer startMonth = Integer.valueOf(quarterDetails.Quarter_Start_Month__c);
                        
                        Date quarterStartDate = Date.newInstance(year, startMonth, startDay);
                        Date quarterEndDate = Date.newInstance(year, endMonth, endDay);
                        
                        // res.onTimeSummaryCard.noOfDaysThisQuarter = Integer.valueOf(quarterDetails.Quarter_Start_Month__c);
                        // mapTimesheets(req, res,Datetime.newInstance(quarterStartDate, Time.newInstance(0,0,0,0)),Datetime.newInstance(quarterEndDate, Time.newInstance(0,0,0,0)));
                        mapTimesheets(req, res,quarterStartDate,quarterEndDate);
                        mapRatings(req, res);
                        mapContractExpiry(req, res);
                        mapContracts(req, res);
                        mapPendingRejectedCards(req, res);
                        
                        generateResponse(res, statusCode);
                    }else {
                        generateResponse('Quarter metadata details not found', errorCode);
                        return;
                    }
                }else {
                    generateResponse('Employee not found.', errorCode);
                    return;
                }
            }else {
                generateResponse('Employee record ID is required.', errorCode);
                return;
            }
        } catch(Exception e) {
            generateResponse(e.getMessage() + '___' + e.getStackTraceString(), errorCode);
        }
    }
    
    public static void generateResponse(Object messageObj, Integer statusCode) {
        RestContext.response.statusCode = statusCode;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(messageObj));
    }
    // public static void mapTimesheets(requestData req, responseData res,Datetime startDate, Datetime endDate){
        public static void mapTimesheets(requestData req, responseData res,Date startDate, Date endDate){
            String employeeId = req.employeeId;
            List<Timesheet__c> submittedSheets = [SELECT Id FROM Timesheet__c WHERE Employee__c = :employeeId AND Status__c != 'Draft' AND Week_End_Date__c  >= :startDate AND Week_End_Date__c  <:endDate ];
            List<Timesheet__c> approvedSheets = [SELECT Id FROM Timesheet__c WHERE Employee__c = :employeeId AND Status__c = 'Approved' AND Week_End_Date__c  >= :startDate AND Week_End_Date__c  <:endDate ];
            if (!submittedSheets.isEmpty()) {
                res.timesheetCard.submittedTimesheets = submittedSheets.size();
            }else {
                res.timesheetCard.submittedTimesheets = 0;
            }
            if (!approvedSheets.isEmpty()) {
                res.timesheetCard.approvedTimesheets = approvedSheets.size();
            }else {
                res.timesheetCard.approvedTimesheets = 0;
            }
        }
        public static void mapRatings(requestData req, responseData res){
            String employeeId = req.employeeId;
            String cycleKey = req.quarter+'_'+req.annualYear;
            List<Quarterly_Review_Form__c> managerRatingForms = [SELECT Id,Manager_Overall_Rating__c,Review_Cycle__c  FROM Quarterly_Review_Form__c     
                                                            WHERE Reviewee__c = :employeeId 
                                                            AND Review_Cycle__c = :cycleKey
                                                            LIMIT 1];
            List<Quarterly_AI_Review__c> RatingsAiType= [SELECT Id ,AI_Review_Year__c,AI_Review_Quarter__c,Review_Period__c,AI_Response_JSON__c FROM Quarterly_AI_Review__c 
                                                            WHERE Employee__c  = :employeeId 
                                                            AND AI_Review_Quarter__c = :req.quarter  
                                                            AND AI_Review_Year__c = :req.annualYear
                                                            LIMIT 1];
            
            if (!managerRatingForms.isEmpty()) {
                ratingCard ratingCard = new ratingCard();
                ratingCard.Quarter = String.valueOf(managerRatingForms[0].Review_Cycle__c);
                ratingCard.Rating = String.valueOf(managerRatingForms[0].Manager_Overall_Rating__c);
                ratingCard.timePeriod = String.valueOf(managerRatingForms[0].Review_Cycle__c);
                ratingCard.Message = 'Ratings Found';
                res.RatingsManagerType.add(ratingCard);
            }else {
                ratingCard noRatingCard= new ratingCard();
                noRatingCard.Message = 'No Manager Rating Found For This Quarter';
                res.RatingsManagerType.add(noRatingCard);
            }
            if (!RatingsAiType.isEmpty()) {
                ratingCard ratingCard = new ratingCard();
                ratingCard.Quarter = String.valueOf(RatingsAiType[0].AI_Review_Quarter__c);
                // ratingCard.Rating = String.valueOf(RatingsAiType[0].AI_Response_JSON__c);
                ratingCard.Rating = RatingsAiType[0].AI_Response_JSON__c;
                ratingCard.timePeriod = String.valueOf(RatingsAiType[0].Review_Period__c);
                ratingCard.Message = 'Ratings Found';
                res.RatingsAiType.add(ratingCard);
            }else {
                ratingCard noRatingCard= new ratingCard();
                noRatingCard.Message = 'No AI Rating Found For This Quarter';
                res.RatingsAiType.add(noRatingCard);
            }
        }
        public static void mapContracts(requestData req, responseData res){
            String employeeId = req.employeeId;
            List<ProjectAssignment__c> assignedContracts = [SELECT Id FROM ProjectAssignment__c WHERE Employee__c = :employeeId];
            List<ProjectAssignment__c> activeContracts = [SELECT Id FROM ProjectAssignment__c WHERE Employee__c = :employeeId AND Status__c = 'Active'];
            if(!assignedContracts.isEmpty()) {
                res.contractCard.assignedContracts = assignedContracts.size();
            }else {
                res.contractCard.assignedContracts = 0;
            }
            if(!activeContracts.isEmpty()) {
                res.contractCard.activeContracts = activeContracts.size();
            }else {
                res.contractCard.activeContracts = 0;
            }
        }
        public static void mapContractExpiry(requestData req, responseData res){
            String employeeId = req.employeeId;
            List<ProjectAssignment__c> expiringContract = [SELECT Id,Name,Project__r.Name,End_Date__c FROM ProjectAssignment__c WHERE Employee__c = :employeeId AND Status__c ='Active' AND End_Date__c > TODAY ORDER BY End_Date__c ASC LIMIT 1];
            if(!expiringContract.isEmpty()) {
                res.contractExpiryCard.nextExpiringContract = expiringContract[0].Name + '-' + expiringContract[0].Project__r.Name;
                res.contractExpiryCard.nextExpiringContractEndDate = String.valueOf(expiringContract[0].End_Date__c);
                res.contractExpiryCard.daysToNextContractExpiry = Integer.valueOf(Date.today().daysBetween(expiringContract[0].End_Date__c));
            }else {
                res.contractExpiryCard.nextExpiringContract = 'No active contract found.';
                res.contractExpiryCard.nextExpiringContractEndDate = 'N/A';
                res.contractExpiryCard.daysToNextContractExpiry = 0;
            }
        }
        public static void mapPendingRejectedCards(requestData req, responseData res){
            String employeeId = req.employeeId;
            Integer currentYear;
            if(!String.isBlank(req.annualYear)) {
                currentYear = Integer.valueOf(req.annualYear);
            }else {
                currentYear = Date.today().year();
            }
            List<Timesheet__c> pendingTimesheets = [SELECT Id FROM Timesheet__c WHERE Employee__c = :employeeId AND Status__c = 'Pending' AND CALENDAR_YEAR(CreatedDate) = :currentYear];
            List<Timesheet__c> rejectedTimesheets = [SELECT Id FROM Timesheet__c WHERE Employee__c = :employeeId AND Status__c = 'Rejected' AND CALENDAR_YEAR(CreatedDate) = :currentYear];
            List<Leave_Request__c> pendingLeaveRequests = [SELECT Id FROM Leave_Request__c WHERE Employee__c = :employeeId AND Status__c = 'Pending' AND CALENDAR_YEAR(CreatedDate) = :currentYear];
            List<Leave_Request__c> rejectedLeaveRequests = [SELECT Id FROM Leave_Request__c WHERE Employee__c = :employeeId AND Status__c = 'Rejected' AND CALENDAR_YEAR(CreatedDate) = :currentYear];
            if(!pendingTimesheets.isEmpty()) {
                res.pendingCard.pendingTimesheets = pendingTimesheets.size();
            }else {
                res.pendingCard.pendingTimesheets = 0;
            }
            if(!pendingLeaveRequests.isEmpty()) {
                res.pendingCard.pendingLeaveRequests = pendingLeaveRequests.size();
            }else {
                res.pendingCard.pendingLeaveRequests = 0;
            }
            if(!rejectedTimesheets.isEmpty()) {
                res.rejectedCard.rejectedTimesheets = rejectedTimesheets.size();
            }else {
                res.rejectedCard.rejectedTimesheets = 0;
            }
            if(!rejectedLeaveRequests.isEmpty()) {
                res.rejectedCard.rejectedLeaveRequests = rejectedLeaveRequests.size();
            }else {
                res.rejectedCard.rejectedLeaveRequests = 0;
            }
        }
    }