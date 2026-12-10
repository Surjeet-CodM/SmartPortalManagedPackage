public with sharing class TeamReviewService {

    public static final String ST_SUBMITTED = 'Submitted (default)';

    // Test seams: Custom Metadata and ReviewCycleResolver data can't be inserted in tests
    @TestVisible private static List<Review_Cycle_Setting__mdt> testSettings;
    @TestVisible private static List<ReviewCycleResolver.ReviewCycle> testResolved;
    @TestVisible private static List<Review_Question__mdt> testQuestions;
    @TestVisible private static Date testToday;

    private static List<Review_Cycle_Setting__mdt> allSettings() {
        return testSettings != null ? testSettings : Review_Cycle_Setting__mdt.getAll().values();
    }

    private static List<ReviewCycleResolver.ReviewCycle> allResolved() {
        return testResolved != null ? testResolved : ReviewCycleResolver.resolveAll();
    }

    private static Map<String, Review_Question__mdt> questionMap() {
        if (testQuestions == null) return Review_Question__mdt.getAll();
        Map<String, Review_Question__mdt> m = new Map<String, Review_Question__mdt>();
        for (Review_Question__mdt q : testQuestions) m.put(q.DeveloperName, q);
        return m;
    }

    // ───────── helpers ─────────
   public static List<ReviewCycleResolver.ReviewCycle> getStartedCycles() {
        Date t = testToday != null ? testToday : Date.today();
        List<ReviewCycleResolver.ReviewCycle> result = new List<ReviewCycleResolver.ReviewCycle>();
        for (ReviewCycleResolver.ReviewCycle c : allResolved()) {
            if (c.Form_Open_Date != null && c.Form_Open_Date <= t) result.add(c);
    }
    result.sort();   // newest Form_Open_Date first
    return result;
    }

    // Rating window: from Form Open Date up to Rating Last Date
    public static Boolean isRatingOpen(ReviewCycleResolver.ReviewCycle c) {
        return isRatingWindowOpen(c);
    }

    // Requested cycle, or the one with an open rating window today, or the latest one
    public static ReviewCycleResolver.ReviewCycle pickCycle(List<ReviewCycleResolver.ReviewCycle> cycles, String cycleName) {
        if (cycles.isEmpty()) return null;

        if (String.isNotBlank(cycleName)) {
            for (ReviewCycleResolver.ReviewCycle c : cycles) {
                if (c.DeveloperName == cycleName) return c;
            }
            return null;
        }

        for (ReviewCycleResolver.ReviewCycle c : cycles) {
            if (isRatingOpen(c)) return c;
        }
        return cycles[0];
    }

    public static String formStatus(Quarterly_Review_Form__c rec) {
        if (rec == null) return 'NOT_STARTED';
        if (rec.Review_Status__c == 'Draft') return 'DRAFT';
        if (rec.Review_Status__c == 'Manager Reviewed' || rec.Review_Status__c == 'Finalized') return 'MANAGER_REVIEWED';
        return 'SUBMITTED';
    }

    // Average of manager and AI rating, only when both exist
    public static Decimal finalRating(Decimal managerRating, Decimal aiRating) {
        if (managerRating == null || aiRating == null) return null;
        return ((managerRating + aiRating) / 2).setScale(1);
    }

    // AI rating of each review, taken from the Quarterly Review Agentforce child record
    public static Map<Id, Decimal> getAiRatings(Set<Id> reviewIds) {
        Map<Id, Decimal> result = new Map<Id, Decimal>();
        if (reviewIds.isEmpty()) return result;
        Set<String> keys = new Set<String>();
        Map<String, Id> idByKey = new Map<String, Id>();
        for (Id rid : reviewIds) {
            keys.add(String.valueOf(rid));
            idByKey.put(String.valueOf(rid).toLowerCase(), rid);
        }
        for (Quarterly_AI_Review__c a : [
            SELECT Unique_Key__c, Rating__c
            FROM Quarterly_AI_Review__c
            WHERE Unique_Key__c IN :keys AND Rating__c != null]) {
            Id rid = idByKey.get(String.valueOf(a.Unique_Key__c).toLowerCase());
            if (rid != null) result.put(rid, a.Rating__c);
        }
        return result;
    }

    // ───────── LIST ─────────
    public static TeamReviewWrapper.ListResponse buildList(Contact manager, String cycleName) {
        TeamReviewWrapper.ListResponse res = new TeamReviewWrapper.ListResponse();

        List<ReviewCycleResolver.ReviewCycle> cycles = getStartedCycles();
        ReviewCycleResolver.ReviewCycle cycle = pickCycle(cycles, cycleName);
        if (cycle == null) {
            res.success = true;
            res.message = 'No review cycle found.';
            return res;
        }

        List<Contact> team = [SELECT Id, Name, Role_Formula__c FROM Contact
                              WHERE Manager__c = :manager.Id AND Status__c = 'Active'
                              ORDER BY Name];
        if (team.isEmpty()) {
            res.message = 'You have no team members.';
            return res;
        }

        Map<Id, Quarterly_Review_Form__c> byEmployee = new Map<Id, Quarterly_Review_Form__c>();
        Id managerId = manager.Id;
        String cycleDevName = cycle.DeveloperName;
        List<Quarterly_Review_Form__c> cycleReviews = [
            SELECT Id, Reviewee__c, Review_Status__c, Submitted_Date__c, Manager_Overall_Rating__c
            FROM Quarterly_Review_Form__c
            WHERE Manager__c = :managerId AND Review_Cycle__c = :cycleDevName];
        for (Quarterly_Review_Form__c rv : cycleReviews) {
            byEmployee.put(rv.Reviewee__c, rv);
        }

        Set<Id> reviewIds = new Set<Id>();
        for (Quarterly_Review_Form__c r : byEmployee.values()) reviewIds.add(r.Id);
        Map<Id, Decimal> aiByReview = getAiRatings(reviewIds);

        Boolean open = isRatingOpen(cycle);

        for (Contact emp : team) {
            Quarterly_Review_Form__c rec = byEmployee.get(emp.Id);
            String st = formStatus(rec);

            TeamReviewWrapper.ReviewRow row = new TeamReviewWrapper.ReviewRow();
            row.recordId      = rec != null ? rec.Id : null;
            row.employeeId    = emp.Id;
            row.employeeName  = emp.Name;
            row.role          = emp.Role_Formula__c;
            row.formStatus    = st;
            row.submittedDate = (rec != null && rec.Submitted_Date__c != null) ? rec.Submitted_Date__c.date() : null;
            row.managerRating = (rec != null && st == 'MANAGER_REVIEWED') ? rec.Manager_Overall_Rating__c : null;
            row.aiRating      = rec != null ? aiByReview.get(rec.Id) : null;
            row.finalRating   = finalRating(row.managerRating, row.aiRating);
            if (st == 'SUBMITTED') {
                row.action = open ? 'REVIEW' : 'VIEW';
                res.summary.waitingForRating++;
            } else if (st == 'MANAGER_REVIEWED') {
                row.action = 'VIEW';
                res.summary.rated++;
            } else {
                row.action = 'NONE';
            }
            res.reviews.add(row);
        }

        res.summary.people = team.size();
        res.summary.formNotSubmitted = team.size() - res.summary.waitingForRating - res.summary.rated;

        TeamReviewWrapper.CycleInfo info = new TeamReviewWrapper.CycleInfo();
        info.name           = cycle.DeveloperName;
        info.label          = cycle.MasterLabel;
        info.periodStart    = cycle.Period_Start_Date;
        info.periodEnd      = cycle.Period_End_Date;
        info.ratingLastDate = cycle.Rating_Last_Date;
        info.ratingOpen     = open;
        res.cycle = info;

        for (ReviewCycleResolver.ReviewCycle c : cycles) {
            TeamReviewWrapper.CycleOption o = new TeamReviewWrapper.CycleOption();
            o.name = c.DeveloperName;
            o.label = c.MasterLabel;
            o.periodStart = c.Period_Start_Date;
            o.periodEnd = c.Period_End_Date;
            res.cycles.add(o);
        }

        res.success = true;
        return res;
    }

    // ───────── DETAIL ─────────
    public static TeamReviewWrapper.DetailResponse buildDetail(Contact manager, String recordId) {
        TeamReviewWrapper.DetailResponse res = new TeamReviewWrapper.DetailResponse();
        if (String.isBlank(recordId)) {
            res.message = 'Record Id is required.';
            return res;
        }

        List<Quarterly_Review_Form__c> recs = [
            SELECT Id, Reviewee__r.Name, Reviewee_Role__c, Review_Status__c, Review_Cycle__c, Submitted_Date__c,
                   Answers_JSON__c, Manager_Overall_Rating__c, Manager_Strengths__c,
                   Manager_Areas_to_Improve__c, Manager_Comments__c
            FROM Quarterly_Review_Form__c
            WHERE Id = :recordId AND Manager__c = :manager.Id
            LIMIT 1];
        if (recs.isEmpty()) {
            res.message = 'This review was not found in your team.';
            return res;
        }
        Quarterly_Review_Form__c rec = recs[0];
        String st = formStatus(rec);
        if (st == 'DRAFT' || st == 'NOT_STARTED') {
            res.message = 'The employee has not submitted this review yet.';
            return res;
        }

        ReviewCycleResolver.ReviewCycle cycle;
        for (ReviewCycleResolver.ReviewCycle c : getStartedCycles()) {
            if (c.DeveloperName == rec.Review_Cycle__c) cycle = c;
        }

        // section and type of each question
        Map<String, Review_Question__mdt> questions = questionMap();
        if (String.isNotBlank(rec.Answers_JSON__c)) {
            List<UserDataWrapper.ReviewAnswer> saved = (List<UserDataWrapper.ReviewAnswer>) JSON.deserialize(
                rec.Answers_JSON__c, List<UserDataWrapper.ReviewAnswer>.class);
            for (UserDataWrapper.ReviewAnswer a : saved) {
                TeamReviewWrapper.DetailAnswer d = new TeamReviewWrapper.DetailAnswer();
                d.questionId   = a.questionId;
                d.questionText = a.questionText;
                d.rating       = a.rating;
                d.reason       = a.reason;
                d.text         = a.text;
                if (questions.containsKey(a.questionId)) {
                    d.questionType = questions.get(a.questionId).Question_Type__c;
                    d.sectionTitle = questions.get(a.questionId).Section_Title__c;
                }
                res.answers.add(d);
            }
        }

        res.recordId       = rec.Id;
        res.employeeName   = rec.Reviewee__r.Name;
        res.role           = rec.Reviewee_Role__c;
        res.formStatus     = st;
        res.submittedDate  = rec.Submitted_Date__c != null ? rec.Submitted_Date__c.date() : null;
        res.cycleLabel     = cycle != null ? cycle.MasterLabel : rec.Review_Cycle__c;
        res.ratingLastDate = cycle != null ? cycle.Rating_Last_Date : null;
        res.canSubmit      = (st == 'SUBMITTED' && cycle != null && isRatingOpen(cycle));
        res.managerReview.managerRating  = rec.Manager_Overall_Rating__c;
        res.managerReview.strengths      = rec.Manager_Strengths__c;
        res.managerReview.areasToImprove = rec.Manager_Areas_to_Improve__c;
        res.managerReview.comments       = rec.Manager_Comments__c;
        res.aiRating    = getAiRatings(new Set<Id>{ rec.Id }).get(rec.Id);
        res.finalRating = st == 'MANAGER_REVIEWED' ? finalRating(rec.Manager_Overall_Rating__c, res.aiRating) : null;
        res.success = true;
        return res;
    }

    // ───────── SUBMIT_RATING ─────────
    public static TeamReviewWrapper.RatingResponse submitRating(Contact manager, TeamReviewWrapper.TeamRequest req) {
        TeamReviewWrapper.RatingResponse res = new TeamReviewWrapper.RatingResponse();

        if (String.isBlank(req.recordId)) {
            res.message = 'Record Id is required.';
            return res;
        }

        // find the review, then use ITS OWN cycle (not a guessed one)
        Id managerId = manager.Id;
        String recId = req.recordId;
        List<Quarterly_Review_Form__c> found = [
            SELECT Id, Review_Cycle__c
            FROM Quarterly_Review_Form__c
            WHERE Id = :recId AND Manager__c = :managerId
            LIMIT 1];
        if (found.isEmpty()) {
            res.message = 'This review was not found in your team.';
            return res;
        }

        ReviewCycleResolver.ReviewCycle cycle;
        for (ReviewCycleResolver.ReviewCycle c : allResolved()) {
            if (c.DeveloperName == found[0].Review_Cycle__c) cycle = c;
        }
        Date t = testToday != null ? testToday : Date.today();
        if (cycle == null || cycle.Form_Open_Date > t || cycle.Rating_Last_Date < t) {
            res.message = 'The rating window is not open right now.';
            return res;
        }

        UserDataWrapper.ReviewRequest r = new UserDataWrapper.ReviewRequest();
        r.recordId       = req.recordId;
        r.managerRating  = req.managerRating;
        r.strengths      = req.strengths;
        r.areasToImprove = req.areasToImprove;
        r.comments       = req.comments;

        String error = TeamReviewService.submitManagerReview(manager, cycle, r);
        res.success = (error == null);
        res.message = error != null ? error : 'Done';

        if (error == null) {
            Quarterly_Review_Form__c rec = [
                SELECT Review_Status__c, Manager_Overall_Rating__c
                FROM Quarterly_Review_Form__c WHERE Id = :req.recordId LIMIT 1];
            Decimal ai = getAiRatings(new Set<Id>{ req.recordId }).get(req.recordId);
            res.formStatus    = formStatus(rec);
            res.managerRating = rec.Manager_Overall_Rating__c;
            res.finalRating   = finalRating(rec.Manager_Overall_Rating__c, ai);
        }
        return res;
    }

    // ───────── SAVE_RATING_DRAFT ─────────
    // Updates only the manager fields. Status and rated date are not touched.
    public static TeamReviewWrapper.RatingResponse saveRatingDraft(Contact manager, TeamReviewWrapper.TeamRequest req) {
        TeamReviewWrapper.RatingResponse res = new TeamReviewWrapper.RatingResponse();
        if (String.isBlank(req.recordId)) {
            res.message = 'Record Id is required.';
            return res;
        }

        Id managerId = manager.Id;
        String recId = req.recordId;
        List<Quarterly_Review_Form__c> recs = [
            SELECT Id, Review_Status__c, Review_Cycle__c
            FROM Quarterly_Review_Form__c
            WHERE Id = :recId AND Manager__c = :managerId
            LIMIT 1];
        if (recs.isEmpty()) {
            res.message = 'This review was not found in your team.';
            return res;
        }
        Quarterly_Review_Form__c rec = recs[0];

        if (rec.Review_Status__c == 'Manager Reviewed' || rec.Review_Status__c == 'Finalized') {
            res.message = 'You have already reviewed this record. It cannot be changed.';
            return res;
        }
        if (rec.Review_Status__c != 'Submitted (default)') {
            res.message = 'The employee has not submitted this review yet.';
            return res;
        }

        ReviewCycleResolver.ReviewCycle cycle;
        for (ReviewCycleResolver.ReviewCycle c : getStartedCycles()) {
            if (c.DeveloperName == rec.Review_Cycle__c) cycle = c;
        }
        if (cycle == null || !isRatingOpen(cycle)) {
            res.message = 'The rating window is not open right now.';
            return res;
        }

        if (req.managerRating != null && (req.managerRating < 1 || req.managerRating > 5)) {
            res.message = 'Overall rating must be between 1 and 5.';
            return res;
        }

        // only these four fields are updated
        rec.Manager_Overall_Rating__c   = req.managerRating;
        rec.Manager_Strengths__c        = req.strengths;
        rec.Manager_Areas_to_Improve__c = req.areasToImprove;
        rec.Manager_Comments__c         = req.comments;
        update rec;

        res.success       = true;
        res.message       = 'Draft saved.';
        res.formStatus    = 'SUBMITTED';   // the form status does not change on a draft
        res.managerRating = req.managerRating;
        return res;
    }

    // Changes made by Surjeet on 17-11-2026 Shifted from UserDataService to TeamReviewService
    // ───────── Quarterly Review ─────────

    // Active cycle whose form window includes today (null if none)
    public static ReviewCycleResolver.ReviewCycle getOpenCycle() {
        Date t = testToday != null ? testToday : Date.today();
        for (ReviewCycleResolver.ReviewCycle c : allResolved()) {
            if (c.Form_Open_Date <= t && c.Form_Last_Date >= t) return c;
        }
        return null;
    }

    // "All" questions + the questions for this role
    public static List<Review_Question__mdt> getQuestions(String role) {
        List<Review_Question__mdt> result = new List<Review_Question__mdt>();
        List<Review_Question__mdt> source = testQuestions;
        if (source == null) {
            source = [
                SELECT DeveloperName, Question_Text__c, Question_Type__c, Applies_To__c, Section_Title__c, Display_Order__c
                FROM Review_Question__mdt
                WHERE Active__c = true
                ORDER BY Display_Order__c ASC];
        }
        for (Review_Question__mdt q : source) {
            if (String.isBlank(q.Applies_To__c)) continue;
            if (q.Applies_To__c.equalsIgnoreCase('All') || q.Applies_To__c.equalsIgnoreCase(role)) {
                result.add(q);
            }
        }
        return result;
    }

    // Active + joined before period end + role has its own question group
    public static Boolean isReviewEligible(Contact c, ReviewCycleResolver.ReviewCycle cycle) {
        if (cycle == null || c.Status__c != 'Active') return false;
        if (c.Join_Date__c == null || c.Join_Date__c > cycle.Period_End_Date) return false;
        for (Review_Question__mdt q : getQuestions(c.Role_Formula__c)) {
            if (!q.Applies_To__c.equalsIgnoreCase('All')) return true;
        }
        return false;
    }

    public static Quarterly_Review_Form__c getReviewRecord(Id contactId, String cycleName) {
        String key = contactId + '_' + cycleName;
        List<Quarterly_Review_Form__c> recs = [
                    SELECT Id, Review_Status__c, Answers_JSON__c
                    FROM Quarterly_Review_Form__c WHERE Unique_Key__c = :key LIMIT 1];
        return recs.isEmpty() ? null : recs[0];
    }

    public static String reviewStatus(Quarterly_Review_Form__c rec) {
        if (rec == null) return 'NOT_STARTED';
        if (rec.Review_Status__c == 'Draft') return 'DRAFT';
        if (rec.Review_Status__c == 'Manager Reviewed') return 'MANAGER_REVIEWED';
        return 'SUBMITTED';
    }

    // Fills the form data (questions + saved draft) into the response
    public static void fillReviewForm(Contact c, ReviewCycleResolver.ReviewCycle cycle, UserDataWrapper.ReviewResponse res) {
        Quarterly_Review_Form__c rec = getReviewRecord(c.Id, cycle.DeveloperName);
        res.cycleLabel = cycle.MasterLabel;
        res.lastDate = cycle.Form_Last_Date;
        res.status = reviewStatus(rec);
        if (rec != null) {
            res.recordId = rec.Id;
            if (String.isNotBlank(rec.Answers_JSON__c)) {
                res.savedAnswers = (List<UserDataWrapper.ReviewAnswer>) JSON.deserialize(
                    rec.Answers_JSON__c, List<UserDataWrapper.ReviewAnswer>.class);
            }
        }
        for (Review_Question__mdt q : getQuestions(c.Role_Formula__c)) {
            UserDataWrapper.ReviewQuestion rq = new UserDataWrapper.ReviewQuestion();
            rq.id = q.DeveloperName;
            rq.text = q.Question_Text__c;
            rq.type = q.Question_Type__c;
            rq.section = q.Section_Title__c;
            rq.order = q.Display_Order__c;
            res.questions.add(rq);
        }
    }

    //Changes made by Surjeet on 13/10/2026 for Quarterly Review
    // Save draft or submit. Returns an error message, or null if OK.
    public static String saveReview(Contact c, ReviewCycleResolver.ReviewCycle cycle,
            List<UserDataWrapper.ReviewAnswer> answers, Boolean submit) {
        Quarterly_Review_Form__c rec = getReviewRecord(c.Id, cycle.DeveloperName);
        if (rec != null && rec.Review_Status__c != 'Draft') {
            return 'You have already submitted this review. It cannot be changed.';
        }

        Map<String, UserDataWrapper.ReviewAnswer> given = new Map<String, UserDataWrapper.ReviewAnswer>();
        if (answers != null) {
            for (UserDataWrapper.ReviewAnswer a : answers) given.put(a.questionId, a);
        }

        List<UserDataWrapper.ReviewAnswer> toSave = new List<UserDataWrapper.ReviewAnswer>();
        for (Review_Question__mdt q : getQuestions(c.Role_Formula__c)) {
            UserDataWrapper.ReviewAnswer a = given.containsKey(q.DeveloperName)
                ? given.get(q.DeveloperName) : new UserDataWrapper.ReviewAnswer();
            a.questionId = q.DeveloperName;
            a.questionText = q.Question_Text__c;
            if (submit) {
                if (q.Question_Type__c == 'Rating') {
                    if (a.rating == null || a.rating < 1 || a.rating > 5 || String.isBlank(a.reason)) {
                        return 'Rating and explanation are required: ' + q.Question_Text__c;
                    }
                } else if (String.isBlank(a.text)) {
                    return 'Answer is required: ' + q.Question_Text__c;
                }
            }
            toSave.add(a);
        }

        if (rec == null) {
            rec = new Quarterly_Review_Form__c(
                Unique_Key__c    = c.Id + '_' + cycle.DeveloperName,
                Reviewee__c      = c.Id,
                Manager__c       = c.Manager__c,
                Review_Cycle__c  = cycle.DeveloperName,
                Reviewee_Role__c = c.Role_Formula__c
            );
        }
        rec.Answers_JSON__c  = JSON.serialize(toSave);
        rec.Review_Status__c = submit ? 'Submitted (default)' : 'Draft';
        if (submit) rec.Submitted_Date__c = System.now();
        upsert rec;
        return null;
    }

    // Deletes the draft so the form can restart. Returns an error message, or null if OK.
    public static String clearDraft(Contact c, ReviewCycleResolver.ReviewCycle cycle) {
        Quarterly_Review_Form__c rec = getReviewRecord(c.Id, cycle.DeveloperName);
        if (rec == null) return null;
        if (rec.Review_Status__c != 'Draft') return 'You have already submitted this review. It cannot be cleared.';
        delete rec;
        return null;
    }

    // The person's own submitted manager ratings, one per cycle (past cycles included).
    public static void fillMyRatings(Contact c, UserDataWrapper.ReviewResponse res) {
        Map<String, ReviewCycleResolver.ReviewCycle> cycles = new Map<String, ReviewCycleResolver.ReviewCycle>();
        for (ReviewCycleResolver.ReviewCycle s : allResolved()) {
            cycles.put(s.DeveloperName, s);
        }
        for (Quarterly_Review_Form__c r : [
                SELECT Review_Cycle__c, Manager_Overall_Rating__c
                FROM Quarterly_Review_Form__c
                WHERE Reviewee__c = :c.Id AND Review_Status__c = 'Manager Reviewed'
                ORDER BY Manager_Rated_Date__c ASC]) {
            ReviewCycleResolver.ReviewCycle s = cycles.get(r.Review_Cycle__c);
            if (s == null) continue;
            UserDataWrapper.MyRatingItem item = new UserDataWrapper.MyRatingItem();
            item.cycleName     = s.DeveloperName;
            item.cycleLabel    = s.MasterLabel;
            item.periodEnd     = s.Period_End_Date;
            item.managerRating = r.Manager_Overall_Rating__c;
            res.myRatings.add(item);
        }
    }

    // ───────── Manager review ─────────

    // Most recent cycle that has already started (open or closed)
    public static ReviewCycleResolver.ReviewCycle getLatestStartedCycle() {
        Date t = testToday != null ? testToday : Date.today();
        ReviewCycleResolver.ReviewCycle latest;
        for (ReviewCycleResolver.ReviewCycle c : allResolved()) {
            if (c.Form_Open_Date == null || c.Form_Open_Date > t) continue;
            if (latest == null || c.Form_Open_Date > latest.Form_Open_Date) latest = c;
        }
        return latest;
    }

// Open cycle if there is one, otherwise the latest past one
    public static ReviewCycleResolver.ReviewCycle getManagerCycleOrLatest() {
        ReviewCycleResolver.ReviewCycle c = getManagerCycle();
        return c != null ? c : getLatestStartedCycle();
    }

    public static Boolean isRatingWindowOpen(ReviewCycleResolver.ReviewCycle c) {
        Date t = testToday != null ? testToday : Date.today();
        return c != null && c.Form_Open_Date <= t && c.Rating_Last_Date != null && c.Rating_Last_Date >= t;
    }

    // Manager window: from Form Open Date up to Rating Last Date
    public static ReviewCycleResolver.ReviewCycle getManagerCycle() {
        Date t = testToday != null ? testToday : Date.today();
        for (ReviewCycleResolver.ReviewCycle c : allResolved()) {
            if (c.Form_Open_Date <= t && c.Rating_Last_Date >= t) return c;
        }
        return null;
    }

    // Active contact with at least one active person reporting to them
    public static Boolean isManagerEligible(Contact c, ReviewCycleResolver.ReviewCycle cycle) {
        if (cycle == null || c.Status__c != 'Active') return false;
        return [SELECT COUNT() FROM Contact WHERE Manager__c = :c.Id AND Status__c = 'Active'] > 0;
    }

    // Fills the list of submitted reviews of this manager's team
    public static void fillManagerReviews(Contact manager, ReviewCycleResolver.ReviewCycle cycle, UserDataWrapper.ReviewResponse res) {
        res.cycleLabel = cycle.MasterLabel;
        res.lastDate   = cycle.Rating_Last_Date;
        // question type lookup, so old saved answers also get a type
        Map<String, String> typeById = new Map<String, String>();
        for (Review_Question__mdt q : questionMap().values()) {
            typeById.put(q.DeveloperName, q.Question_Type__c);
        }
        for (Quarterly_Review_Form__c r : [
                    SELECT Id, Reviewee__r.Name, Reviewee_Role__c, Review_Status__c, Answers_JSON__c,
                        Manager_Overall_Rating__c, Manager_Strengths__c, Manager_Areas_to_Improve__c, Manager_Comments__c
                    FROM Quarterly_Review_Form__c
                    WHERE Manager__c = :manager.Id AND Review_Cycle__c = :cycle.DeveloperName
                    AND Review_Status__c IN ('Submitted (default)', 'Manager Reviewed')
                    ORDER BY Reviewee__r.Name]) {
            UserDataWrapper.ManagerReviewItem item = new UserDataWrapper.ManagerReviewItem();
            item.recordId       = r.Id;
            item.employeeName   = r.Reviewee__r.Name;
            item.role           = r.Reviewee_Role__c;
            item.status         = r.Review_Status__c == 'Manager Reviewed' ? 'MANAGER_REVIEWED' : 'SUBMITTED';
            item.managerRating  = r.Manager_Overall_Rating__c;
            item.strengths      = r.Manager_Strengths__c;
            item.areasToImprove = r.Manager_Areas_to_Improve__c;
            item.comments       = r.Manager_Comments__c;
            if (String.isNotBlank(r.Answers_JSON__c)) {
                item.answers = (List<UserDataWrapper.ReviewAnswer>) JSON.deserialize(
                    r.Answers_JSON__c, List<UserDataWrapper.ReviewAnswer>.class);
                for (UserDataWrapper.ReviewAnswer a : item.answers) {
                    a.questionType = typeById.get(a.questionId);
                }
            }
            res.managerReviews.add(item);
        }
    }

    // Manager submits the rating. Status becomes Manager Reviewed. Returns an error message, or null if OK.
    public static String submitManagerReview(Contact manager, ReviewCycleResolver.ReviewCycle cycle, UserDataWrapper.ReviewRequest req) {
        if (String.isBlank(req.recordId)) return 'Record Id is required.';

        List<Quarterly_Review_Form__c> recs = [
                    SELECT Id, Review_Status__c FROM Quarterly_Review_Form__c
                    WHERE Id = :req.recordId AND Manager__c = :manager.Id AND Review_Cycle__c = :cycle.DeveloperName
                    LIMIT 1];
        if (recs.isEmpty()) return 'This review was not found in your team.';
        Quarterly_Review_Form__c rec = recs[0];

        if (rec.Review_Status__c == 'Manager Reviewed') return 'You have already reviewed this record. It cannot be changed.';
        if (rec.Review_Status__c != 'Submitted (default)') return 'The employee has not submitted this review yet.';

        if (req.managerRating == null || req.managerRating < 1 || req.managerRating > 5) {
            return 'Overall rating must be between 1 and 5.';
        }
        if (String.isBlank(req.strengths) || String.isBlank(req.areasToImprove)) {
            return 'Strengths and areas to improve are required.';
        }

        rec.Manager_Overall_Rating__c   = req.managerRating;
        rec.Manager_Strengths__c        = req.strengths;
        rec.Manager_Areas_to_Improve__c = req.areasToImprove;
        rec.Manager_Comments__c         = req.comments;
        rec.Manager_Rated_Date__c       = System.now();
        rec.Review_Status__c            = 'Manager Reviewed';
        update rec;
        return null;
    }
    //Changes made by Surjeet on 13/10/2026 for Quarterly Review
    // Changes made by Surjeet on 17-11-2026 Shifted from UserDataService to TeamReviewService
}