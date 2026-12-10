/**
* @description       : Test class for ReviewCycleResolver.
* @createdDate       : 11/11/2026
* @createdBy         : Surjeet
* @LastModifiedDate  : 
* @LastModifiedBy    : 
*/
@IsTest
private class mgmt_test_ReviewCycleResolver {

    /**
    * @description : Counts how many Review_Cycle_Setting__mdt records in the org
    *                are fully configured (same rule as ReviewCycleResolver.isConfigured).
    *                Used to work out how many cycles the resolver should return.
    */
    private static Integer countConfigured() {
        Integer cnt = 0;
        for (Review_Cycle_Setting__mdt b : Review_Cycle_Setting__mdt.getAll().values()) {
            if (b.Active__c == true
                && b.Quarter_Start_Day__c != null && b.Quarter_Start_Month__c != null
                && b.Quarter_End_Day__c != null && b.Quarter_End_Month__c != null
                && b.Review_Forms_Month__c != null
                && b.Review_Forms_Submission_Start_Day__c != null
                && b.Review_Forms_Submission_Last_Day__c != null
                && b.Review_Forms_Submission_Rating_Last_Day__c != null) {
                cnt++;
            }
        }
        return cnt;
    }

    /**
    * @description : Builds a ReviewCycle with only Form_Open_Date set,
    *                used to test compareTo without needing metadata.
    */
    private static ReviewCycleResolver.ReviewCycle makeCycle(Date formOpen) {
        ReviewCycleResolver.ReviewCycle rc = new ReviewCycleResolver.ReviewCycle();
        rc.Form_Open_Date = formOpen;
        return rc;
    }

    /**
    * @description : resolveAll() with no argument should behave exactly
    *                like resolveAll(Date.today()).
    */
    @isTest
    static void testResolveAllNoArgMatchesToday() {
        Test.startTest();
        List<ReviewCycleResolver.ReviewCycle> noArg = ReviewCycleResolver.resolveAll();
        List<ReviewCycleResolver.ReviewCycle> withToday = ReviewCycleResolver.resolveAll(Date.today());
        Test.stopTest();

        Assert.isNotNull(noArg, 'Result should never be null.');
        Assert.areEqual(withToday.size(), noArg.size(),
                        'No-arg overload should return the same number of cycles as resolveAll(today).');
        for (Integer i = 0; i < noArg.size(); i++) {
            Assert.areEqual(withToday[i].DeveloperName, noArg[i].DeveloperName,
                            'Cycle order and names should match at index ' + i);
        }
    }

    /**
    * @description : Each configured setting produces two cycles
    *                (previous year and current year).
    */
    @isTest
    static void testCycleCountIsTwoPerConfiguredSetting() {
        Test.startTest();
        List<ReviewCycleResolver.ReviewCycle> result = ReviewCycleResolver.resolveAll(Date.newInstance(2026, 11, 11));
        Test.stopTest();

        Assert.areEqual(countConfigured() * 2, result.size(),
                        'Expected 2 cycles (year-1 and year) per configured setting.');
    }

    /**
    * @description : DeveloperName and MasterLabel should carry the fiscal-year
    *                suffix, and only year-1 and year should appear.
    */
    @isTest
    static void testNamesCarryFiscalYearSuffix() {
        Date today = Date.newInstance(2025, 6, 15);

        Test.startTest();
        List<ReviewCycleResolver.ReviewCycle> result = ReviewCycleResolver.resolveAll(today);
        Test.stopTest();

        for (ReviewCycleResolver.ReviewCycle rc : result) {
            Boolean hasValidYear = rc.DeveloperName.endsWith('_2024') || rc.DeveloperName.endsWith('_2025');
            Assert.isTrue(hasValidYear, 'Unexpected year suffix on DeveloperName: ' + rc.DeveloperName);
            Assert.isTrue(rc.MasterLabel.endsWith(' 2024') || rc.MasterLabel.endsWith(' 2025'),
                          'Unexpected year suffix on MasterLabel: ' + rc.MasterLabel);
        }
    }

    /**
    * @description : Results must be sorted newest Form_Open_Date first.
    */
    @isTest
    static void testResultsSortedNewestFirst() {
        Test.startTest();
        List<ReviewCycleResolver.ReviewCycle> result = ReviewCycleResolver.resolveAll(Date.newInstance(2026, 11, 11));
        Test.stopTest();

        for (Integer i = 0; i < result.size() - 1; i++) {
            Assert.isTrue(result[i].Form_Open_Date >= result[i + 1].Form_Open_Date,
                          'Cycle at index ' + i + ' should not open before the next one.');
        }
    }

    /**
    * @description : Every returned cycle should have all dates populated,
    *                and the review forms should open after the period ends.
    */
    @isTest
    static void testDatesPopulatedAndForwardLooking() {
        Test.startTest();
        List<ReviewCycleResolver.ReviewCycle> result = ReviewCycleResolver.resolveAll(Date.newInstance(2026, 11, 11));
        Test.stopTest();

        for (ReviewCycleResolver.ReviewCycle rc : result) {
            Assert.isNotNull(rc.Period_Start_Date, 'Period_Start_Date missing on ' + rc.DeveloperName);
            Assert.isNotNull(rc.Period_End_Date,   'Period_End_Date missing on '   + rc.DeveloperName);
            Assert.isNotNull(rc.Form_Open_Date,    'Form_Open_Date missing on '    + rc.DeveloperName);
            Assert.isNotNull(rc.Form_Last_Date,    'Form_Last_Date missing on '    + rc.DeveloperName);
            Assert.isNotNull(rc.Rating_Last_Date,  'Rating_Last_Date missing on '  + rc.DeveloperName);
            Assert.isTrue(rc.Form_Open_Date > rc.Period_End_Date,
                          'Forms should open after the review period ends for ' + rc.DeveloperName);
        }
    }

    /**
    * @description : Reminder_Days_Before and Estimated_Minutes should be copied
    *                unchanged from the source metadata record.
    */
    @isTest
    static void testReminderAndMinutesCopiedFromSetting() {
        Test.startTest();
        List<ReviewCycleResolver.ReviewCycle> result = ReviewCycleResolver.resolveAll(Date.newInstance(2026, 11, 11));
        Test.stopTest();

        for (ReviewCycleResolver.ReviewCycle rc : result) {
            // DeveloperName looks like 'Q1_2026' — strip the year to find the source record
            String baseName = rc.DeveloperName.substringBeforeLast('_');
            Review_Cycle_Setting__mdt src = Review_Cycle_Setting__mdt.getInstance(baseName);

            Assert.isNotNull(src, 'Source setting not found for ' + rc.DeveloperName);
            Assert.areEqual(src.Reminder_Days_Before__c, rc.Reminder_Days_Before,
                            'Reminder_Days_Before should match source for ' + rc.DeveloperName);
            Assert.areEqual(src.Estimated_Minutes__c, rc.Estimated_Minutes,
                            'Estimated_Minutes should match source for ' + rc.DeveloperName);
        }
    }

    /**
    * @description : compareTo — a later Form_Open_Date should sort BEFORE an earlier one.
    */
    @isTest
    static void testCompareToNewerComesFirst() {
        ReviewCycleResolver.ReviewCycle newer = makeCycle(Date.newInstance(2026, 5, 1));
        ReviewCycleResolver.ReviewCycle older = makeCycle(Date.newInstance(2025, 5, 1));

        Assert.areEqual(-1, newer.compareTo(older), 'Newer cycle should return -1 (sorts first).');
        Assert.areEqual(1,  older.compareTo(newer), 'Older cycle should return 1 (sorts later).');
    }

    /**
    * @description : compareTo — equal Form_Open_Date should return 0.
    */
    @isTest
    static void testCompareToEqualDates() {
        ReviewCycleResolver.ReviewCycle a = makeCycle(Date.newInstance(2026, 5, 1));
        ReviewCycleResolver.ReviewCycle b = makeCycle(Date.newInstance(2026, 5, 1));

        Assert.areEqual(0, a.compareTo(b), 'Equal Form_Open_Date should return 0.');
    }

    /**
    * @description : List.sort() on ReviewCycle should order newest first
    *                (proves Comparable is wired up correctly).
    */
    @isTest
    static void testListSortUsesCompareTo() {
        List<ReviewCycleResolver.ReviewCycle> items = new List<ReviewCycleResolver.ReviewCycle>{
            makeCycle(Date.newInstance(2024, 5, 1)),
            makeCycle(Date.newInstance(2026, 5, 1)),
            makeCycle(Date.newInstance(2025, 5, 1))
        };

        items.sort();

        Assert.areEqual(Date.newInstance(2026, 5, 1), items[0].Form_Open_Date, 'Newest should be first.');
        Assert.areEqual(Date.newInstance(2025, 5, 1), items[1].Form_Open_Date, 'Middle should be second.');
        Assert.areEqual(Date.newInstance(2024, 5, 1), items[2].Form_Open_Date, 'Oldest should be last.');
    }
}