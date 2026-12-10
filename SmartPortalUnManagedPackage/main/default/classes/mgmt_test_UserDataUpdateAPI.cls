/**
 * @description      Test class for userDataUpdateAPI (REST endpoint /userDataUpdateAPI/*, method userDataUpdate).
 *                   Starting small on purpose: one test for the main happy path, where the profile
 *                   fields (DOB, blood group, marital status, nationality, bank, Aadhaar, PAN, UAN)
 *                   are sent and saved on the Contact.
 * @createdDate      06/11/2026
 * @createdBy        Surjeet
 * @LastModifiedDate 06/11/2026
 * @LastModifiedBy   Surjeet
 */
@isTest
private class mgmt_test_UserDataUpdateAPI {

    /**
     * @description  Picks the first active value of a picklist so we never hardcode a value
     *               that somebody might rename later. If the field is not a picklist,
     *               the fallback text is used.
     */
    private static String firstPicklistValue(Schema.SObjectField field, String fallback) {
        for (Schema.PicklistEntry pe : field.getDescribe().getPicklistValues()) {
            if (pe.isActive()) {
                return pe.getValue();
            }
        }
        return fallback;
    }

    /**
     * @description  Builds the fake REST request the API reads from RestContext.
     *               We also set a fresh response because the API writes its answer into it.
     */
    private static void setRequest(String body) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/userDataUpdateAPI/';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    /**
     * @description  The API writes its message into the response body as a JSON string,
     *               so this just gives us the plain text back for assertions.
     */
    private static String responseText() {
        return RestContext.response.responseBody.toString();
    }

    /**
     * @description  Runs once before the tests. One employee with the required fields filled in.
     */
    @TestSetup
    static void setupTestData() {
        Contact emp = new Contact(
            FirstName = 'Rohan',
            LastName = 'Verma',
            Email = 'updateuser@testorg.com',
            Employee_Code__c = 'EMP8001',
            Status__c = 'Active',
            Work_Location__c = 'Noida, IND',
            Join_Date__c = Date.today(),
            Bank_Account_Number__c = '12345677987',
            Aadhar_Number__c = '123412341234',
            PAN__c = '1234567890',
            UAN_Universal_Account_Number__c = '123456789098',
            // restricted picklist, so this must be the exact API value (with the space)
            Work_Department__c = 'Product Development'
        );
        insert emp;
    }

    /**
     * @description  Main happy path for the profile details. Everything sent here is different
     *               from what is stored, so the Contact should be updated and saved.
     */
    @isTest
    static void testUpdate_profileFields() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];

        String blood = firstPicklistValue(Contact.Blood_Group__c, 'O+');
        String marital = firstPicklistValue(Contact.Marital_Status__c, 'Single');
        String nationality = firstPicklistValue(Contact.Nationality__c, 'Indian');

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = emp.Id;
        w.DOB = '1995-04-15';
        w.bloodGroup = blood;
        w.maritalStatus = marital;
        w.nationality = nationality;
        w.bankAccountNo = '99887766554';
        w.aadhaarNumber = '999988887777';
        w.PANnumber = 'ABCDE1234F';
        w.UANnumber = '100200300400';
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assert(responseText().contains('Profile Details Updated Successfully'), 'Update should succeed. Got: ' + responseText());

        Contact updated = [SELECT Date_of_Birth__c, Blood_Group__c, Marital_Status__c, Nationality__c, Bank_Account_Number__c,
                                  Aadhar_Number__c, PAN__c, UAN_Universal_Account_Number__c
                           FROM Contact WHERE Id = :emp.Id];
        System.assertEquals(Date.newInstance(1995, 4, 15), updated.Date_of_Birth__c, 'DOB mismatch.');
        System.assertEquals(blood, updated.Blood_Group__c, 'Blood group mismatch.');
        System.assertEquals(marital, updated.Marital_Status__c, 'Marital status mismatch.');
        System.assertEquals(nationality, updated.Nationality__c, 'Nationality mismatch.');
        // these fields are encrypted, so only the last 4 characters can be read back in a test
        System.assertEquals('6554', updated.Bank_Account_Number__c.right(4), 'Bank account mismatch.');
        System.assertEquals('7777', updated.Aadhar_Number__c.right(4), 'Aadhaar mismatch.');
        System.assertEquals('234F', updated.PAN__c.right(4), 'PAN mismatch.');
        System.assertEquals('0400', updated.UAN_Universal_Account_Number__c.right(4), 'UAN mismatch.');
    }
    
    /**
     * @description  No Id in the request at all. The API should say the contact is wrong.
     */
    @isTest
    static void testUpdate_blankId() {
        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = '';
        w.nationality = 'Indian';
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assert(responseText().contains('Wrong Contact ID'), 'Blank Id should be rejected. Got: ' + responseText());
    }

    /**
     * @description  A properly formatted Id that does not exist any more.
     *               We insert a Contact, grab its Id and delete it, which is the easiest way
     *               to get a real looking Id that nobody owns.
     */
    @isTest
    static void testUpdate_contactDoesNotExist() {
		String deletedId = '003000000000001AAA';

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = deletedId;
        w.nationality = 'Indian';
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assert(responseText().contains('Wrong Contact ID'), 'Deleted Contact should be rejected. Got: ' + responseText());
    }

    /**
     * @description  Body that is not valid JSON. The outer catch should answer with a 400.
     */
    @isTest
    static void testUpdate_invalidJson() {
        setRequest('this is not json');

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assertEquals(400, RestContext.response.statusCode, 'Bad JSON should give a 400.');
        System.assert(String.isNotBlank(responseText()), 'An error message should be returned.');
    }

    /**
     * @description  Date of birth in a format Date.valueOf cannot read. That throws inside
     *               the try block, so the outer catch should answer with a 400.
     */
    @isTest
    static void testUpdate_invalidDateOfBirth() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = emp.Id;
        w.DOB = 'fifteenth of april';
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assertEquals(400, RestContext.response.statusCode, 'A bad date should give a 400.');
    }

    /**
     * @description  Gender gets its own test. The setup Contact has no gender yet,
     *               so any active value counts as a change.
     */
    @isTest
    static void testUpdate_gender() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];
        String newGender = firstPicklistValue(Contact.Gender__c, 'Male');

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = emp.Id;
        w.gender = newGender;
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assert(responseText().contains('Profile Details Updated Successfully'), 'Update should succeed. Got: ' + responseText());
        System.assertEquals(newGender, [SELECT Gender__c FROM Contact WHERE Id = :emp.Id].Gender__c, 'Gender mismatch.');
    }

    /**
     * @description  Street, city and postal code for both addresses.
     *               Current address is stored in the Other fields, permanent in the Mailing fields.
     */
    @isTest
    static void testUpdate_addressLines() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = emp.Id;
        w.currentStreet = '12 Current Street';
        w.currentCity = 'Noida';
        w.currentPostalCode = '201301';
        w.permanentStreet = '45 Permanent Road';
        w.permanentCity = 'Lucknow';
        w.permanentPostalCode = '226001';
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assert(responseText().contains('Profile Details Updated Successfully'), 'Update should succeed. Got: ' + responseText());

        Contact updated = [SELECT OtherStreet, OtherCity, OtherPostalCode, MailingStreet, MailingCity, MailingPostalCode
                           FROM Contact WHERE Id = :emp.Id];
        System.assertEquals('12 Current Street', updated.OtherStreet, 'Current street mismatch.');
        System.assertEquals('Noida', updated.OtherCity, 'Current city mismatch.');
        System.assertEquals('201301', updated.OtherPostalCode, 'Current postal code mismatch.');
        System.assertEquals('45 Permanent Road', updated.MailingStreet, 'Permanent street mismatch.');
        System.assertEquals('Lucknow', updated.MailingCity, 'Permanent city mismatch.');
        System.assertEquals('226001', updated.MailingPostalCode, 'Permanent postal code mismatch.');
    }

    /**
     * @description  Country and state are kept in a separate test on purpose. If your org uses
     *               State and Country picklists, these two are the values most likely to get
     *               rejected, and this way they cannot break the other address test.
     */
    @isTest
    static void testUpdate_countryAndState() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = emp.Id;
        w.currentCountry = 'India';
        w.currentState = 'Uttar Pradesh';
        w.permanentCountry = 'India';
        w.permanentState = 'Uttar Pradesh';
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assert(responseText().contains('Profile Details Updated Successfully'), 'Update should succeed. Got: ' + responseText());

        Contact updated = [SELECT OtherCountry, OtherState, MailingCountry, MailingState FROM Contact WHERE Id = :emp.Id];
        System.assertEquals('India', updated.OtherCountry, 'Current country mismatch.');
        System.assertEquals('Uttar Pradesh', updated.OtherState, 'Current state mismatch.');
        System.assertEquals('India', updated.MailingCountry, 'Permanent country mismatch.');
        System.assertEquals('Uttar Pradesh', updated.MailingState, 'Permanent state mismatch.');
    }

    /**
     * @description  The Contact already has a gender and we send the very same one back.
     *               Nothing is different, so the API should skip the update and answer with a 304.
     *               (Bank, PAN and the other encrypted fields are left out on purpose: they are
     *               read back masked, so they would never look "the same".)
     */
    @isTest
    static void testUpdate_sameValuesNoChange() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];
        emp.Gender__c = firstPicklistValue(Contact.Gender__c, 'Male');
        update emp;

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = emp.Id;
        w.gender = emp.Gender__c;
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assertEquals(304, RestContext.response.statusCode, 'Same values should give a 304.');
        System.assert(responseText().contains('No changes were made'), 'Should say nothing changed. Got: ' + responseText());
    }

    /**
     * @description  Only the Id is sent, every other field is blank. Also a "no changes" case.
     */
    @isTest
    static void testUpdate_onlyIdSent() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = emp.Id;
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assertEquals(304, RestContext.response.statusCode, 'Only an Id should give a 304.');
    }

    /**
     * @description  Forces the update itself to fail by sending a PAN number that is far longer
     *               than the field allows. The inner catch should turn the DML error into a 400.
     */
    @isTest
    static void testUpdate_dmlFailure() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];

        userDataUpdateAPI.userDataUpdateWrapper w = new userDataUpdateAPI.userDataUpdateWrapper();
        w.Id = emp.Id;
        w.PANnumber = 'X'.repeat(300);
        setRequest(JSON.serialize(w));

        Test.startTest();
        userDataUpdateAPI.userDataUpdate();
        Test.stopTest();

        System.assertEquals(400, RestContext.response.statusCode, 'A failed update should give a 400.');
        System.assert(String.isNotBlank(responseText()), 'An error message should be returned.');
    }

    /**
     * @description  Calls the noSuchContact() helper directly: blank means "no such contact",
     *               a real Contact Id means the contact exists.
     */
    @isTest
    static void testNoSuchContact() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'updateuser@testorg.com' LIMIT 1];

        System.assertEquals(true, userDataUpdateAPI.noSuchContact(''), 'Blank Id means no such contact.');
        System.assertEquals(true, userDataUpdateAPI.noSuchContact(null), 'Null Id means no such contact.');
        System.assertEquals(false, userDataUpdateAPI.noSuchContact(emp.Id), 'A real Id should be found.');
    }
}