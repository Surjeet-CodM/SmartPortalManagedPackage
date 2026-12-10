/**
* @description       : Test class for userSignUpAPI REST endpoint.
* @createdDate       : 10/11/2026
* @createdBy         : Surjeet
* @LastModifiedDate  :
* @LastModifiedBy    :
*/
@IsTest
private class mgmt_test_userSignUpAPI {
    
    /**
    * @description : Creates common test data used across all test methods.
    *                One existing Contact (work + personal email) is used to
    *                test the "Email already Registered" paths.
    */
    @TestSetup
    static void setupData() {
        
        // Step 1: Existing user
        Contact existing = new Contact(
            FirstName         = 'Existing',
            LastName          = 'Employee',
            Email             = 'existing@113.com',
            Personal_Email__c = 'existingPersonal@113.com',
            Status__c         = 'Active',
            Password__c       = 'Test@1234'
        );
        insert existing;
    }
    
    /**
    * @description : Builds the JSON body for a sign up request.
    *                The API reads keys with spaces, e.g. "Work Email".
    */
    private static String buildBody(String workEmail, String personalEmail, String firstName, String lastName) {
        return JSON.serialize(new Map<String, Object>{
            'Work Email'     => workEmail,
            'Personal Email' => personalEmail,
            'First Name'     => firstName,
            'Last Name'      => lastName,
            'Password'       => 'Test@1234'
        });
    }
    
    /**
    * @description : Builds a mock RestRequest wired into RestContext,
    *                calls the API and leaves the response in RestContext.response.
    * @param       : requestBodyJson — serialised JSON body string.
    */
    private static void callAPI(String requestBodyJson) {
        RestRequest req  = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestURI  = '/services/apexrest/userSignUpAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf(requestBodyJson);
        
        RestContext.request  = req;
        RestContext.response = res;
        
        Test.startTest();
        userSignUpAPI.handleUserSignUp();
        Test.stopTest();
    }
    
    /**
    * @description : Returns the text the API wrote to the response body.
    */
    private static String getResponseText() {
        return RestContext.response.responseBody.toString();
    }
    
    /**
    * @description : Both emails blank — the API should ask for an email.
    */
    @isTest
    static void testBothEmailsBlank() {
        callAPI(buildBody('', '', 'New', 'User'));
        
        Assert.isTrue(getResponseText().contains('Email cannot be blank or contain spaces'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : Personal email blank and work email has a space —
    *                the API should reject the work email.
    */
    @isTest
    static void testWorkEmailWithSpace() {
        callAPI(buildBody('new user@113.com', '', 'New', 'User'));
        
        Assert.isTrue(getResponseText().contains('Email cannot be blank or contain spaces'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : Only work email given and it already exists —
    *                the API should return 400 and "Email already Registered".
    */
    @isTest
    static void testOnlyWorkEmailAlreadyRegistered() {
        callAPI(buildBody('existing@113.com', '', 'New', 'User'));
        
        Assert.areEqual(400, RestContext.response.statusCode, 'Status code should be 400.');
        Assert.isTrue(getResponseText().contains('Email already Registered'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : Only personal email given and it already exists —
    *                the API should return 400 and "Email already Registered".
    */
    @isTest
    static void testOnlyPersonalEmailAlreadyRegistered() {
        callAPI(buildBody('', 'existingPersonal@113.com', 'New', 'User'));
        
        Assert.areEqual(400, RestContext.response.statusCode, 'Status code should be 400.');
        Assert.isTrue(getResponseText().contains('Email already Registered'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : First name blank — the API should ask for both names.
    */
    @isTest
    static void testBlankFirstName() {
        callAPI(buildBody('new.user@113.com', '', '', 'User'));
        
        Assert.isTrue(getResponseText().contains('First Name or Last Name cannot be blank'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : Last name blank — the API should ask for both names.
    */
    @isTest
    static void testBlankLastName() {
        callAPI(buildBody('new.user@113.com', '', 'New', ''));
        
        Assert.isTrue(getResponseText().contains('First Name or Last Name cannot be blank'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : Both emails given and the work email already exists —
    *                the API should return 400 and "Email already Registered".
    */
    @isTest
    static void testBothEmailsWorkAlreadyRegistered() {
        callAPI(buildBody('existing@113.com', 'new.personal@113.com', 'New', 'User'));
        
        Assert.areEqual(400, RestContext.response.statusCode, 'Status code should be 400.');
        Assert.isTrue(getResponseText().contains('Email already Registered'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : Both emails given, work email is new but the personal
    *                email already exists — the API should return 400.
    */
    @isTest
    static void testBothEmailsPersonalAlreadyRegistered() {
        callAPI(buildBody('new.user@113.com', 'existingPersonal@113.com', 'New', 'User'));
        
        Assert.areEqual(400, RestContext.response.statusCode, 'Status code should be 400.');
        Assert.isTrue(getResponseText().contains('Email already Registered'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : Happy-path test — both emails are new, so an Inactive
    *                Contact should be created and 200 returned.
	*/
    @isTest
    static void testSignUpSuccess() {
        callAPI(buildBody('new.user@113.com', 'new.personal@113.com', 'New', 'User'));
        
        Assert.areEqual(200, RestContext.response.statusCode, 'Got: ' + getResponseText());
        Assert.isTrue(getResponseText().contains('User Sign Up request has been sent for Approval'),
                      'Got: ' + getResponseText());
        
        Contact created = [SELECT Id, Status__c, FirstName, LastName, Personal_Email__c
                           FROM Contact WHERE Email = 'new.user@113.com' LIMIT 1];
        Assert.areEqual('Inactive', created.Status__c, 'New sign up should be Inactive.');
        Assert.areEqual('New', created.FirstName, 'First name should match the request.');
        Assert.areEqual('User', created.LastName, 'Last name should match the request.');
        Assert.areEqual('new.personal@113.com', created.Personal_Email__c,
                        'Personal email should match the request.');
    }
    
    /**
    * @description : Sign up with only a work email should also succeed.
    */
    @isTest
    static void testSignUpSuccessWithOnlyWorkEmail() {
        callAPI(buildBody('only.work@113.com', '', 'Work', 'User'));
        
        Assert.areEqual(200, RestContext.response.statusCode, 'Got: ' + getResponseText());
        Assert.isTrue(getResponseText().contains('User Sign Up request has been sent for Approval'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : Sign up with only a personal email should also succeed.
    */
    @isTest
    static void testSignUpSuccessWithOnlyPersonalEmail() {
        callAPI(buildBody('', 'only.personal@113.com', 'Personal', 'User'));
        
        Assert.areEqual(200, RestContext.response.statusCode, 'Got: ' + getResponseText());
        Assert.isTrue(getResponseText().contains('User Sign Up request has been sent for Approval'),
                      'Got: ' + getResponseText());
    }
    
    /**
    * @description : A last name longer than 80 characters makes the insert fail,
    *                so the catch block should return 400.
    */
    @isTest
    static void testInsertFails() {
        callAPI(buildBody('long.name@113.com', 'long.name.personal@113.com', 'New', 'A'.repeat(100)));
        
        Assert.areEqual(400, RestContext.response.statusCode,
                        'Status code should be 400 when the insert fails.');
        Assert.isFalse(getResponseText().contains('User Sign Up request has been sent for Approval'),
                       'Got: ' + getResponseText());
    }
}