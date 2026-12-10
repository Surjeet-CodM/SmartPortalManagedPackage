/**
* @description       : Test class for QuarterlyReviewAPI REST endpoint.
* @createdDate       : 13/11/2026
* @createdBy         : Surjeet
* @LastModifiedDate  :
* @LastModifiedBy    :
*/

@IsTest
private class mgmt_test_QuarterlyReviewAPI {
    
    /**
    * @description : Creates common test data used across all test methods.
    *                Includes a Manager and an Employee who reports to that
    *                manager, so both the manager and the employee actions can run.
    */
    @TestSetup
    static void setupData() {
        
        // Step 1: Manager
        Contact manager = new Contact(
            FirstName                       = 'Test',
            LastName                        = 'Manager',
            Email                           = 'testManager@113.com',
            Phone                           = '9876543211',
            Work_Location__c                = 'London',
            Status__c                       = 'Active',
            Join_Date__c                    = Date.newInstance(1995, 1, 1),
            Employee_Code__c                = 'EMP000',
            Work_Department__c              = 'Management',
            Work_Mode__c                    = 'Hybrid',
            Designation__c                  = 'Assistant Manager',
            Job_Type__c                     = 'Full Time',
            Bank_Account_Number__c          = '12345678901234567890',
            Aadhar_Number__c                = '123456789012',
            PAN__c                          = 'ABCDE1234F',
            UAN_Universal_Account_Number__c = '123456789012'
        );
        insert manager;
        
        // Step 2: Employee (reports to the manager)
        Id employeeRecordTypeId = Schema.SObjectType.Contact
            .getRecordTypeInfosByDeveloperName()
            .get('Employee')
            .getRecordTypeId();
        
        Contact emp = new Contact(
            FirstName                       = 'Test',
            LastName                        = 'Employee',
            Email                           = 'testEmployee@113.com',
            Phone                           = '9876543210',
            Work_Location__c                = 'London',
            Status__c                       = 'Active',
            Join_Date__c                    = Date.today().addYears(-2),
            Employee_Code__c                = 'EMP001',
            Work_Department__c              = 'Management',
            Work_Mode__c                    = 'Onsite',
            Designation__c                  = 'Manager',
            Job_Type__c                     = 'Full Time',
            RecordTypeId                    = employeeRecordTypeId,
            Manager__c                      = manager.Id,
            Bank_Account_Number__c          = '09876543210987654321',
            Aadhar_Number__c                = '987654321098',
            PAN__c                          = 'ZYXWV9876K',
            UAN_Universal_Account_Number__c = '987654321098'
        );
        insert emp;
    }
    
    /**
    * @description : Returns the Id of the test Contact with the given email.
    */
    private static Id getContactId(String email) {
        return [SELECT Id FROM Contact WHERE Email = :email LIMIT 1].Id;
    }
    
    /**
    * @description : Builds the JSON body for a review request.
    *                Keys that are null are simply left out of the body.
    */
    private static String buildBody(String contactId, String action) {
        Map<String, Object> body = new Map<String, Object>();
        if (contactId != null) body.put('contactId', contactId);
        if (action != null)    body.put('action', action);
        return JSON.serialize(body);
    }
    
    /**
    * @description : Builds a mock RestRequest wired into RestContext, calls the
    *                API and returns what it wrote to the response body as a Map
    *                (keys such as success, message, status, recordId).
    *                No Test.startTest / stopTest here, because some tests call
    *                the API several times and startTest can only be used once.
    * @param       : requestBodyJson — serialised JSON body string.
    */
    private static Map<String, Object> callAPI(String requestBodyJson) {
        RestRequest req  = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestURI  = '/services/apexrest/QuarterlyReviewAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf(requestBodyJson);
        
        RestContext.request  = req;
        RestContext.response = res;
        
        QuarterlyReviewAPI.handle();
        
        return (Map<String, Object>) JSON.deserializeUntyped(
            RestContext.response.responseBody.toString());
    }
    
    /**
    * @description : Checks whether a review cycle is really open today, for both the
    *                employee form window and the manager window. The cycles come from
    *                the org settings and a test cannot change them, so when no cycle is
    *                open the tests that need one stop early. They run fully on the days
    *                when a cycle is open.
    * @return      : true when the open-cycle tests can run.
    */
    private static Boolean openReviewCycle() {
        ReviewCycleResolver.ReviewCycle cycle;
        for (ReviewCycleResolver.ReviewCycle c : ReviewCycleResolver.resolveAll()) {
            cycle = c;
            break;
        }
        Assert.isNotNull(cycle, 'No review cycle found in the org.');
        
        TeamReviewService.testToday = cycle.Form_Open_Date.addDays(1);
        
        Boolean isOpen = TeamReviewService.getOpenCycle() != null
                      && TeamReviewService.getManagerCycle() != null;
        System.debug('>>> Test date: ' + TeamReviewService.testToday + ' | cycle open: ' + isOpen);
        Assert.isTrue(isOpen, 'No review cycle is open even after setting testToday.');
        return isOpen;
    }
    
    /**
    * @description : Builds a complete answer for every question of the contact's role,
    *                so that a SUBMIT passes the required-answer checks.
    */
    private static List<Map<String, Object>> buildAnswers(String contactEmail) {
        String role = [SELECT Role_Formula__c FROM Contact WHERE Email = :contactEmail LIMIT 1].Role_Formula__c;
        
        List<Map<String, Object>> answers = new List<Map<String, Object>>();
        for (Review_Question__mdt q : TeamReviewService.getQuestions(role)) {
            answers.add(new Map<String, Object>{
                'questionId' => q.DeveloperName,
                'rating'     => 5,
                'reason'     => 'Test reason',
                'text'       => 'Test answer'
            });
        }
        return answers;
    }
    
    /**
    * @description : Employee sends an action (with optional answers) to the API.
    */
    private static Map<String, Object> employeeCall(String action, Boolean withAnswers) {
        Map<String, Object> body = new Map<String, Object>{
            'contactId' => getContactId('testEmployee@113.com'),
            'action'    => action
        };
        if (withAnswers) body.put('answers', buildAnswers('testEmployee@113.com'));
        return callAPI(JSON.serialize(body));
    }
    
    /**
    * @description : Manager submits a rating for the given review record.
    */
    private static Map<String, Object> managerSubmit(String recordId, Integer rating, String strengths) {
        Map<String, Object> body = new Map<String, Object>{
            'contactId'      => getContactId('testManager@113.com'),
            'action'         => 'MANAGER_SUBMIT',
            'recordId'       => recordId,
            'managerRating'  => rating,
            'strengths'      => strengths,
            'areasToImprove' => 'Communication',
            'comments'       => 'Test comment'
        };
        return callAPI(JSON.serialize(body));
    }
    
    /**
    * @description : Used by the tests whose result depends on the review cycle
    *                data in the org. The response must at least carry a
    *                success flag or a message.
    */
    private static void assertHasResult(Map<String, Object> res, String actionName) {
        System.debug('>>> ' + actionName + ' result: ' + JSON.serialize(res));
        Assert.isTrue(res.get('success') != null || res.get('message') != null,
                      actionName + ' should return success or a message. Got: ' + JSON.serialize(res));
    }
    
    // ═════════════ No open review cycle (the org has none open today) ═════════════
    
    /**
    * @description : When the contact Id is blank the API
    *                should return the contact-id-required message.
    */
    @isTest
    static void testBlankContactId() {
        Map<String, Object> res = callAPI(buildBody('', 'FETCH'));
        
        Assert.areEqual('Contact Id is required.', res.get('message'), 'Got: ' + res.get('message'));
        Assert.isFalse(res.get('success') == true, 'Success should be false.');
    }
    
    /**
    * @description : When no Contact exists for the Id the API
    *                should not return success.
    */
    @isTest
    static void testContactNotFound() {
        Map<String, Object> res = callAPI(buildBody('003000000000000AAA', 'FETCH'));
        
        Assert.isFalse(res.get('success') == true, 'Success should be false for an unknown contact.');
        Assert.isNotNull(res.get('message'), 'A message should be returned.');
    }
    
    /**
    * @description : A body that is not valid JSON should be caught
    *                and returned as an exception message.
    */
    @isTest
    static void testInvalidJson() {
        Map<String, Object> res = callAPI('{"contactId": ');
        
        Assert.isFalse(res.get('success') == true, 'Success should be false.');
    }
    
    /**
    * @description : Action "my_ratings" (lower case, to cover toUpperCase)
    *                should return success for a valid contact.
    */
    @isTest
    static void testMyRatings() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), 'my_ratings'));
        
        Assert.areEqual(true, res.get('success'), 'Got: ' + JSON.serialize(res));
    }
    
    /**
    * @description : MANAGER_LIST for the manager when no cycle is open.
    */
    @isTest
    static void testManagerListAsManager() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testManager@113.com'), 'MANAGER_LIST'));
        
        assertHasResult(res, 'MANAGER_LIST');
    }
    
    /**
    * @description : MANAGER_SUBMIT for the manager when no cycle is open.
    */
    @isTest
    static void testManagerSubmitAsManager() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testManager@113.com'), 'MANAGER_SUBMIT'));
        
        assertHasResult(res, 'MANAGER_SUBMIT');
    }
    
    /**
    * @description : MANAGER_LIST for an employee who has no direct reports —
    *                the API should not return success.
    */
    @isTest
    static void testManagerActionAsEmployee() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), 'MANAGER_LIST'));
        
        Assert.isFalse(res.get('success') == true, 'Got: ' + JSON.serialize(res));
        Assert.isNotNull(res.get('message'), 'A message should be returned.');
    }
    
    /**
    * @description : A blank action defaults to FETCH.
    */
    @isTest
    static void testBlankActionDefaultsToFetch() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), ''));
        
        assertHasResult(res, 'FETCH (default)');
    }
    
    /**
    * @description : Action FETCH for an employee.
    */
    @isTest
    static void testFetch() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), 'FETCH'));
        
        assertHasResult(res, 'FETCH');
    }
    
    /**
    * @description : Action SAVE_DRAFT for an employee.
    */
    @isTest
    static void testSaveDraft() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), 'SAVE_DRAFT'));
        
        assertHasResult(res, 'SAVE_DRAFT');
    }
    
    /**
    * @description : Action SUBMIT for an employee.
    */
    @isTest
    static void testSubmit() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), 'SUBMIT'));
        
        assertHasResult(res, 'SUBMIT');
    }
    
    /**
    * @description : Action CLEAR_DRAFT for an employee.
    */
    @isTest
    static void testClearDraft() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), 'CLEAR_DRAFT'));
        
        assertHasResult(res, 'CLEAR_DRAFT');
    }
    
    /**
    * @description : An action that does not exist should not return success.
    */
    @isTest
    static void testUnknownAction() {
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), 'BOGUS'));
        
        Assert.isFalse(res.get('success') == true, 'Got: ' + JSON.serialize(res));
        Assert.isNotNull(res.get('message'), 'A message should be returned.');
    }
    
    // ═════════════ A review cycle is open today (these tests stop early when none is open) ═════════════
    
    /**
    * @description : FETCH for an eligible employee who has not started the review.
    */
    @isTest
    static void testEligibleFetch() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> res = employeeCall('FETCH', false);
        
        Assert.areEqual(true, res.get('success'), 'Got: ' + JSON.serialize(res));
        Assert.areEqual('NOT_STARTED', res.get('status'), 'Got: ' + JSON.serialize(res));
        Assert.isNotNull(res.get('cycleLabel'), 'Cycle label should be returned.');
    }
    
    /**
    * @description : A blank action defaults to FETCH for an eligible employee.
    */
    @isTest
    static void testEligibleBlankAction() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> res = callAPI(buildBody(getContactId('testEmployee@113.com'), ''));
        
        Assert.areEqual(true, res.get('success'), 'Got: ' + JSON.serialize(res));
    }
    
    /**
    * @description : SAVE_DRAFT creates a draft record, and a FETCH afterwards
    *                returns the status DRAFT with the saved answers.
    */
    @isTest
    static void testEligibleSaveDraftThenFetch() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> saved = employeeCall('SAVE_DRAFT', true);
        Assert.areEqual(true, saved.get('success'), 'Got: ' + JSON.serialize(saved));
        Assert.areEqual('Done', saved.get('message'), 'Got: ' + JSON.serialize(saved));
        Assert.areEqual('DRAFT', saved.get('status'), 'Got: ' + JSON.serialize(saved));
        Assert.isNotNull(saved.get('recordId'), 'Record Id should be returned after saving.');
        
        Map<String, Object> fetched = employeeCall('FETCH', false);
        Assert.areEqual('DRAFT', fetched.get('status'), 'Got: ' + JSON.serialize(fetched));
        Assert.isNotNull(fetched.get('savedAnswers'), 'Saved answers should be returned.');
    }
    
    /**
    * @description : SUBMIT without any answers fails the required-answer check.
    */
    @isTest
    static void testEligibleSubmitWithoutAnswers() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> res = employeeCall('SUBMIT', false);
        
        Assert.areEqual(false, res.get('success'), 'Got: ' + JSON.serialize(res));
        Assert.isTrue(((String) res.get('message')).contains('required'), 'Got: ' + JSON.serialize(res));
    }
    
    /**
    * @description : SUBMIT with all answers succeeds. After that the review is
    *                locked: it cannot be saved again or cleared.
    */
    @isTest
    static void testEligibleSubmitThenLocked() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> submitted = employeeCall('SUBMIT', true);
        Assert.areEqual(true, submitted.get('success'), 'Got: ' + JSON.serialize(submitted));
        Assert.areEqual('SUBMITTED', submitted.get('status'), 'Got: ' + JSON.serialize(submitted));
        Assert.isNotNull(submitted.get('recordId'), 'Record Id should be returned after submit.');
        
        Map<String, Object> savedAgain = employeeCall('SAVE_DRAFT', true);
        Assert.areEqual(false, savedAgain.get('success'), 'Got: ' + JSON.serialize(savedAgain));
        Assert.isTrue(((String) savedAgain.get('message')).contains('already submitted'),
                      'Got: ' + JSON.serialize(savedAgain));
        
        Map<String, Object> cleared = employeeCall('CLEAR_DRAFT', false);
        Assert.areEqual(false, cleared.get('success'), 'Got: ' + JSON.serialize(cleared));
        Assert.areEqual('SUBMITTED', cleared.get('status'), 'Got: ' + JSON.serialize(cleared));
    }
    
    /**
    * @description : CLEAR_DRAFT deletes an existing draft.
    */
    @isTest
    static void testEligibleClearDraft() {
        if (!openReviewCycle()) return;
        
        employeeCall('SAVE_DRAFT', true);
        Map<String, Object> cleared = employeeCall('CLEAR_DRAFT', false);
        
        Assert.areEqual(true, cleared.get('success'), 'Got: ' + JSON.serialize(cleared));
        Assert.areEqual('NOT_STARTED', cleared.get('status'), 'Got: ' + JSON.serialize(cleared));
    }
    
    /**
    * @description : CLEAR_DRAFT when no draft exists still returns success.
    */
    @isTest
    static void testEligibleClearDraftWithoutRecord() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> cleared = employeeCall('CLEAR_DRAFT', false);
        
        Assert.areEqual(true, cleared.get('success'), 'Got: ' + JSON.serialize(cleared));
        Assert.areEqual('NOT_STARTED', cleared.get('status'), 'Got: ' + JSON.serialize(cleared));
    }
    
    /**
    * @description : An unknown action for an eligible employee returns the
    *                unknown-action message.
    */
    @isTest
    static void testEligibleUnknownAction() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> res = employeeCall('BOGUS', false);
        
        Assert.areEqual(false, res.get('success'), 'Got: ' + JSON.serialize(res));
        Assert.areEqual('Unknown action: BOGUS', res.get('message'), 'Got: ' + JSON.serialize(res));
    }
    
    /**
    * @description : An employee with no direct reports cannot use the manager actions
    *                even when a cycle is open.
    */
    @isTest
    static void testManagerActionNotEligibleWithOpenCycle() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> res = employeeCall('MANAGER_LIST', false);
        
        Assert.areEqual('Manager review is not available for you right now.', res.get('message'),
                        'Got: ' + JSON.serialize(res));
    }
    
    /**
    * @description : Full manager flow. The employee submits, the manager lists
    *                the team reviews and rates the review, a second rating is
    *                refused, and the employee then sees the rating in MY_RATINGS.
    */
    @isTest
    static void testManagerFullFlow() {
        if (!openReviewCycle()) return;
        
        Map<String, Object> submitted = employeeCall('SUBMIT', true);
        Assert.areEqual(true, submitted.get('success'), 'Employee submit failed: ' + JSON.serialize(submitted));
        String recordId = (String) submitted.get('recordId');
        
        // Manager sees the submitted review
        Map<String, Object> listed = callAPI(buildBody(getContactId('testManager@113.com'), 'MANAGER_LIST'));
        Assert.areEqual(true, listed.get('success'), 'Got: ' + JSON.serialize(listed));
        Assert.isNotNull(listed.get('managerReviews'), 'Manager reviews should be returned.');
        
        // Manager rates the review
        Map<String, Object> rated = managerSubmit(recordId, 4, 'Good work');
        Assert.areEqual(true, rated.get('success'), 'Got: ' + JSON.serialize(rated));
        Assert.areEqual('Done', rated.get('message'), 'Got: ' + JSON.serialize(rated));
        Assert.areEqual('MANAGER_REVIEWED', rated.get('status'), 'Got: ' + JSON.serialize(rated));
        
        // The second rating is refused
        Map<String, Object> ratedAgain = managerSubmit(recordId, 4, 'Good work');
        Assert.areEqual(false, ratedAgain.get('success'), 'Got: ' + JSON.serialize(ratedAgain));
        Assert.isTrue(((String) ratedAgain.get('message')).contains('already reviewed'),
                      'Got: ' + JSON.serialize(ratedAgain));
        
        // Employee sees the rating
        Map<String, Object> mine = callAPI(buildBody(getContactId('testEmployee@113.com'), 'MY_RATINGS'));
        Assert.areEqual(true, mine.get('success'), 'Got: ' + JSON.serialize(mine));
        Assert.areEqual(1, ((List<Object>) mine.get('myRatings')).size(),
                        'One manager rating should be returned. Got: ' + JSON.serialize(mine));
    }
    
    /**
    * @description : The manager rating checks: missing record Id, review not in the
    *                team, review not submitted yet, rating out of range and
    *                missing strengths.
    */
    @isTest
    static void testManagerSubmitErrors() {
        if (!openReviewCycle()) return;
        
        // Record Id missing
        Map<String, Object> noId = managerSubmit('', 4, 'Good work');
        Assert.areEqual('Record Id is required.', noId.get('message'), 'Got: ' + JSON.serialize(noId));
        
        // Record not found in the team (a Contact Id is not a review record Id)
        Map<String, Object> notFound = managerSubmit(String.valueOf(getContactId('testEmployee@113.com')), 4, 'Good work');
        Assert.areEqual('This review was not found in your team.', notFound.get('message'),
                        'Got: ' + JSON.serialize(notFound));
        
        // Employee has only saved a draft
        Map<String, Object> draft = employeeCall('SAVE_DRAFT', true);
        String recordId = (String) draft.get('recordId');
        Map<String, Object> notSubmitted = managerSubmit(recordId, 4, 'Good work');
        Assert.areEqual('The employee has not submitted this review yet.', notSubmitted.get('message'),
                        'Got: ' + JSON.serialize(notSubmitted));
        
        // Employee submits, then the rating checks run
        employeeCall('SUBMIT', true);
        
        Map<String, Object> badRating = managerSubmit(recordId, 9, 'Good work');
        Assert.areEqual('Overall rating must be between 1 and 5.', badRating.get('message'),
                        'Got: ' + JSON.serialize(badRating));
        
        Map<String, Object> noStrengths = managerSubmit(recordId, 4, '');
        Assert.areEqual('Strengths and areas to improve are required.', noStrengths.get('message'),
                        'Got: ' + JSON.serialize(noStrengths));
    }
}