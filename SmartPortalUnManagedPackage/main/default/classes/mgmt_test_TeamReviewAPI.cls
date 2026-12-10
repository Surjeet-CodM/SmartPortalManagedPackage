/**
 * @description test class for TeamReviewAPI.
 * @createdDate - 17/11/2026
 * @createdBy - Surjeet
 *
 */
@isTest
public class mgmt_test_TeamReviewAPI {

    private static final String CYCLE = 'API_CYCLE';

    @TestSetup
    static void setupTestData() {
        Contact manager = newContact('Aditya', 'Rai', 'apimanager@testorg.com', 'EMP0901', 'Active', null);
        insert manager;

        List<Contact> others = new List<Contact>{
            newContact('Priya', 'Sharma', 'apiemployee@testorg.com', 'EMP0902', 'Active', manager.Id),
            newContact('Old', 'Joiner', 'apiinactive@testorg.com', 'EMP0903', 'Inactive', null)
        };
        insert others;

        insert new Quarterly_Review_Form__c(
            Unique_Key__c     = others[0].Id + '_' + CYCLE,
            Reviewee__c       = others[0].Id,
            Manager__c        = manager.Id,
            Review_Cycle__c   = CYCLE,
            Review_Status__c  = 'Submitted (default)',
            Submitted_Date__c = System.now()
        );
    }

    // =========================================================
    // HELPERS
    // =========================================================

    private static Contact newContact(String first, String last, String email, String code, String status, Id managerId) {
        return new Contact(
            FirstName = first,
            LastName = last,
            Email = email,
            Work_Location__c = 'Noida, IND',
            Status__c = status,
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

    private static Contact byEmail(String email) {
        return [SELECT Id FROM Contact WHERE Email = :email LIMIT 1];
    }

    private static Quarterly_Review_Form__c theForm() {
        return [SELECT Id FROM Quarterly_Review_Form__c WHERE Review_Cycle__c = :CYCLE LIMIT 1];
    }

    // Calls the REST handler with a raw body and returns the parsed JSON response
    private static Map<String, Object> callRaw(String body) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/TeamReviewAPI/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();

        TeamReviewAPI.handle();

        System.assertEquals('application/json', RestContext.response.headers.get('Content-Type'));
        return (Map<String, Object>) JSON.deserializeUntyped(RestContext.response.responseBody.toString());
    }

    private static Map<String, Object> call(Map<String, Object> body) {
        return callRaw(JSON.serialize(body));
    }

    private static void openCycleSeams() {
        Date t = Date.today();
        TeamReviewService.testToday = t;
        TeamReviewService.testSettings = new List<Review_Cycle_Setting__mdt>{
            new Review_Cycle_Setting__mdt(
                DeveloperName        = CYCLE,
                MasterLabel          = CYCLE + ' label',
                Form_Open_Date__c    = t.addDays(-10),
                Rating_Last_Date__c  = t.addDays(10),
                Period_Start_Date__c = t.addMonths(-3),
                Period_End_Date__c   = t.addDays(-1)
            )
        };
        ReviewCycleResolver.ReviewCycle rc = new ReviewCycleResolver.ReviewCycle();
        rc.DeveloperName     = CYCLE;
        rc.MasterLabel       = CYCLE + ' label';
        rc.Form_Open_Date    = t.addDays(-10);
        rc.Form_Last_Date    = t.addDays(-5);
        rc.Rating_Last_Date  = t.addDays(10);
        rc.Period_Start_Date = t.addMonths(-3);
        rc.Period_End_Date   = t.addDays(-1);
        TeamReviewService.testResolved = new List<ReviewCycleResolver.ReviewCycle>{ rc };
    }

    // =========================================================
    // TESTS
    // =========================================================

    @isTest
    static void testValidation() {
        // contact id missing
        Map<String, Object> res = call(new Map<String, Object>{ 'action' => 'LIST' });
        System.assertEquals('Contact Id is required.', res.get('message'));

        // contact does not exist (valid Id format, no record)
        String fakeId = Contact.SObjectType.getDescribe().getKeyPrefix() + '000000000001';
        res = call(new Map<String, Object>{ 'contactId' => fakeId, 'action' => 'LIST' });
        System.assertEquals('User not found for this Contact Id.', res.get('message'));

        // inactive contact
        res = call(new Map<String, Object>{
            'contactId' => byEmail('apiinactive@testorg.com').Id, 'action' => 'LIST' });
        System.assertEquals('Only active employees can use team reviews.', res.get('message'));
    }

    @isTest
    static void testActions_fullFlow() {
        openCycleSeams();
        Id managerId = byEmail('apimanager@testorg.com').Id;
        Id recordId  = theForm().Id;

        // LIST (no action given -> defaults to LIST)
        Map<String, Object> res = call(new Map<String, Object>{ 'contactId' => managerId });
        System.assertEquals(true, res.get('success'));
        System.assertEquals(1, ((List<Object>) res.get('reviews')).size());

        // LIST (lower case action, explicit cycle)
        res = call(new Map<String, Object>{
            'contactId' => managerId, 'action' => 'list', 'cycleName' => CYCLE });
        System.assertEquals(true, res.get('success'));

        // DETAIL
        res = call(new Map<String, Object>{
            'contactId' => managerId, 'action' => 'DETAIL', 'recordId' => recordId });
        System.assertEquals(true, res.get('success'));
        System.assertEquals('Priya Sharma', res.get('employeeName'));

        // SAVE_RATING_DRAFT
        res = call(new Map<String, Object>{
            'contactId' => managerId, 'action' => 'SAVE_RATING_DRAFT', 'recordId' => recordId,
            'managerRating' => 3, 'strengths' => 'Ownership',
            'areasToImprove' => 'Estimation', 'comments' => 'Draft' });
        System.assertEquals(true, res.get('success'));
        System.assertEquals('Draft saved.', res.get('message'));

        // SUBMIT_RATING
        res = call(new Map<String, Object>{
            'contactId' => managerId, 'action' => 'SUBMIT_RATING', 'recordId' => recordId,
            'managerRating' => 4, 'strengths' => 'Ownership',
            'areasToImprove' => 'Estimation', 'comments' => 'Final' });
        System.assertEquals(false, res.get('success'));
        System.assertEquals(null, res.get('formStatus'));
    }

    @isTest
    static void testUnknownAction() {
        Map<String, Object> res = call(new Map<String, Object>{
            'contactId' => byEmail('apimanager@testorg.com').Id, 'action' => 'delete' });
        System.assertEquals('Unknown action: DELETE', res.get('message'));
    }

    @isTest
    static void testExceptionIsReturnedAsJson() {
        Map<String, Object> res = callRaw('this is not json');

        System.assertEquals(false, res.get('success'));
        System.assert(String.valueOf(res.get('message')).startsWith('Exception Thrown, Error: '));
    }
}