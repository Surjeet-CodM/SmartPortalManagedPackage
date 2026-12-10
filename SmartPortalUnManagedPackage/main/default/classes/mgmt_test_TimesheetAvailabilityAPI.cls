/**
 * @description test class for TimesheetAvailabilityAPI.
 * @createdDate - 17/11/2026
 * @createdBy - Surjeet
 */
@isTest
private class mgmt_test_TimesheetAvailabilityAPI {

    private static Date weekStart() { return Date.today().toStartOfWeek().addDays(7); }
    private static Date weekEnd()   { return weekStart().addDays(6); }

    private class Data {
        Contact emp;
        Project__c project;
        ProjectAssignment__c assignment;
    }

    // ---------------------------------------------------------
    // Test data
    // ---------------------------------------------------------
    private static Data createData(String assignmentStatus) {
        Data d = new Data();

        d.emp = new Contact(LastName = 'Test Employee', Status__c = 'Active');
        insert d.emp;

        d.project = new Project__c(
            Name                 = 'Test Project',
            Country__c           = 'United Kingdom',
            Category__c          = 'Development',
            Payment_Term_Days__c = 30,
            Taxation_Country__c  = 'United Kingdom',
            Billing_Cycle__c     = 'Monthly'
        );
        insert d.project;

        d.assignment = new ProjectAssignment__c(
            Employee__c   = d.emp.Id,
            Project__c    = d.project.Id,
            Start_Date__c = Date.today().addDays(-30),
            End_Date__c   = Date.today().addDays(90),
            Status__c     = assignmentStatus,
            Rate__c       = 50
        );
        insert d.assignment;
        return d;
    }

    private static void useConfig(Boolean future, Boolean weekend, Boolean holiday) {
        TimesheetAvailabilityAPI.testConfigs = new List<Timesheet_Configuration__mdt>{
            new Timesheet_Configuration__mdt(
                DeveloperName            = 'Test_Project',
                MasterLabel              = 'Test Project',
                Daily_Hour_Limit__c      = 8,
                Weekly_Hours_Limit__c    = 40,
                Allow_Future_Dates__c    = future,
                Allow_Weekend_Entries__c = weekend,
                Allow_Holiday_Entries__c = holiday
            )
        };
    }

    // No leaves and no holidays unless a test sets them afterwards
    private static void noLeavesNoHolidays() {
        TimesheetLeaveAndHolidayService.testLeaves         = new List<Leave_Request__c>();
        TimesheetLeaveAndHolidayService.testCountryDetails = new List<Country_Detail__mdt>();
    }

    // ---------------------------------------------------------
    // Calling the endpoint
    // ---------------------------------------------------------
    private static RestResponse callRaw(String rawBody) {
        RestContext.request  = new RestRequest();
        if (rawBody != null) {
            RestContext.request.requestBody = Blob.valueOf(rawBody);
        }
        RestContext.response = new RestResponse();

        Test.startTest();
        TimesheetAvailabilityAPI.checkAvailability();
        Test.stopTest();

        return RestContext.response;
    }

    private static RestResponse callApi(Data d, Date startDate, Date endDate) {
        return callRaw(JSON.serialize(new Map<String, Object>{
            'assignmentId' => String.valueOf(d.assignment.Id),
            'employeeId'   => String.valueOf(d.emp.Id),
            'startDate'    => String.valueOf(startDate),
            'endDate'      => String.valueOf(endDate)
        }));
    }

    private static Map<String, Object> parse(RestResponse res) {
        return (Map<String, Object>) JSON.deserializeUntyped(res.responseBody.toString());
    }

    private static List<Object> daysOf(Map<String, Object> body) {
        return (List<Object>) body.get('allDays');
    }

    private static Decimal num(Object value) {
        return Decimal.valueOf(String.valueOf(value));
    }

    private static Boolean isWeekend(Map<String, Object> day) {
        String name = (String) day.get('entryDay');
        return name == 'Saturday' || name == 'Sunday';
    }

    // ---------------------------------------------------------
    // Bad requests
    // ---------------------------------------------------------
    @isTest
    static void noRequestBody_returns400() {
        RestResponse res = callRaw(null);

        System.assertEquals(400, res.statusCode);
        System.assert(res.responseBody.toString().contains('No Request Body Found'));
    }

    @isTest
    static void emptyJsonObject_returns400() {
        RestResponse res = callRaw('{}');

        System.assertEquals(400, res.statusCode);
        System.assert(res.responseBody.toString().contains('Invalid Data Provided'));
    }

    @isTest
    static void badDateFormat_returns400() {
        Data d = createData('Active');

        RestResponse res = callRaw(JSON.serialize(new Map<String, Object>{
            'assignmentId' => String.valueOf(d.assignment.Id),
            'employeeId'   => String.valueOf(d.emp.Id),
            'startDate'    => 'not-a-date',
            'endDate'      => 'not-a-date'
        }));

        System.assertEquals(400, res.statusCode);
        System.assert(res.responseBody.toString().contains('FORMAT_ERROR'));
    }

    @isTest
    static void invalidId_returns404() {
        Data d = createData('Active');

        RestResponse res = callRaw(JSON.serialize(new Map<String, Object>{
            'assignmentId' => 'not-a-real-id',
            'employeeId'   => String.valueOf(d.emp.Id),
            'startDate'    => String.valueOf(weekStart()),
            'endDate'      => String.valueOf(weekEnd())
        }));

        System.assertEquals(404, res.statusCode);
        System.assert(res.responseBody.toString().contains('No Such Employee or Assignment'));
    }

    @isTest
    static void wrongDataType_isCaughtAndReturns400() {
        Data d = createData('Active');

        RestResponse res = callRaw(JSON.serialize(new Map<String, Object>{
            'assignmentId' => 123,   // a number, so the (String) cast fails
            'employeeId'   => String.valueOf(d.emp.Id),
            'startDate'    => String.valueOf(weekStart()),
            'endDate'      => String.valueOf(weekEnd())
        }));

        System.assertEquals(400, res.statusCode);
        System.assert(res.responseBody.toString().contains('ERROR:::'));
    }

    @isTest
    static void deletedEmployee_returns404() {
        Data d = createData('Active');
        Contact gone = new Contact(LastName = 'Deleted Employee', Status__c = 'Active');
        insert gone;
        Id goneId = gone.Id;
        delete gone;
        d.emp = new Contact(Id = goneId);

        RestResponse res = callApi(d, weekStart(), weekEnd());

        System.assertEquals(404, res.statusCode);
        System.assert(res.responseBody.toString().contains(String.valueOf(goneId)));
    }

    @isTest
    static void notAFullWeek_returns400() {
        Data d = createData('Active');

        RestResponse res = callApi(d, weekStart(), weekStart().addDays(5)); // only 6 days

        System.assertEquals(400, res.statusCode);
        System.assert(res.responseBody.toString().contains('Invalid date range'));
    }

    @isTest
    static void noTimesheetConfiguration_returns404() {
        Data d = createData('Active');
        TimesheetAvailabilityAPI.testConfigs = new List<Timesheet_Configuration__mdt>();

        RestResponse res = callApi(d, weekStart(), weekEnd());

        System.assertEquals(404, res.statusCode);
        System.assert(res.responseBody.toString().contains('No Timesheet Configuration'));
    }

    // ---------------------------------------------------------
    // Successful responses
    // ---------------------------------------------------------
    @isTest
    static void defaultWeek_everyDayIsEditable() {
        Data d = createData('Active');
        useConfig(true, true, true);
        noLeavesNoHolidays();

        RestResponse res = callApi(d, weekStart(), weekEnd());
        Map<String, Object> body = parse(res);

        System.assertEquals(200, res.statusCode);
        System.assertEquals(7, daysOf(body).size());
        System.assertEquals(8, num(body.get('dailyHourLimit')));
        System.assertEquals(40, num(body.get('weeklyStandardHourLimit')));
        System.assertEquals(0, num(body.get('weeklyHoursLogged')));
        System.assertEquals(56, num(body.get('weeklyHoursRemaining')), '7 days x 8 hours');

        for (Object o : daysOf(body)) {
            Map<String, Object> day = (Map<String, Object>) o;
            System.assertEquals(true, day.get('isEditable'));
            System.assertEquals('PROJECT_ACTIVE', day.get('editableReason'));
        }
    }

    @isTest
    static void weekendNotAllowed_weekendDaysLocked() {
        Data d = createData('Active');
        useConfig(true, false, true);
        noLeavesNoHolidays();

        Map<String, Object> body = parse(callApi(d, weekStart(), weekEnd()));

        System.assertEquals(40, num(body.get('weeklyHoursRemaining')), 'Only 5 weekdays count');
        for (Object o : daysOf(body)) {
            Map<String, Object> day = (Map<String, Object>) o;
            if (isWeekend(day)) {
                System.assertEquals(false, day.get('isEditable'));
                System.assertEquals('Weekend Entries are not allowed', day.get('editableReason'));
            } else {
                System.assertEquals(true, day.get('isEditable'));
            }
        }
    }

    @isTest
    static void futureNotAllowed_nextWeekIsLocked() {
        Data d = createData('Active');
        useConfig(false, true, true);
        noLeavesNoHolidays();

        Map<String, Object> body = parse(callApi(d, weekStart(), weekEnd()));

        for (Object o : daysOf(body)) {
            Map<String, Object> day = (Map<String, Object>) o;
            System.assertEquals(false, day.get('isEditable'));
            System.assertEquals('Future Dates are not allowed', day.get('editableReason'));
        }
    }

    @isTest
    static void inactiveAssignment_allDaysLocked() {
        Data d = createData('Inactive');
        useConfig(true, true, true);
        noLeavesNoHolidays();

        Map<String, Object> body = parse(callApi(d, weekStart(), weekEnd()));

        for (Object o : daysOf(body)) {
            Map<String, Object> day = (Map<String, Object>) o;
            System.assertEquals(false, day.get('isEditable'));
            System.assertEquals('Project Assignment is not Active', day.get('editableReason'));
        }
    }

    @isTest
    static void holidayNotAllowed_holidayDayLocked() {
        Data d = createData('Active');
        useConfig(true, true, false);
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>();

        Date holiday = weekStart().addDays(2);
        TimesheetLeaveAndHolidayService.testCountryDetails = new List<Country_Detail__mdt>{
            new Country_Detail__mdt(DeveloperName = 'United_Kingdom', MasterLabel = 'United Kingdom',
                                    ISO_Code__c = 'GB', IsActive__c = true)
        };
        // Two years are supplied so the test also works when the week crosses New Year
        String json = JSON.serialize(new List<Object>{
            new Map<String, Object>{
                'name' => 'Test Holiday', 'holidayName' => 'Test Holiday',
                'holidayDate' => String.valueOf(holiday), 'countryCode' => 'GB'
            }
        });
        TimesheetLeaveAndHolidayService.testHolidays = new List<Country_Bank_Holiday__mdt>{
            new Country_Bank_Holiday__mdt(DeveloperName = 'GB_' + holiday.year(), JSON_Response__c = json),
            new Country_Bank_Holiday__mdt(DeveloperName = 'GB_' + (holiday.year() + 1), JSON_Response__c = '[]')
        };

        Map<String, Object> body = parse(callApi(d, weekStart(), weekEnd()));

        Integer locked = 0;
        for (Object o : daysOf(body)) {
            Map<String, Object> day = (Map<String, Object>) o;
            if (day.get('entryDate') == String.valueOf(holiday)) {
                System.assertEquals(false, day.get('isEditable'));
                System.assertEquals('Holiday Entries are not allowed', day.get('editableReason'));
                locked++;
            }
        }
        System.assertEquals(1, locked, 'Exactly the holiday is locked');
    }

    @isTest
    static void employeeOnLeave_leaveDayLocked() {
        Data d = createData('Active');
        useConfig(true, true, true);
        TimesheetLeaveAndHolidayService.testCountryDetails = new List<Country_Detail__mdt>();

        Date leaveDay = weekStart().addDays(2);
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>{
            new Leave_Request__c(Start_Date__c = leaveDay, End_Date__c = leaveDay, Status__c = 'Approved')
        };

        Map<String, Object> body = parse(callApi(d, weekStart(), weekEnd()));

        Integer locked = 0;
        for (Object o : daysOf(body)) {
            Map<String, Object> day = (Map<String, Object>) o;
            if (day.get('entryDate') == String.valueOf(leaveDay)) {
                System.assertEquals(false, day.get('isEditable'));
                System.assertEquals('Employee is on Leave', day.get('editableReason'));
                locked++;
            }
        }
        System.assertEquals(1, locked, 'Exactly the leave day is locked');
    }
}