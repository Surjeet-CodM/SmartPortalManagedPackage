public with sharing class ReviewCycleResolver {

    public class ReviewCycle implements Comparable {
        @AuraEnabled public String  DeveloperName;
        @AuraEnabled public String  MasterLabel;
        @AuraEnabled public Date    Period_Start_Date;
        @AuraEnabled public Date    Period_End_Date;
        @AuraEnabled public Date    Form_Open_Date;
        @AuraEnabled public Date    Form_Last_Date;
        @AuraEnabled public Date    Rating_Last_Date;
        @AuraEnabled public Decimal Reminder_Days_Before;
        @AuraEnabled public Decimal Estimated_Minutes;

        // newest Form_Open_Date first
        public Integer compareTo(Object other) {
            ReviewCycle o = (ReviewCycle) other;
            if (Form_Open_Date == o.Form_Open_Date) return 0;
            return Form_Open_Date > o.Form_Open_Date ? -1 : 1;
        }
    }

    public static List<ReviewCycle> resolveAll() {
        return resolveAll(Date.today());
    }

    public static List<ReviewCycle> resolveAll(Date today) {
        // fiscal year starts in the month the Q1 record starts (default April)
        Integer fiscalStart = 4;
        for (Review_Cycle_Setting__mdt b : Review_Cycle_Setting__mdt.getAll().values()) {
            if (b.DeveloperName == 'Q1' && b.Quarter_Start_Month__c != null) {
                fiscalStart = b.Quarter_Start_Month__c.intValue();
            } 
        }

        List<ReviewCycle> out = new List<ReviewCycle>();
        for (Review_Cycle_Setting__mdt base : Review_Cycle_Setting__mdt.getAll().values()) {
            if (!isConfigured(base)) continue;
            for (Integer fy = today.year() - 1; fy <= today.year(); fy++) {
                out.add(build(base, fy, fiscalStart));
            }
        }
        out.sort(); // uses compareTo -> newest first
        return out;
    }

    private static Boolean isConfigured(Review_Cycle_Setting__mdt b) {
        return b.Active__c == true
            && b.Quarter_Start_Day__c != null && b.Quarter_Start_Month__c != null
            && b.Quarter_End_Day__c != null && b.Quarter_End_Month__c != null
            && b.Review_Forms_Month__c != null
            && b.Review_Forms_Submission_Start_Day__c != null
            && b.Review_Forms_Submission_Last_Day__c != null
            && b.Review_Forms_Submission_Rating_Last_Day__c != null;
    }

    private static ReviewCycle build(Review_Cycle_Setting__mdt b, Integer fy, Integer fiscalStart) {
        Integer qsm = b.Quarter_Start_Month__c.intValue();
        Integer qem = b.Quarter_End_Month__c.intValue();
        Integer fm  = b.Review_Forms_Month__c.intValue();

        // months before the fiscal start month fall in the next calendar year
        Integer startYear = qsm < fiscalStart ? fy + 1 : fy;
        Integer endYear   = qem < fiscalStart ? fy + 1 : fy;
        // forms are filled in the first month-of-forms after the quarter ends
        Integer formsYear = fm > qem ? endYear : endYear + 1;

        ReviewCycle rc = new ReviewCycle();
        rc.DeveloperName        = b.DeveloperName + '_' + fy;
        rc.MasterLabel          = b.MasterLabel + ' ' + fy;
        rc.Period_Start_Date    = safe(startYear, qsm, b.Quarter_Start_Day__c.intValue());
        rc.Period_End_Date      = safe(endYear,   qem, b.Quarter_End_Day__c.intValue());
        rc.Form_Open_Date       = safe(formsYear, fm, b.Review_Forms_Submission_Start_Day__c.intValue());
        rc.Form_Last_Date       = safe(formsYear, fm, b.Review_Forms_Submission_Last_Day__c.intValue());
        rc.Rating_Last_Date     = safe(formsYear, fm, b.Review_Forms_Submission_Rating_Last_Day__c.intValue());
        rc.Reminder_Days_Before = b.Reminder_Days_Before__c;
        rc.Estimated_Minutes    = b.Estimated_Minutes__c;
        return rc;
    }

    private static Date safe(Integer year, Integer month, Integer day) {
        return Date.newInstance(year, month, Math.min(day, Date.daysInMonth(year, month)));
    }
}