/**
* @description Test class for AssetsManagementAPI
* @createdDate - 11/11/2026
* @createdBy - Abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/

@isTest
private class mgmt_test_AssetsManagementAPI {
    
    // Test data shared by all test methods
    @TestSetup
    static void setupData() {
        
        Account acc = new Account(Name = 'Test Company');
        insert acc;
        
        // Employee 1 : has multiple assets, Employee 2 : has no assets
        List<Contact> employees = new List<Contact>{
            new Contact(
                FirstName = 'Asset',
                LastName = 'Holder',
                AccountId = acc.Id,
                Status__c = 'Active'       // use an active picklist value from your org
            ),
                new Contact(
                    FirstName = 'No',
                    LastName = 'Assets',
                    AccountId = acc.Id,
                    Status__c = 'Active'
                )
                };
                    insert employees;
        
        // Assets are inserted in bulk for Employee 1
        List<Asset> assets = new List<Asset>();
        for (Integer i = 1; i <= 3; i++) {
            assets.add(new Asset(
                Name = 'Laptop ' + i,
                AccountId = acc.Id,
                ContactId = employees[0].Id,
                Status = 'Installed',
                SerialNumber = 'SN-00' + i,
                Asset_Tag__c = 'TAG-00' + i,
                Assigned_Date__c = Date.today().addDays(-i),
                Warranty_Start_Date__c = Date.today().addDays(-i),
                Warranty_End_Date__c = Date.today().addYears(1),
                Asset_Category__c = 'Laptop',
                Asset_Condition__c = 'Good'
            ));
        }
        insert assets;
    }
    
    
    // Helper : builds the request, calls the API and returns the parsed response
    private static Map<String, Object> callAPI(String body) {
        RestRequest request = new RestRequest();
        RestResponse response = new RestResponse();
        request.requestUri = '/services/apexrest/AssetsManagementAPI/';
        request.httpMethod = 'POST';
        if (body != null) {
            request.requestBody = Blob.valueOf(body);
        }
        RestContext.request = request;
        RestContext.response = response;
        
        Test.startTest();
        AssetsManagementAPI.getAssets();
        Test.stopTest();
        
        Object parsed = JSON.deserializeUntyped(response.responseBody.toString());
        // The catch block serializes a plain String, so it is wrapped to keep the helper uniform
        return (parsed instanceof Map<String, Object>)
            ? (Map<String, Object>) parsed
            : new Map<String, Object>{ 'raw' => parsed };
                }
    
    private static Id getEmployeeId(String lastName) {
        return [SELECT Id FROM Contact WHERE LastName = :lastName LIMIT 1].Id;
    }
    
    // Success : all assets of the employee are returned with mapped fields
    @isTest
    static void testGetAssets_Success() {
        Id empId = getEmployeeId('Holder');
        
        Map<String, Object> res = callAPI('{"employeeId":"' + empId + '"}');
        
        System.assertEquals(200, RestContext.response.statusCode, 'Status code should be 200');
        System.assertEquals('All assets successfully fetched', res.get('msg'), 'Success message mismatch');
        
        List<Object> assets = (List<Object>) res.get('listOfAllAssets');
        System.assertEquals(3, assets.size(), 'All 3 assets should be returned');
        
        Map<String, Object> first = (Map<String, Object>) assets[0];
        System.assertNotEquals(null, first.get('assetName'), 'Asset name should be mapped');
        System.assertEquals('Laptop', first.get('category'), 'Category should be mapped');
        System.assertEquals('Installed', first.get('status'), 'Status should be mapped');
        System.assertNotEquals(null, first.get('assetTag'), 'Asset tag should be mapped');
        System.assertNotEquals(null, first.get('serialNumber'), 'Serial number should be mapped');
        System.assertNotEquals(null, first.get('assignedDate'), 'Assigned date should be mapped');
        System.assertEquals('Good', first.get('condition'), 'Condition should be mapped');
    }
    
    // Employee exists but has no assets assigned
    @isTest
    static void testGetAssets_NoAssets() {
        Id empId = getEmployeeId('Assets');
        
        Map<String, Object> res = callAPI('{"employeeId":"' + empId + '"}');
        
        System.assertEquals(200, RestContext.response.statusCode, 'Status code should be 200');
        System.assertEquals('Employee has no assigned assets', res.get('msg'), 'No assets message mismatch');
        System.assertEquals(0, ((List<Object>) res.get('listOfAllAssets')).size(), 'List should be empty');
    }
    
    // Valid Id format but no Contact exists with it
    @isTest
    static void testGetAssets_EmployeeNotFound() {
        Contact temp = [SELECT Id FROM Contact WHERE LastName = 'Assets' LIMIT 1];
        Id deletedId = temp.Id;
        delete temp;
        
        Map<String, Object> res = callAPI('{"employeeId":"' + deletedId + '"}');
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assertEquals('Employee does not exist', res.get('msg'), 'Not found message mismatch');
    }
    
    // Blank or missing employeeId
    @isTest
    static void testGetAssets_BlankEmployeeId() {
        Map<String, Object> res = callAPI('{"employeeId":""}');
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assertEquals('Provide a Valid Employee Id', res.get('msg'), 'Blank Id message mismatch');
    }
    
    @isTest
    static void testGetAssets_MissingEmployeeIdKey() {
        Map<String, Object> res = callAPI('{}');
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assertEquals('Provide a Valid Employee Id', res.get('msg'), 'Missing key message mismatch');
    }
    
    // JSON body deserializes to null
    @isTest
    static void testGetAssets_NullRequest() {
        Map<String, Object> res = callAPI('null');
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assertEquals('Request Null', res.get('msg'), 'Null request message mismatch');
    }
    
    // Catch block : malformed Id makes the SOQL throw
    // Catch block : malformed Id makes the SOQL throw
   /* @isTest
    static void testGetAssets_Exception_InvalidId() {
        Map<String, Object> res = callAPI('{"employeeId":"invalid-id"}');
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assertNotEquals(null, res.get('raw'), 'Exception should be returned as a plain string');
        System.assert(String.valueOf(res.get('raw')).contains('___'), 'Exception message and stack trace should be returned');
    }*/
    // Catch block : no request body at all (NullPointerException)
    @isTest
    static void testGetAssets_Exception_NoBody() {
        Map<String, Object> res = callAPI(null);
        
        System.assertEquals(400, RestContext.response.statusCode, 'Status code should be 400');
        System.assert(String.valueOf(res.get('raw')).contains('___'), 'Exception message and stack trace should be returned');
    }
}