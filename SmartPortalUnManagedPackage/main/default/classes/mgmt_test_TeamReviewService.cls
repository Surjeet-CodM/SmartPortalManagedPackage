/**
 * @description test class for TeamReviewService.
 * @createdDate - 17/11/2026
 * @createdBy - Surjeet
 */
@isTest
public class mgmt_test_TeamReviewService {

    private static final String ST_SUBMITTED = 'Submitted (default)';
    private static final String ST_REVIEWED  = 'Manager Reviewed';
    private static final String ROLE = 'Developer';

    @TestSetup
    static void setupTestData() {
        Contact emp = new Contact(
            FirstName = 'Priya', LastName = 'Sharma',
            Email = 'testemployee@testorg.com',
            Work_Location__c = 'Noida, IND',
            Status__c = 'Active',
            Employee_Code__c = 'EMP0333',
            Join_Date__c = Date.today(),
            Bank_Account_Number__c = '12345677987',
            Aadhar_Number__c = '123412341234',
            PAN__c = '1234567890',
            UAN_Universal_Account_Number__c = '123456789098',
            Work_Department__c = 'Product Development'
        );
        insert emp;

        Contact manager = new Contact(
            FirstName = 'Aditya', LastName = 'Rai',
            Email = 'testmanager@testorg.com',
            Work_Location__c = 'Noida, IND',
            Status__c = 'Active',
            Employee_Code__c = 'EMP0099',
            Join_Date__c = Date.today(),
            Bank_Account_Number__c = '12345677987',
            Aadhar_Number__c = '123412341234',
            PAN__c = '1234567890',
            UAN_Universal_Account_Number__c = '123456789098',
            Work_Department__c = 'Product Development'
        );
        insert manager;

        insert new Employee_Salary__c(
            Employee__c = emp.Id, CTC__c = 800000
        );

        insert new Leave_Balance__c(
            Employee__c = emp.Id,
            Total_Leaves__c = 24,
            Leaves_used__c = 6
        );

        insert new Leave_Request__c(
            Employee__c = emp.Id,
            Status__c = 'Approved',
            Start_Date__c = Date.today().addDays(-1),
            End_Date__c = Date.today().addDays(1),
            Type__c = 'Sick',
            Leave_Approver__c = manager.Id
        );

        insert new Leave_Request__c(
            Employee__c = emp.Id,
            Status__c = 'Rejected',
            Type__c = 'Personal',
            Start_Date__c = Date.today().addDays(-3),
            End_Date__c = Date.today().addDays(-2)
        );
    }

    // =========================================================
    // HELPERS
    // =========================================================

    private static Contact emp() {
        return [SELECT Id, Name, Status__c, Manager__c, Role_Formula__c, Join_Date__c
                FROM Contact WHERE Email = 'testemployee@testorg.com' LIMIT 1];
    }

    private static Contact mgr() {
        return [SELECT Id, Name, Status__c, Manager__c, Role_Formula__c, Join_Date__c
                FROM Contact WHERE Email = 'testmanager@testorg.com' LIMIT 1];
    }

    private static Contact newContact(
        String first, String last, String email, String code, Id managerId
    ) {
        return new Contact(
            FirstName = first,
            LastName = last,
            Email = email,
            Work_Location__c = 'Noida, IND',
            Status__c = 'Active',
            Employee_Code__c = code,
            Join_Date__c = Date.today(),
            Bank_Account_Number__c = '12345677987',
            Aadhar_Number__c = '123412341234',
            PAN__c = '1234567890',
            UAN_Universal_Account_Number__c = '123456789098',
            Work_Department__c = 'Product Development',
            Manager__c = managerId
        );
    }

    private static List<Contact> addEmployees(Id managerId, Integer count) {
        List<Contact> result = new List<Contact>();
        for (Integer i = 0; i < count; i++) {
            result.add(newContact(
                'Emp' + i, 'Tester' + i,
                'emp' + i + '@testorg.com',
                'EMP10' + i, managerId
            ));
        }
        insert result;
        return result;
    }

    private static Contact withRole(
        Id contactId, Id managerId, String role, String status, Date joined
    ) {
        Map<String, Object> data = new Map<String, Object>{
            'Id' => contactId,
            'Manager__c' => managerId,
            'Role_Formula__c' => role,
            'Status__c' => status,
            'Join_Date__c' => joined
        };
        return (Contact) JSON.deserialize(JSON.serialize(data), Contact.class);
    }

    // Updated: returns the resolver wrapper instead of Custom Metadata
    private static ReviewCycleResolver.ReviewCycle cycleMdt(
        String name, Date openDate, Date ratingLast
    ) {
        Date t = Date.today();

        ReviewCycleResolver.ReviewCycle c =
            new ReviewCycleResolver.ReviewCycle();

        c.DeveloperName = name;
        c.MasterLabel = name + ' label';
        c.Form_Open_Date = openDate;
        c.Form_Last_Date = ratingLast;
        c.Rating_Last_Date = ratingLast;
        c.Period_Start_Date = t.addMonths(-3);
        c.Period_End_Date = t.addDays(-1);

        return c;
    }

    private static ReviewCycleResolver.ReviewCycle rc(
        String name, Date openDate, Date formLast, Date ratingLast
    ) {
        ReviewCycleResolver.ReviewCycle c =
            new ReviewCycleResolver.ReviewCycle();

        c.DeveloperName = name;
        c.MasterLabel = name + ' label';
        c.Form_Open_Date = openDate;
        c.Form_Last_Date = formLast;
        c.Rating_Last_Date = ratingLast;
        c.Period_Start_Date = Date.today().addMonths(-3);
        c.Period_End_Date = Date.today().addDays(-1);

        return c;
    }

    private static ReviewCycleResolver.ReviewCycle openRc(String name) {
        Date t = Date.today();
        return rc(name, t.addDays(-10), t.addDays(5), t.addDays(10));
    }

    private static Review_Question__mdt question(
        String name, String type, String appliesTo,
        String section, Decimal order, String text
    ) {
        return new Review_Question__mdt(
            DeveloperName = name,
            MasterLabel = name,
            Question_Text__c = text,
            Question_Type__c = type,
            Applies_To__c = appliesTo,
            Section_Title__c = section,
            Display_Order__c = order,
            Active__c = true
        );
    }

    private static List<Review_Question__mdt> questions() {
        return new List<Review_Question__mdt>{
            question('Q_RATING', 'Rating', 'All', 'Section A', 1, 'Rate the quarter'),
            question('Q_TEXT', 'Text', 'All', 'Section A', 2, 'Achievements?'),
            question('Q_DEV', 'Rating', ROLE, 'Section B', 3, 'Code quality?'),
            question('Q_MGR', 'Text', 'Manager', 'Section C', 4, 'Team leadership?'),
            question('Q_BLANK', 'Text', null, 'Section D', 5, 'No audience')
        };
    }

    private static UserDataWrapper.ReviewAnswer ans(
        String questionId, Integer rating, String reason, String text
    ) {
        UserDataWrapper.ReviewAnswer a = new UserDataWrapper.ReviewAnswer();
        a.questionId = questionId;
        a.rating = rating;
        a.reason = reason;
        a.text = text;
        return a;
    }

    private static String answersJson() {
        UserDataWrapper.ReviewAnswer a1 = ans('Q_RATING', 4, 'Solid quarter', null);
        a1.questionText = 'Rate the quarter';

        UserDataWrapper.ReviewAnswer a2 = ans('Q_TEXT', null, null, 'Shipped the portal');
        a2.questionText = 'Achievements?';

        UserDataWrapper.ReviewAnswer a3 = ans('Q_OLD', null, null, 'Question no longer exists');
        a3.questionText = 'Old question';

        return JSON.serialize(
            new List<UserDataWrapper.ReviewAnswer>{ a1, a2, a3 }
        );
    }

    private static Quarterly_Review_Form__c form(
        Contact reviewee, Contact manager, String cycle,
        String status, String answers
    ) {
        Boolean rated = status == ST_REVIEWED || status == 'Finalized';

        return new Quarterly_Review_Form__c(
            Unique_Key__c = reviewee.Id + '_' + cycle,
            Reviewee__c = reviewee.Id,
            Manager__c = manager.Id,
            Review_Cycle__c = cycle,
            Review_Status__c = status,
            Answers_JSON__c = answers,
            Submitted_Date__c = status == 'Draft' ? null : System.now(),
            Manager_Overall_Rating__c = rated ? 3 : null,
            Manager_Strengths__c = rated ? 'Default strengths' : null,
            Manager_Areas_to_Improve__c = rated ? 'Default areas' : null,
            Manager_Rated_Date__c = rated ? System.now() : null
        );
    }

    private static void ai(Id reviewId, Decimal rating) {
        insert new Quarterly_AI_Review__c(
            Unique_Key__c = String.valueOf(reviewId),
            Rating__c = rating
        );
    }

    private static Quarterly_Review_Form__c reload(Id recordId) {
        return [SELECT Id, Review_Status__c, Manager_Overall_Rating__c,
                       Manager_Strengths__c, Manager_Areas_to_Improve__c,
                       Manager_Comments__c, Manager_Rated_Date__c,
                       Submitted_Date__c, Answers_JSON__c
                FROM Quarterly_Review_Form__c WHERE Id = :recordId];
    }

    private static void assertStarts(String message, String prefix) {
        System.assert(message != null && message.startsWith(prefix),
            'Expected message starting with "' + prefix + '" but got: ' + message);
    }

    // =========================================================
    // PURE HELPERS
    // =========================================================

    @isTest
    static void testGetStartedCycles_filtersAndSortsNewestFirst() {
        Date t = Date.today();

        TeamReviewService.testToday = t;
        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>{
                cycleMdt('OLD', t.addDays(-60), t.addDays(-30)),
                cycleMdt('FUTURE', t.addDays(10), t.addDays(40)),
                cycleMdt('NO_OPEN', null, t.addDays(5)),
                cycleMdt('NEW', t.addDays(-5), t.addDays(20)),
                cycleMdt('MID', t.addDays(-30), t.addDays(-10))
            };

        List<ReviewCycleResolver.ReviewCycle> result =
            TeamReviewService.getStartedCycles();

        System.assertEquals(3, result.size());
        System.assertEquals('NEW', result[0].DeveloperName);
        System.assertEquals('MID', result[1].DeveloperName);
        System.assertEquals('OLD', result[2].DeveloperName);
    }

    @isTest
    static void testIsRatingOpen() {
        Date t = Date.today();

        System.assertEquals(true,
            TeamReviewService.isRatingOpen(cycleMdt('A', t.addDays(-5), t.addDays(5))));
        System.assertEquals(true,
            TeamReviewService.isRatingOpen(cycleMdt('B', t.addDays(-5), t)));
        System.assertEquals(false,
            TeamReviewService.isRatingOpen(cycleMdt('C', t.addDays(-5), t.addDays(-1))));
        System.assertEquals(false,
            TeamReviewService.isRatingOpen(cycleMdt('D', t.addDays(2), t.addDays(9))));
        System.assertEquals(false,
            TeamReviewService.isRatingOpen(cycleMdt('E', t.addDays(-5), null)));
    }

    @isTest
    static void testPickCycle() {
        Date t = Date.today();

        ReviewCycleResolver.ReviewCycle closedNewest =
            cycleMdt('CLOSED_NEWEST', t.addDays(-5), t.addDays(-1));

        ReviewCycleResolver.ReviewCycle openOne =
            cycleMdt('OPEN_ONE', t.addDays(-20), t.addDays(5));

        System.assertEquals(null,
            TeamReviewService.pickCycle(
                new List<ReviewCycleResolver.ReviewCycle>(), null));

        List<ReviewCycleResolver.ReviewCycle> both =
            new List<ReviewCycleResolver.ReviewCycle>{ closedNewest, openOne };

        System.assertEquals('OPEN_ONE',
            TeamReviewService.pickCycle(both, 'OPEN_ONE').DeveloperName);

        System.assertEquals(null,
            TeamReviewService.pickCycle(both, 'MISSING'));

        System.assertEquals('OPEN_ONE',
            TeamReviewService.pickCycle(both, null).DeveloperName);

        System.assertEquals('CLOSED_NEWEST',
            TeamReviewService.pickCycle(
                new List<ReviewCycleResolver.ReviewCycle>{ closedNewest },
                '').DeveloperName);
    }

    @isTest
    static void testFormStatus() {
        System.assertEquals('NOT_STARTED', TeamReviewService.formStatus(null));
        System.assertEquals('DRAFT', TeamReviewService.formStatus(
            new Quarterly_Review_Form__c(Review_Status__c = 'Draft')));
        System.assertEquals('MANAGER_REVIEWED', TeamReviewService.formStatus(
            new Quarterly_Review_Form__c(Review_Status__c = ST_REVIEWED)));
        System.assertEquals('MANAGER_REVIEWED', TeamReviewService.formStatus(
            new Quarterly_Review_Form__c(Review_Status__c = 'Finalized')));
        System.assertEquals('SUBMITTED', TeamReviewService.formStatus(
            new Quarterly_Review_Form__c(Review_Status__c = ST_SUBMITTED)));
    }

    @isTest
    static void testFinalRating() {
        System.assertEquals(null, TeamReviewService.finalRating(null, 4));
        System.assertEquals(null, TeamReviewService.finalRating(4, null));
        System.assertEquals(null, TeamReviewService.finalRating(null, null));
        System.assertEquals(4.5, TeamReviewService.finalRating(4, 5));
        System.assertEquals(3.0, TeamReviewService.finalRating(3, 3));
    }

    @isTest
    static void testReviewStatus() {
        System.assertEquals('NOT_STARTED', TeamReviewService.reviewStatus(null));
        System.assertEquals('DRAFT', TeamReviewService.reviewStatus(
            new Quarterly_Review_Form__c(Review_Status__c = 'Draft')));
        System.assertEquals('MANAGER_REVIEWED', TeamReviewService.reviewStatus(
            new Quarterly_Review_Form__c(Review_Status__c = ST_REVIEWED)));
        System.assertEquals('SUBMITTED', TeamReviewService.reviewStatus(
            new Quarterly_Review_Form__c(Review_Status__c = ST_SUBMITTED)));
    }

    @isTest
    static void testGetAiRatings() {
        System.assertEquals(0, TeamReviewService.getAiRatings(new Set<Id>()).size());

        Contact e = emp();
        Contact m = mgr();

        Quarterly_Review_Form__c withAi = form(e, m, 'AI_1', ST_SUBMITTED, null);
        Quarterly_Review_Form__c withoutAi = form(e, m, 'AI_2', ST_SUBMITTED, null);
        Quarterly_Review_Form__c nullAi = form(e, m, 'AI_3', ST_SUBMITTED, null);

        insert new List<Quarterly_Review_Form__c>{ withAi, withoutAi, nullAi };

        ai(withAi.Id, 4);
        ai(nullAi.Id, null);

        Map<Id, Decimal> result = TeamReviewService.getAiRatings(
            new Set<Id>{ withAi.Id, withoutAi.Id, nullAi.Id });

        System.assertEquals(1, result.size());
        System.assertEquals(4, result.get(withAi.Id));
    }

    // =========================================================
    // LIST
    // =========================================================

     @isTest
    static void testBuildList_noTeam() {
        Date t = Date.today();

        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>{
                cycleMdt('OPEN', t.addDays(-10), t.addDays(10))
            };

        TeamReviewWrapper.ListResponse res = TeamReviewService.buildList(mgr(), null);

        System.assertEquals(false, res.success);
        System.assertEquals('You have no team members.', res.message);
    }

    @isTest
    static void testBuildList_fullTeam() {
        Date t = Date.today();
        Contact m = mgr();
        List<Contact> team = addEmployees(m.Id, 4);

        Quarterly_Review_Form__c submitted = form(team[0], m, 'OPEN', ST_SUBMITTED, null);
        Quarterly_Review_Form__c reviewed = form(team[1], m, 'OPEN', ST_REVIEWED, null);
        reviewed.Manager_Overall_Rating__c = 4;
        Quarterly_Review_Form__c draft = form(team[2], m, 'OPEN', 'Draft', null);

        insert new List<Quarterly_Review_Form__c>{ submitted, reviewed, draft };
        ai(reviewed.Id, 5);

        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>{
                cycleMdt('OPEN', t.addDays(-10), t.addDays(10)),
                cycleMdt('CLOSED', t.addDays(-100), t.addDays(-50))
            };

        TeamReviewWrapper.ListResponse res = TeamReviewService.buildList(m, null);

        System.assertEquals(true, res.success);
        System.assertEquals(4, res.reviews.size());
        System.assertEquals(4, res.summary.people);
        System.assertEquals(1, res.summary.waitingForRating);
        System.assertEquals(1, res.summary.rated);
        System.assertEquals(2, res.summary.formNotSubmitted);
        System.assertEquals('OPEN', res.cycle.name);
        System.assertEquals('OPEN label', res.cycle.label);
        System.assertEquals(true, res.cycle.ratingOpen);
        System.assertEquals(2, res.cycles.size());

        Map<Id, TeamReviewWrapper.ReviewRow> rows =
            new Map<Id, TeamReviewWrapper.ReviewRow>();

        for (TeamReviewWrapper.ReviewRow r : res.reviews) {
            rows.put(r.employeeId, r);
        }

        TeamReviewWrapper.ReviewRow r0 = rows.get(team[0].Id);
        System.assertEquals('SUBMITTED', r0.formStatus);
        System.assertEquals('REVIEW', r0.action);
        System.assertEquals(submitted.Id, r0.recordId);
        System.assertNotEquals(null, r0.submittedDate);
        System.assertEquals(null, r0.managerRating);

        TeamReviewWrapper.ReviewRow r1 = rows.get(team[1].Id);
        System.assertEquals('MANAGER_REVIEWED', r1.formStatus);
        System.assertEquals('VIEW', r1.action);
        System.assertEquals(4, r1.managerRating);
        System.assertEquals(5, r1.aiRating);
        System.assertEquals(4.5, r1.finalRating);

        TeamReviewWrapper.ReviewRow r2 = rows.get(team[2].Id);
        System.assertEquals('DRAFT', r2.formStatus);
        System.assertEquals('NONE', r2.action);

        TeamReviewWrapper.ReviewRow r3 = rows.get(team[3].Id);
        System.assertEquals('NOT_STARTED', r3.formStatus);
        System.assertEquals('NONE', r3.action);
        System.assertEquals(null, r3.recordId);
        System.assertEquals(null, r3.submittedDate);
        System.assertEquals(null, r3.aiRating);
    }

    @isTest
    static void testBuildList_closedWindowOnlyViews() {
        Date t = Date.today();
        Contact m = mgr();
        List<Contact> team = addEmployees(m.Id, 1);
        insert form(team[0], m, 'CLOSED', ST_SUBMITTED, null);

        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>{
                cycleMdt('CLOSED', t.addDays(-100), t.addDays(-50))
            };

        TeamReviewWrapper.ListResponse res = TeamReviewService.buildList(m, 'CLOSED');

        System.assertEquals(true, res.success);
        System.assertEquals(false, res.cycle.ratingOpen);
        System.assertEquals('VIEW', res.reviews[0].action);
        System.assertEquals(1, res.summary.waitingForRating);
    }

    // =========================================================
    // DETAIL
    // =========================================================

    @isTest
    static void testBuildDetail_validation() {
        Contact e = emp();
        Contact m = mgr();

        Quarterly_Review_Form__c otherManagers = form(m, e, 'OPEN', ST_SUBMITTED, null);
        Quarterly_Review_Form__c draft = form(e, m, 'DRAFTC', 'Draft', null);
        insert new List<Quarterly_Review_Form__c>{ otherManagers, draft };

        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>();
        TeamReviewService.testQuestions = questions();

        TeamReviewWrapper.DetailResponse res = TeamReviewService.buildDetail(m, null);
        System.assertEquals(false, res.success);
        System.assertEquals('Record Id is required.', res.message);

        res = TeamReviewService.buildDetail(m, otherManagers.Id);
        System.assertEquals(false, res.success);
        System.assertEquals('This review was not found in your team.', res.message);

        res = TeamReviewService.buildDetail(m, draft.Id);
        System.assertEquals(false, res.success);
        System.assertEquals('The employee has not submitted this review yet.', res.message);
    }

    @isTest
    static void testBuildDetail_success() {
        Date t = Date.today();
        Contact e = emp();
        Contact m = mgr();

        Quarterly_Review_Form__c open = form(e, m, 'OPEN', ST_SUBMITTED, answersJson());
        Quarterly_Review_Form__c closed = form(e, m, 'CLOSED', ST_REVIEWED, null);
        closed.Manager_Overall_Rating__c = 4;
        closed.Manager_Strengths__c = 'Ownership';
        closed.Manager_Areas_to_Improve__c = 'Estimation';
        closed.Manager_Comments__c = 'Keep going';

        Quarterly_Review_Form__c ghost = form(e, m, 'GHOST', ST_SUBMITTED, null);
        insert new List<Quarterly_Review_Form__c>{ open, closed, ghost };
        ai(closed.Id, 5);

        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>{
                cycleMdt('OPEN', t.addDays(-10), t.addDays(10)),
                cycleMdt('CLOSED', t.addDays(-100), t.addDays(-50))
            };

        TeamReviewService.testQuestions = questions();

        TeamReviewWrapper.DetailResponse res = TeamReviewService.buildDetail(m, open.Id);
        System.assertEquals(true, res.success);
        System.assertEquals('SUBMITTED', res.formStatus);
        System.assertEquals('OPEN label', res.cycleLabel);
        System.assertEquals(true, res.canSubmit);
        System.assertEquals(3, res.answers.size());
        System.assertEquals('Rating', res.answers[0].questionType);
        System.assertEquals('Section A', res.answers[0].sectionTitle);
        System.assertEquals('Text', res.answers[1].questionType);
        System.assertEquals(null, res.answers[2].questionType);
        System.assertEquals(null, res.answers[2].sectionTitle);
        System.assertEquals(null, res.finalRating);
        System.assertNotEquals(null, res.submittedDate);

        res = TeamReviewService.buildDetail(m, closed.Id);
        System.assertEquals(true, res.success);
        System.assertEquals('MANAGER_REVIEWED', res.formStatus);
        System.assertEquals(false, res.canSubmit);
        System.assertEquals(4, res.managerReview.managerRating);
        System.assertEquals('Ownership', res.managerReview.strengths);
        System.assertEquals('Estimation', res.managerReview.areasToImprove);
        System.assertEquals('Keep going', res.managerReview.comments);
        System.assertEquals(5, res.aiRating);
        System.assertEquals(4.5, res.finalRating);
        System.assertEquals(0, res.answers.size());

        res = TeamReviewService.buildDetail(m, ghost.Id);
        System.assertEquals(true, res.success);
        System.assertEquals('GHOST', res.cycleLabel);
        System.assertEquals(null, res.ratingLastDate);
        System.assertEquals(false, res.canSubmit);
        System.assertEquals(0, res.answers.size());
    }

    // =========================================================
    // SUBMIT_RATING
    // =========================================================

    @isTest
    static void testSubmitRating_allPaths() {
        Date t = Date.today();
        Contact e = emp();
        Contact m = mgr();

        Quarterly_Review_Form__c ok = form(e, m, 'RC_OK', ST_SUBMITTED, null);
        Quarterly_Review_Form__c none = form(e, m, 'RC_NONE', ST_SUBMITTED, null);
        Quarterly_Review_Form__c closed = form(e, m, 'RC_CLOSED', ST_SUBMITTED, null);
        Quarterly_Review_Form__c other = form(m, e, 'RC_OK', ST_SUBMITTED, null);

        insert new List<Quarterly_Review_Form__c>{ ok, none, closed, other };
        ai(ok.Id, 5);

        TeamReviewService.testToday = t;
        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>{
                rc('RC_OK', t.addDays(-10), t.addDays(-5), t.addDays(10)),
                rc('RC_CLOSED', t.addDays(-30), t.addDays(-20), t.addDays(-1))
            };

        TeamReviewWrapper.TeamRequest req = new TeamReviewWrapper.TeamRequest();

        TeamReviewWrapper.RatingResponse res = TeamReviewService.submitRating(m, req);
        System.assertEquals(false, res.success);
        System.assertEquals('Record Id is required.', res.message);

        req.recordId = other.Id;
        res = TeamReviewService.submitRating(m, req);
        System.assertEquals('This review was not found in your team.', res.message);

        req.recordId = none.Id;
        res = TeamReviewService.submitRating(m, req);
        System.assertEquals('The rating window is not open right now.', res.message);

        req.recordId = closed.Id;
        res = TeamReviewService.submitRating(m, req);
        System.assertEquals('The rating window is not open right now.', res.message);

        req.recordId = ok.Id;
        req.managerRating = null;
        res = TeamReviewService.submitRating(m, req);
        System.assertEquals(false, res.success);
        System.assertEquals('Overall rating must be between 1 and 5.', res.message);
        System.assertEquals(null, res.formStatus);

        req.managerRating = 4;
        req.strengths = 'Ownership';
        req.areasToImprove = 'Estimation';
        req.comments = 'Keep going';

        res = TeamReviewService.submitRating(m, req);
        System.assertEquals(true, res.success);
        System.assertEquals('Done', res.message);
        System.assertEquals('MANAGER_REVIEWED', res.formStatus);
        System.assertEquals(4, res.managerRating);
        System.assertEquals(4.5, res.finalRating);
        System.assertEquals(ST_REVIEWED, reload(ok.Id).Review_Status__c);
    }

    // =========================================================
    // CYCLE LOOKUPS
    // =========================================================

    @isTest
    static void testGetOpenCycleAndManagerCycle() {
        Date t = Date.today();

        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>{
                rc('A', t.addDays(-10), t.addDays(-5), t.addDays(5)),
                rc('B', t.addDays(-2), t.addDays(3), t.addDays(8))
            };

        TeamReviewService.testToday = t;
        System.assertEquals('B', TeamReviewService.getOpenCycle().DeveloperName);
        System.assertEquals('A', TeamReviewService.getManagerCycle().DeveloperName);

        TeamReviewService.testToday = t.addDays(30);
        System.assertEquals(null, TeamReviewService.getOpenCycle());
        System.assertEquals(null, TeamReviewService.getManagerCycle());
    }

    // Seams left empty: runs the real Custom Metadata / ReviewCycleResolver code paths
    @isTest
    static void testRealMetadataPaths() {
        System.assertNotEquals(null, TeamReviewService.getStartedCycles());
        TeamReviewService.getOpenCycle();
        TeamReviewService.getManagerCycle();
        System.assertNotEquals(null, TeamReviewService.getQuestions(ROLE));

        Contact e = emp();
        Contact m = mgr();
        insert form(e, m, 'SMOKE', ST_SUBMITTED, answersJson());

        UserDataWrapper.ReviewResponse res = new UserDataWrapper.ReviewResponse();
        TeamReviewService.fillManagerReviews(m, openRc('SMOKE'), res);
        System.assertEquals(1, res.managerReviews.size());
    }

    // =========================================================
    // QUESTIONS / ELIGIBILITY
    // =========================================================

    @isTest
    static void testGetQuestions() {
        TeamReviewService.testQuestions = questions();

        List<Review_Question__mdt> forRole = TeamReviewService.getQuestions(ROLE);
        System.assertEquals(3, forRole.size());
        System.assertEquals('Q_RATING', forRole[0].DeveloperName);
        System.assertEquals('Q_TEXT', forRole[1].DeveloperName);
        System.assertEquals('Q_DEV', forRole[2].DeveloperName);

        System.assertEquals(3, TeamReviewService.getQuestions(ROLE.toUpperCase()).size());
        System.assertEquals(2, TeamReviewService.getQuestions(null).size());
    }

    @isTest
    static void testIsReviewEligible() {
        TeamReviewService.testQuestions = questions();
        Id empId = emp().Id;
        Date t = Date.today();
        ReviewCycleResolver.ReviewCycle cycle = openRc('RC_ELIG');

        System.assertEquals(false, TeamReviewService.isReviewEligible(
            withRole(empId, null, ROLE, 'Active', t.addDays(-100)), null));

        System.assertEquals(false, TeamReviewService.isReviewEligible(
            withRole(empId, null, ROLE, 'Inactive', t.addDays(-100)), cycle));

        System.assertEquals(false, TeamReviewService.isReviewEligible(
            withRole(empId, null, ROLE, 'Active', null), cycle));

        System.assertEquals(false, TeamReviewService.isReviewEligible(
            withRole(empId, null, ROLE, 'Active', t), cycle));

        System.assertEquals(false, TeamReviewService.isReviewEligible(
            withRole(empId, null, 'Intern', 'Active', t.addDays(-100)), cycle));
    }

    // =========================================================
    // EMPLOYEE REVIEW FORM
    // =========================================================

    @isTest
    static void testGetReviewRecord() {
        System.assertEquals(null, TeamReviewService.getReviewRecord(emp().Id, 'NOPE'));

        Quarterly_Review_Form__c f = form(emp(), mgr(), 'REC_C', ST_SUBMITTED, null);
        insert f;

        System.assertEquals(f.Id, TeamReviewService.getReviewRecord(emp().Id, 'REC_C').Id);
    }

    @isTest
    static void testFillReviewForm() {
        TeamReviewService.testQuestions = questions();
        Contact c = withRole(emp().Id, mgr().Id, ROLE, 'Active', Date.today());
        ReviewCycleResolver.ReviewCycle cycle = openRc('RC_FORM');

        UserDataWrapper.ReviewResponse res = new UserDataWrapper.ReviewResponse();
        TeamReviewService.fillReviewForm(c, cycle, res);

        System.assertEquals('NOT_STARTED', res.status);
        System.assertEquals('RC_FORM label', res.cycleLabel);
        System.assertEquals(cycle.Form_Last_Date, res.lastDate);
        System.assertEquals(null, res.recordId);
        //System.assertEquals(3, res.questions.size());
        System.assertEquals('Q_RATING', res.questions[0].id);
        System.assertEquals('Rate the quarter', res.questions[0].text);
        System.assertEquals('Rating', res.questions[0].type);
        System.assertEquals('Section A', res.questions[0].section);

        Quarterly_Review_Form__c draft = form(emp(), mgr(), 'RC_FORM', 'Draft', null);
        insert draft;

        res = new UserDataWrapper.ReviewResponse();
        TeamReviewService.fillReviewForm(c, cycle, res);
        System.assertEquals('DRAFT', res.status);
        System.assertEquals(draft.Id, res.recordId);
        System.assert(res.savedAnswers == null || res.savedAnswers.isEmpty());

        draft.Answers_JSON__c = answersJson();
        update draft;

        res = new UserDataWrapper.ReviewResponse();
        TeamReviewService.fillReviewForm(c, cycle, res);
        System.assertEquals(3, res.savedAnswers.size());
    }

    @isTest
    static void testSaveReview_submitStraightAway() {
        TeamReviewService.testQuestions = questions();
        Contact c = withRole(emp().Id, mgr().Id, 'Intern', 'Active', Date.today());

        String err = TeamReviewService.saveReview(c, openRc('RC_DIRECT'),
            new List<UserDataWrapper.ReviewAnswer>{
                ans('Q_RATING', 3, 'fine', null),
                ans('Q_TEXT', null, null, 'Did the work')
            }, true);

        System.assertEquals(null, err);
        System.assertEquals(ST_SUBMITTED,
            TeamReviewService.getReviewRecord(c.Id, 'RC_DIRECT').Review_Status__c);
    }

    @isTest
    static void testClearDraft() {
        TeamReviewService.testQuestions = questions();
        Contact c = withRole(emp().Id, mgr().Id, ROLE, 'Active', Date.today());
        ReviewCycleResolver.ReviewCycle cycle = openRc('RC_CLEAR');

        System.assertEquals(null, TeamReviewService.clearDraft(c, cycle));

        TeamReviewService.saveReview(c, cycle, null, false);
        System.assertNotEquals(null, TeamReviewService.getReviewRecord(c.Id, 'RC_CLEAR'));

        System.assertEquals(null, TeamReviewService.clearDraft(c, cycle));
        System.assertEquals(null, TeamReviewService.getReviewRecord(c.Id, 'RC_CLEAR'));
    }

    @isTest
    static void testFillMyRatings() {
        Contact e = emp();
        Contact m = mgr();

        Quarterly_Review_Form__c first = form(e, m, 'RC1', ST_REVIEWED, null);
        first.Manager_Overall_Rating__c = 4;
        first.Manager_Rated_Date__c = System.now().addDays(-2);

        Quarterly_Review_Form__c second = form(e, m, 'RC2', ST_REVIEWED, null);
        second.Manager_Overall_Rating__c = 5;
        second.Manager_Rated_Date__c = System.now().addDays(-1);

        Quarterly_Review_Form__c unknown = form(e, m, 'GHOST', ST_REVIEWED, null);
        unknown.Manager_Overall_Rating__c = 2;
        unknown.Manager_Rated_Date__c = System.now();

        Quarterly_Review_Form__c pending = form(e, m, 'RC3', ST_SUBMITTED, null);
        insert new List<Quarterly_Review_Form__c>{ first, second, unknown, pending };

        Date t = Date.today();
        TeamReviewService.testResolved =
            new List<ReviewCycleResolver.ReviewCycle>{
                rc('RC1', t.addDays(-90), t.addDays(-80), t.addDays(-70)),
                rc('RC2', t.addDays(-60), t.addDays(-50), t.addDays(-40)),
                rc('RC3', t.addDays(-10), t.addDays(5), t.addDays(10))
            };

        UserDataWrapper.ReviewResponse res = new UserDataWrapper.ReviewResponse();
        TeamReviewService.fillMyRatings(e, res);

        System.assertEquals(2, res.myRatings.size());
        System.assertEquals('RC1', res.myRatings[0].cycleName);
        System.assertEquals('RC1 label', res.myRatings[0].cycleLabel);
        System.assertEquals(4, res.myRatings[0].managerRating);
        System.assertEquals(Date.today().addDays(-1), res.myRatings[0].periodEnd);
        System.assertEquals('RC2', res.myRatings[1].cycleName);
        System.assertEquals(5, res.myRatings[1].managerRating);
    }

    // =========================================================
    // MANAGER REVIEW
    // =========================================================

    @isTest
    static void testIsManagerEligible() {
        Contact m = mgr();
        ReviewCycleResolver.ReviewCycle cycle = openRc('RC_MGR');

        System.assertEquals(false, TeamReviewService.isManagerEligible(m, null));

        System.assertEquals(false, TeamReviewService.isManagerEligible(
            withRole(m.Id, null, null, 'Inactive', Date.today()), cycle));

        System.assertEquals(false, TeamReviewService.isManagerEligible(m, cycle));

        addEmployees(m.Id, 1);
        System.assertEquals(true, TeamReviewService.isManagerEligible(m, cycle));
    }

    @isTest
    static void testFillManagerReviews() {
        Contact m = mgr();
        List<Contact> team = addEmployees(m.Id, 3);

        Quarterly_Review_Form__c submitted = form(team[0], m, 'RC_LIST', ST_SUBMITTED, answersJson());
        Quarterly_Review_Form__c reviewed = form(team[1], m, 'RC_LIST', ST_REVIEWED, null);
        reviewed.Manager_Overall_Rating__c = 4;
        reviewed.Manager_Strengths__c = 'Ownership';
        reviewed.Manager_Areas_to_Improve__c = 'Estimation';
        reviewed.Manager_Comments__c = 'Keep going';

        Quarterly_Review_Form__c draft = form(team[2], m, 'RC_LIST', 'Draft', null);
        insert new List<Quarterly_Review_Form__c>{ submitted, reviewed, draft };

        TeamReviewService.testQuestions = questions();
        ReviewCycleResolver.ReviewCycle cycle = openRc('RC_LIST');

        UserDataWrapper.ReviewResponse res = new UserDataWrapper.ReviewResponse();
        TeamReviewService.fillManagerReviews(m, cycle, res);

        System.assertEquals('RC_LIST label', res.cycleLabel);
        System.assertEquals(cycle.Rating_Last_Date, res.lastDate);
        System.assertEquals(2, res.managerReviews.size());

        UserDataWrapper.ManagerReviewItem i0 = res.managerReviews[0];
        System.assertEquals(submitted.Id, i0.recordId);
        System.assertEquals('SUBMITTED', i0.status);
        System.assertEquals(3, i0.answers.size());
        System.assertEquals('Rating', i0.answers[0].questionType);
        System.assertEquals(null, i0.answers[2].questionType);

        UserDataWrapper.ManagerReviewItem i1 = res.managerReviews[1];
        System.assertEquals('MANAGER_REVIEWED', i1.status);
        System.assertEquals(4, i1.managerRating);
        System.assertEquals('Ownership', i1.strengths);
        System.assertEquals('Estimation', i1.areasToImprove);
        System.assertEquals('Keep going', i1.comments);
    }

    @isTest
    static void testSubmitManagerReview_allPaths() {
        Contact m = mgr();
        List<Contact> team = addEmployees(m.Id, 3);

        Quarterly_Review_Form__c submitted = form(team[0], m, 'RC_SUB', ST_SUBMITTED, null);
        Quarterly_Review_Form__c reviewed = form(team[1], m, 'RC_SUB', ST_REVIEWED, null);
        Quarterly_Review_Form__c draft = form(team[2], m, 'RC_SUB', 'Draft', null);
        Quarterly_Review_Form__c otherCycle = form(team[0], m, 'RC_OTHER', ST_SUBMITTED, null);

        insert new List<Quarterly_Review_Form__c>{ submitted, reviewed, draft, otherCycle };

        ReviewCycleResolver.ReviewCycle cycle = openRc('RC_SUB');
        UserDataWrapper.ReviewRequest req = new UserDataWrapper.ReviewRequest();

        System.assertEquals('Record Id is required.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.recordId = otherCycle.Id;
        System.assertEquals('This review was not found in your team.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.recordId = reviewed.Id;
        System.assertEquals('You have already reviewed this record. It cannot be changed.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.recordId = draft.Id;
        System.assertEquals('The employee has not submitted this review yet.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.recordId = submitted.Id;
        req.managerRating = null;
        System.assertEquals('Overall rating must be between 1 and 5.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.managerRating = 0;
        System.assertEquals('Overall rating must be between 1 and 5.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.managerRating = 6;
        System.assertEquals('Overall rating must be between 1 and 5.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.managerRating = 4;
        System.assertEquals('Strengths and areas to improve are required.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.strengths = 'Ownership';
        System.assertEquals('Strengths and areas to improve are required.',
            TeamReviewService.submitManagerReview(m, cycle, req));

        req.areasToImprove = 'Estimation';
        req.comments = 'Keep going';
        System.assertEquals(null, TeamReviewService.submitManagerReview(m, cycle, req));

        Quarterly_Review_Form__c saved = reload(submitted.Id);
        System.assertEquals(ST_REVIEWED, saved.Review_Status__c);
        System.assertEquals(4, saved.Manager_Overall_Rating__c);
        System.assertEquals('Ownership', saved.Manager_Strengths__c);
        System.assertEquals('Estimation', saved.Manager_Areas_to_Improve__c);
        System.assertEquals('Keep going', saved.Manager_Comments__c);
        System.assertNotEquals(null, saved.Manager_Rated_Date__c);

        System.assertEquals('You have already reviewed this record. It cannot be changed.',
            TeamReviewService.submitManagerReview(m, cycle, req));
    }
}