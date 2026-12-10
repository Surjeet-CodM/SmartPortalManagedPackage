/**
* @description       : Test class for UserDataAPI REST endpoint.
* @createdDate       : 18/05/2026
* @createdBy         : Aditya Rai
* @LastModifiedDate  : 03/06/2026
* @LastModifiedBy    : Aditya Rai
*/
@IsTest
private class mgmt_test_UserDataAPI {
    
    /**
* @description : Creates common test data used across all test methods.
*                Includes Contact (Manager + Employee), Employee_Salary__c,
*                and Leave_Balance__c — all required by UserDataAPI flow.
*/
    @TestSetup
    static void setupData() {
        
        // ── Step 1: Manager ──────────────────────────────────────────────────
        Contact manager = new Contact(
            FirstName                       = 'Test',
            LastName                        = 'Manager',
            Email                           = 'testManager@113.com',
            Phone                           = '9876543211',
            Work_Location__c                     = 'London',
            Status__c                       = 'Active',
            Join_Date__c                    = Date.newInstance(1995, 1, 1),
            Employee_Code__c                = 'EMP000',
            Work_Department__c                   = 'Management',
            Work_Mode__c                    = 'Hybrid',
            Designation__c                  = 'Assistant Manager',
            Job_Type__c                     = 'Full Time',
            Bank_Account_Number__c          = '12345678901234567890',
            Aadhar_Number__c                = '123456789012',
            PAN__c                          = 'ABCDE1234F',
            UAN_Universal_Account_Number__c = '123456789012'
        );
        insert manager;
        
        // Step 2: Employee
        Id employeeRecordTypeId = Schema.SObjectType.Contact
            .getRecordTypeInfosByDeveloperName()
            .get('Employee')
            .getRecordTypeId();
        
        Contact emp = new Contact(
            FirstName                       = 'Test',
            LastName                        = 'Employee',
            Email                           = 'testEmployee@113.com',
            Phone                           = '9876543210',
            Work_Location__c                     = 'London',
            Status__c                       = 'Active',
            Join_Date__c                    = Date.newInstance(1999, 1, 1),
            Employee_Code__c                = 'EMP001',
            Work_Department__c                   = 'Management',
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
        
        // Step 3: Salary
        Employee_Salary__c sal = new Employee_Salary__c(
            Employee__c = emp.Id,
            CTC__c      = 12000
        );
        insert sal;
        
        // Step 4: Leave Balance
        Leave_Balance__c lb = new Leave_Balance__c(
            Employee__c         = emp.Id,
            Total_Leaves__c     = 24,
            Leaves_used__c      = 4
            // Remaining_Leaves__c = 20
        );
        insert lb;
    }
    
    /**
* @description : Builds a mock RestRequest wired into RestContext
*                so the API class can read it.
* @param       : requestBodyJson — serialised JSON body string.
*/
    private static void setRestContext(String requestBodyJson) {
        RestRequest req  = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestURI  = '/services/apexrest/UserDataAPI/';
        req.httpMethod  = 'POST';
        req.requestBody = Blob.valueOf(requestBodyJson);
        
        RestContext.request  = req;
        RestContext.response = res;
    }
    
    /**
* @description : When the email field is blank the API
*                should return the correct error message.
*/
    @isTest
    static void testBlankEmail() {
        setRestContext('{"email":""}');
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData();
        Test.stopTest();
        
        Assert.areEqual('Email is required for fetching User Data',
                        res.message,
                        'Should return email-required message when email is blank.'
                       );
    }
    
    /**
* @description : When the email field is null the API
*                should return the correct error message.
*/
    @isTest
    static void testNullEmail() {
        setRestContext('{"email": null}');
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData();
        Test.stopTest();
        
        Assert.areEqual(
            'Email is required for fetching User Data',
            res.message,
            'Should return email-required message when email is null.'
        );
    }
    
    /**
* @description :
*/
    @isTest
    static void testInvalidEmail() {
        setRestContext('{"email":"unknown@nowhere.com"}');
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData();
        Test.stopTest();
        
        // API's catch block returns 'Error: List has no rows...'
        // OR if UserDataService is updated to return null, it returns UserEmailidNotFound.
        // Both are acceptable — just confirm it is NOT a success message.
        Assert.areNotEqual(
            'User Found Successfully!',
            res.message,
            'Should NOT return success for an unknown email.'
        );
        Assert.isNotNull(res.message, 'Response message should not be null.');
    }
    
    /**
* @description : If the employee has an approved leave for today
*                the API should block login and return the on-leave message.
*/
    @isTest
    static void testEmployeeOnLeave() {
        Contact emp = [SELECT Id,Manager__c FROM Contact WHERE Email = 'testEmployee@113.com' LIMIT 1];
        
        // Approved leave covering today
        Leave_Request__c leave = new Leave_Request__c(
            Employee__c   = emp.Id,
            Start_Date__c = Date.today(),
            End_Date__c   = Date.today(),
            Status__c     = 'Approved',
            Type__c       = 'Sick',
            Leave_Approver__c   = emp.Manager__c
        );
        system.debug('Line 177:::::' + emp.Manager__c + '::::::' + leave.Leave_Approver__c);
        
        insert leave;
        
        setRestContext('{"email":"testemployee@113.com"}');
        
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData();
        Test.stopTest();
        
        Assert.areEqual('You cannot login today because you are on leave',
                        res.message,
                        'You cannot login today because you are on leave.'
                       );
    }
    
    /**
* @description : Happy-path test — valid employee with salary record
*                and leave balance should get a successful response
*                with all fields populated correctly.
*/
    @isTest
    static void testUserSalary() {
        setRestContext('{"email":"testemployee@113.com"}');
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData();
        Test.stopTest();
        
        Assert.areEqual('User Found Successfully!', res.message,
                        'Valid employee should return success message.');
        Assert.isNotNull(res.ctc,
                         'CTC should not be null for an employee with salary record.');
        Assert.areEqual('testemployee@113.com', res.email,
                        'Email in response should match the requested email.');
        Assert.isNotNull(res.totalLeaves,
                         'Total leaves should not be null.');
        Assert.isNotNull(res.remainingLeaves,
                         'Remaining leaves should not be null.');
        Assert.areEqual('Test Employee', res.name,
                        'Name should match inserted Contact.');
    }
    
    // Changes made by surjeet on 05-11-2026
    // Covers the outer catch block
    @isTest
    static void testInvalidJson() {
        setRestContext('this is not json');
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData();
        Test.stopTest();
        
        Assert.isTrue(res.message.startsWith('Exception Thrown'), 'Got: ' + res.message);
    }
    
    // Covers manager-review block (this contact has a direct report)
    @isTest
    static void testManagerLogin() {
        Contact mgr = [SELECT Id FROM Contact WHERE Email = 'testManager@113.com' LIMIT 1];
        insert new Employee_Salary__c(Employee__c = mgr.Id, CTC__c = 15000);
        
        setRestContext('{"email":"testmanager@113.com"}');
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData();
        Test.stopTest();
        
        Assert.areEqual('User Found Successfully!', res.message, 'Got: ' + res.message);
    }
    
    // Covers the holiday block (contact needs a mailing address)
    @isTest
    static void testWithMailingAddress() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'testEmployee@113.com' LIMIT 1];
        emp.MailingStreet     = '1 Test Street';
        emp.MailingCity       = 'London';
        emp.MailingCountry    = 'United Kingdom';
        emp.MailingPostalCode = 'E1 1AA';
        update emp;
        
        setRestContext('{"email":"testemployee@113.com"}');
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData();
        Test.stopTest();
        
        Assert.areEqual('User Found Successfully!', res.message, 'Got: ' + res.message);
    }
    
    // Covers the documents loop and the profile photo block
    @isTest
    static void testDocumentsAndPhoto() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'testEmployee@113.com' LIMIT 1];
        
        // Look up the real stored values by their labels
        String typeValue = null;
        for (Schema.PicklistEntry pe : ContentVersion.Document_Type__c.getDescribe().getPicklistValues()) {
            if (pe.getLabel() == 'Profile Photo') typeValue = pe.getValue();
        }
        String categoryValue = null;
        for (Schema.PicklistEntry pe : ContentVersion.Document_Category__c.getDescribe().getPicklistValues()) {
            if (pe.getLabel() == 'Identity and Personal') categoryValue = pe.getValue();
        }
        Assert.isNotNull(typeValue, 'Profile Photo not found in Document Type picklist');
        Assert.isNotNull(categoryValue, 'Identity and Personal not found in Document Category picklist');
        
        insert new ContentVersion(
            Title = 'photo', PathOnClient = 'photo.png',
            VersionData = Blob.valueOf('photo'),
            FirstPublishLocationId = emp.Id,
            Document_Category__c = categoryValue,
            Document_Type__c = typeValue);
        
        setRestContext('{"email":"testemployee@113.com"}');
        
        Test.startTest();
        UserDataWrapper.UserDataResponse res = UserDataAPI.fetchUserData(); 
        Test.stopTest();
        
        Assert.areEqual('User Found Successfully!', res.message, 'Got: ' + res.message);
    }
}