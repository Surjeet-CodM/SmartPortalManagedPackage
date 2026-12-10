/**
* @description       : Test class for userLoginAPI REST endpoint.
* @createdDate       : 10/11/2026
* @createdBy         : Surjeet
* @LastModifiedDate  :
* @LastModifiedBy    :
*/
@IsTest
private class mgmt_test_userLoginAPI {
    
    /**
    * @description : Creates common test data used across all test methods.
    *                Includes one Active Contact (with work email, personal email
    *                and password) and one Inactive Contact — both are needed
    *                by the userLoginAPI flow.
    */
    @TestSetup
    static void setupData() {
        
        // Step 1: Active user
        Contact activeUser = new Contact(
            FirstName         = 'Test',
            LastName          = 'Employee',
            Email             = 'testEmployee@113.com',
            Personal_Email__c = 'testEmployeePersonal@113.com',
            Status__c         = 'Active',
            Password__c       = 'Test@1234'
        );
        insert activeUser;
        
        // Step 2: Inactive user
        Contact inactiveUser = new Contact(
            FirstName         = 'Inactive',
            LastName          = 'Employee',
            Email             = 'inactiveEmployee@113.com',
            Status__c         = 'Inactive',
            Password__c       = 'Test@1234'
        );
        insert inactiveUser;
    }
    
    /**
    * @description : Builds a mock RestRequest wired into RestContext
    *                so the API class can read it.
    * @param       : requestBodyJson — serialised JSON body string.
    */
    private static void setRestContext(String requestBodyJson) {
        RestRequest req  = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestURI  = '/services/apexrest/userLoginAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf(requestBodyJson);
        
        RestContext.request  = req;
        RestContext.response = res;
    }
    
    /**
    * @description : Reads the password value that Apex returns for the test Contact.
    *                Password__c is an encrypted field, so inside a test Apex returns it
    *                masked (*********). userLoginAPI compares against that same masked
    *                value, so the happy-path tests send it back instead of a plain text one.
    */
    private static String getStoredPassword() {
        return [SELECT Password__c FROM Contact WHERE Email = 'testEmployee@113.com' LIMIT 1].Password__c;
    }
    
    /**
    * @description : When the email does not match any Contact
    *                the API should return 404 and the no-user message.
    */
    @isTest
    static void testUserNotFound() {
        setRestContext('{"Email":"unknown@nowhere.com","Password":"Test@1234"}');
        
        Test.startTest();
        userLoginAPI.userLogin();
        Test.stopTest();
        
        Assert.areEqual(404, RestContext.response.statusCode,
                        'Status code should be 404 for an unknown email.');
        Assert.isTrue(RestContext.response.responseBody.toString().contains('No User Exists'),
                      'Got: ' + RestContext.response.responseBody.toString());
    }
    
    /**
    * @description : A Contact that exists but is not Active
    *                should not be found by the API.
    */
    @isTest
    static void testInactiveUser() {
        setRestContext('{"Email":"inactiveEmployee@113.com","Password":"Test@1234"}');
        
        Test.startTest();
        userLoginAPI.userLogin();
        Test.stopTest();
        
        Assert.areEqual(404, RestContext.response.statusCode,
                        'Status code should be 404 for an inactive user.');
        Assert.isTrue(RestContext.response.responseBody.toString().contains('No User Exists'),
                      'Got: ' + RestContext.response.responseBody.toString());
    }
    
    /**
    * @description : Happy-path test — valid work email and correct password
    *                should return 200 and the authenticated message.
    */
    @isTest
    static void testLoginWithWorkEmail() {
        setRestContext(JSON.serialize(new Map<String, Object>{
            'Email'    => 'testEmployee@113.com',
            'Password' => getStoredPassword()
        }));
        
        Test.startTest();
        userLoginAPI.userLogin();
        Test.stopTest();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Status code should be 200 for a valid login.');
        Assert.isTrue(RestContext.response.responseBody.toString().contains('User authenticated'),
                      'Got: ' + RestContext.response.responseBody.toString());
    }
    
    /**
    * @description : Happy-path test — valid personal email and correct password
    *                should also return 200 and the authenticated message.
    */
    @isTest
    static void testLoginWithPersonalEmail() {
        setRestContext(JSON.serialize(new Map<String, Object>{
            'Email'    => 'testEmployeePersonal@113.com',
            'Password' => getStoredPassword()
        }));
        
        Test.startTest();
        userLoginAPI.userLogin();
        Test.stopTest();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Status code should be 200 for a valid login with personal email.');
        Assert.isTrue(RestContext.response.responseBody.toString().contains('User authenticated'),
                      'Got: ' + RestContext.response.responseBody.toString());
    }
    
    /**
    * @description : Valid email but wrong password should return 404
    *                and the incorrect-password message.
    */
    @isTest
    static void testIncorrectPassword() {
        setRestContext('{"Email":"testEmployee@113.com","Password":"WrongPassword"}');
        
        Test.startTest();
        userLoginAPI.userLogin();
        Test.stopTest();
        
        Assert.areEqual(404, RestContext.response.statusCode,
                        'Status code should be 404 for a wrong password.');
        Assert.isTrue(RestContext.response.responseBody.toString().contains('Incorrect Password'),
                      'Got: ' + RestContext.response.responseBody.toString());
    }
}