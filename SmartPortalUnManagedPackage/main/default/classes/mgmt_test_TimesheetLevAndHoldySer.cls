/**
 * @description test class for TimesheetLeaveAndHolidayService.
 * @createdDate - 16/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@isTest
private class mgmt_test_TimesheetLevAndHoldySer {

    // A week in June 2026 (Mon 8 June to Sun 14 June)
    private static final Date WEEK_START = Date.newInstance(2026, 6, 8);
    private static final Date WEEK_END   = Date.newInstance(2026, 6, 14);

    // Not used for any lookup, the leaves come from testLeaves
    private static final String EMP = 'dummy-employee-id';

    // ---------------------------------------------------------
    // Helper for leaves (in memory, nothing is inserted)
    // ---------------------------------------------------------
    private static Leave_Request__c leave(Date startDate, Date endDate) {
        return new Leave_Request__c(
            Start_Date__c = startDate,
            End_Date__c   = endDate,
            Status__c     = 'Approved'
        );
    }

    // ---------------------------------------------------------
    // Helpers for holidays
    // ---------------------------------------------------------
    // One active country, ISO code GB
    private static void setUpCountry() {
        TimesheetLeaveAndHolidayService.testCountryDetails = new List<Country_Detail__mdt>{
            new Country_Detail__mdt(
                DeveloperName = 'United_Kingdom',
                MasterLabel   = 'United Kingdom',
                ISO_Code__c   = 'GB',
                IsActive__c   = true
            )
        };
    }

    // Builds the JSON the class expects: a list of holidays
    private static String holidayJson(Map<Date, String> holidays) {
        List<Object> items = new List<Object>();
        for (Date d : holidays.keySet()) {
            items.add(new Map<String, Object>{
                'name'        => holidays.get(d),
                'holidayName' => holidays.get(d),
                'holidayDate' => String.valueOf(d),
                'countryCode' => 'GB'
            });
        }
        return JSON.serialize(items);
    }

    private static Country_Bank_Holiday__mdt holidayRecord(String devName, Map<Date, String> holidays) {
        return new Country_Bank_Holiday__mdt(
            DeveloperName    = devName,
            JSON_Response__c = holidayJson(holidays)
        );
    }

    // GB_2026 with one holiday inside WEEK, one in the next week, one far away
    private static void setUpJuneHolidays() {
        setUpCountry();
        TimesheetLeaveAndHolidayService.testHolidays = new List<Country_Bank_Holiday__mdt>{
            holidayRecord('GB_2026', new Map<Date, String>{
                Date.newInstance(2026, 6, 10) => 'This Week Holiday',
                Date.newInstance(2026, 6, 17) => 'Next Week Holiday',
                Date.newInstance(2026, 12, 25) => 'Far Away Holiday'
            })
        };
    }

    // ---------------------------------------------------------
    // getEmployeeLeaves
    // ---------------------------------------------------------
    @isTest
    static void leaves_noApprovedLeave_returnsNull() {
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>();

        Set<Date> result = TimesheetLeaveAndHolidayService.getEmployeeLeaves(EMP, WEEK_START, WEEK_END, null);

        System.assertEquals(null, result, 'No approved leave means null');
    }

    @isTest
    static void leaves_nullStatus_returnsOnlyDaysInThisWeek() {
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>{
            leave(WEEK_START.addDays(1), WEEK_START.addDays(2)),    // inside the week
            leave(WEEK_START.addDays(20), WEEK_START.addDays(21))   // outside the week
        };

        Set<Date> result = TimesheetLeaveAndHolidayService.getEmployeeLeaves(EMP, WEEK_START, WEEK_END, null);

        System.assertEquals(2, result.size());
        System.assert(result.contains(WEEK_START.addDays(1)));
        System.assert(result.contains(WEEK_START.addDays(2)));
        System.assert(!result.contains(WEEK_START.addDays(20)), 'Leave outside the week is removed');
    }

    @isTest
    static void leaves_draftStatus_behavesLikeNullStatus() {
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>{
            leave(WEEK_START.addDays(3), WEEK_START.addDays(3))
        };

        Set<Date> result = TimesheetLeaveAndHolidayService.getEmployeeLeaves(EMP, WEEK_START, WEEK_END, 'Draft');

        System.assertEquals(1, result.size());
        System.assert(result.contains(WEEK_START.addDays(3)));
    }

    @isTest
    static void leaves_draftStatus_noLeaveInThisWeek_returnsNull() {
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>{
            leave(WEEK_START.addDays(14), WEEK_START.addDays(15))   // two weeks later
        };

        Set<Date> result = TimesheetLeaveAndHolidayService.getEmployeeLeaves(EMP, WEEK_START, WEEK_END, 'Draft');

        System.assertEquals(null, result, 'Nothing in this week means null');
    }

    @isTest
    static void leaves_submittedStatus_looksAtNextWeek() {
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>{
            leave(WEEK_START.addDays(1), WEEK_START.addDays(1)),    // this week, ignored
            leave(WEEK_START.addDays(8), WEEK_START.addDays(9))     // next week, returned
        };

        Set<Date> result = TimesheetLeaveAndHolidayService.getEmployeeLeaves(EMP, WEEK_START, WEEK_END, 'Submitted');

        System.assertEquals(2, result.size());
        System.assert(result.contains(WEEK_START.addDays(8)));
        System.assert(result.contains(WEEK_START.addDays(9)));
        System.assert(!result.contains(WEEK_START.addDays(1)), 'This week is not used for a submitted timesheet');
    }

    @isTest
    static void leaves_submittedStatus_noLeaveNextWeek_returnsNull() {
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>{
            leave(WEEK_START.addDays(1), WEEK_START.addDays(2))     // this week only
        };

        Set<Date> result = TimesheetLeaveAndHolidayService.getEmployeeLeaves(EMP, WEEK_START, WEEK_END, 'Submitted');

        System.assertEquals(null, result);
    }

    @isTest
    static void leaves_nullEndDate_usesEndOfWeek() {
        // 10 June is a Wednesday, so it is inside its own week whatever the week start is
        Date wednesday = Date.newInstance(2026, 6, 10);
        TimesheetLeaveAndHolidayService.testLeaves = new List<Leave_Request__c>{
            leave(wednesday, wednesday)
        };

        Set<Date> result = TimesheetLeaveAndHolidayService.getEmployeeLeaves(EMP, wednesday, null, null);

        System.assertEquals(1, result.size());
        System.assert(result.contains(wednesday));
    }

    // ---------------------------------------------------------
    // getProjectHolidaysMap: bad input
    // ---------------------------------------------------------
    @isTest
    static void holidays_nullCountry_returnsNull() {
        System.assertEquals(null,
            TimesheetLeaveAndHolidayService.getProjectHolidaysMap(null, WEEK_START, WEEK_END, null));
    }

    @isTest
    static void holidays_blankCountry_returnsNull() {
        System.assertEquals(null,
            TimesheetLeaveAndHolidayService.getProjectHolidaysMap('   ', WEEK_START, WEEK_END, null));
    }

    @isTest
    static void holidays_unknownCountry_returnsNull() {
        TimesheetLeaveAndHolidayService.testCountryDetails = new List<Country_Detail__mdt>();

        System.assertEquals(null,
            TimesheetLeaveAndHolidayService.getProjectHolidaysMap('Atlantis', WEEK_START, WEEK_END, null));
    }

    @isTest
    static void holidays_noHolidayData_returnsNull() {
        setUpCountry();
        TimesheetLeaveAndHolidayService.testHolidays = new List<Country_Bank_Holiday__mdt>();

        System.assertEquals(null,
            TimesheetLeaveAndHolidayService.getProjectHolidaysMap('United Kingdom', WEEK_START, WEEK_END, null));
    }

    // ---------------------------------------------------------
    // getProjectHolidaysMap: single year
    // ---------------------------------------------------------
    @isTest
    static void holidays_nullStatus_returnsOnlyHolidaysInThisWeek() {
        setUpJuneHolidays();

        Map<Date, String> result = TimesheetLeaveAndHolidayService.getProjectHolidaysMap(
            'United Kingdom', WEEK_START, WEEK_END, null);

        System.assertEquals(1, result.size());
        System.assertEquals('This Week Holiday', result.get(Date.newInstance(2026, 6, 10)));
    }

    @isTest
    static void holidays_draftStatus_returnsOnlyHolidaysInThisWeek() {
        setUpJuneHolidays();

        Map<Date, String> result = TimesheetLeaveAndHolidayService.getProjectHolidaysMap(
            'United Kingdom', WEEK_START, WEEK_END, 'Draft');

        System.assertEquals(1, result.size());
        System.assert(result.containsKey(Date.newInstance(2026, 6, 10)));
    }

    @isTest
    static void holidays_submittedStatus_returnsNextWeekHolidays() {
        setUpJuneHolidays();

        Map<Date, String> result = TimesheetLeaveAndHolidayService.getProjectHolidaysMap(
            'United Kingdom', WEEK_START, WEEK_END, 'Submitted');

        System.assertEquals(1, result.size());
        System.assertEquals('Next Week Holiday', result.get(Date.newInstance(2026, 6, 17)));
    }

    @isTest
    static void holidays_noHolidayInRange_returnsNull() {
        setUpCountry();
        TimesheetLeaveAndHolidayService.testHolidays = new List<Country_Bank_Holiday__mdt>{
            holidayRecord('GB_2026', new Map<Date, String>{
                Date.newInstance(2026, 12, 25) => 'Far Away Holiday'
            })
        };

        System.assertEquals(null,
            TimesheetLeaveAndHolidayService.getProjectHolidaysMap('United Kingdom', WEEK_START, WEEK_END, null));
    }

    @isTest
    static void holidays_nullEndDate_usesEndOfWeek() {
        setUpCountry();
        // 10 June is a Wednesday, so it is inside its own week whatever the week start is
        Date wednesday = Date.newInstance(2026, 6, 10);
        TimesheetLeaveAndHolidayService.testHolidays = new List<Country_Bank_Holiday__mdt>{
            holidayRecord('GB_2026', new Map<Date, String>{ wednesday => 'Midweek Holiday' })
        };

        Map<Date, String> result = TimesheetLeaveAndHolidayService.getProjectHolidaysMap(
            'United Kingdom', wednesday, null, null);

        System.assertEquals(1, result.size());
        System.assertEquals('Midweek Holiday', result.get(wednesday));
    }

    // ---------------------------------------------------------
    // getProjectHolidaysMap: week that crosses two years
    // ---------------------------------------------------------
    @isTest
    static void holidays_weekCrossesNewYear_readsBothYears() {
        setUpCountry();
        TimesheetLeaveAndHolidayService.testHolidays = new List<Country_Bank_Holiday__mdt>{
            holidayRecord('GB_2026', new Map<Date, String>{
                Date.newInstance(2026, 12, 29) => 'Late December Holiday'
            }),
            holidayRecord('GB_2027', new Map<Date, String>{
                Date.newInstance(2027, 1, 1) => 'New Year Holiday'
            })
        };

        Map<Date, String> result = TimesheetLeaveAndHolidayService.getProjectHolidaysMap(
            'United Kingdom', Date.newInstance(2026, 12, 28), Date.newInstance(2027, 1, 3), null);

        System.assertEquals(2, result.size());
        System.assertEquals('Late December Holiday', result.get(Date.newInstance(2026, 12, 29)));
        System.assertEquals('New Year Holiday', result.get(Date.newInstance(2027, 1, 1)));
    }

    @isTest
    static void holidays_weekCrossesNewYear_oneYearMissing_returnsNull() {
        setUpCountry();
        // Only 2026 data exists, 2027 is missing
        TimesheetLeaveAndHolidayService.testHolidays = new List<Country_Bank_Holiday__mdt>{
            holidayRecord('GB_2026', new Map<Date, String>{
                Date.newInstance(2026, 12, 29) => 'Late December Holiday'
            })
        };

        System.assertEquals(null, TimesheetLeaveAndHolidayService.getProjectHolidaysMap(
            'United Kingdom', Date.newInstance(2026, 12, 28), Date.newInstance(2027, 1, 3), null));
    }
}