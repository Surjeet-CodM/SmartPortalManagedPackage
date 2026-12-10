/**
* @description       : Test class for OrgDirectoryAPI REST endpoint.
* @createdDate       : 10/11/2026
* @createdBy         : 
* @LastModifiedDate  : 
* @LastModifiedBy    : 
*/
@IsTest
private class mgmt_test_OrgDirectoryAPI {
    
    /**
* @description : Creates common test data used across all test methods.
*                Includes 5 active Employee Contacts that share the same
*                department, location and designation. The last one has no
*                work email so the personal email fallback can be tested.
*/
    @TestSetup
    static void setupData() {
        
        // ── Step 1: Record type ──────────────────────────────────────────────
        Id employeeRecordTypeId = Schema.SObjectType.Contact
            .getRecordTypeInfosByDeveloperName()
            .get('Employee')
            .getRecordTypeId();
        
        // Step 2: Employees
        List<Contact> employees = new List<Contact>();
        employees.add(buildEmployee(1, 'Alpha',   employeeRecordTypeId));
        employees.add(buildEmployee(2, 'Bravo',   employeeRecordTypeId));
        employees.add(buildEmployee(3, 'Charlie', employeeRecordTypeId));
        employees.add(buildEmployee(4, 'Delta',   employeeRecordTypeId));
        
        Contact echo = buildEmployee(5, 'Echo', employeeRecordTypeId);
        echo.Email             = null;
        echo.Personal_Email__c = 'echo.personal@113.com';
        employees.add(echo);
        
        insert employees;
    }
    
    /**
* @description : Builds one active Employee Contact with unique values
*                for the fields that must not repeat.
* @param       : idx — number from 1 to 9 used to keep the values unique.
*/
    private static Contact buildEmployee(Integer idx, String firstName, Id recordTypeId) {
        return new Contact(
            FirstName                       = firstName,
            LastName                        = 'Employee',
            Email                           = 'orgemployee' + idx + '@113.com',
            Phone                           = '987654321' + idx,
            Work_Location__c                = 'London',
            Status__c                       = 'Active',
            Join_Date__c                    = Date.newInstance(1999, 1, 1),
            Employee_Code__c                = 'ORG00' + idx,
            Work_Department__c              = 'Management',
            Work_Mode__c                    = 'Onsite',
            Designation__c                  = 'Manager',
            Job_Type__c                     = 'Full Time',
            RecordTypeId                    = recordTypeId,
            Bank_Account_Number__c          = '1234567890123456789' + idx,
            Aadhar_Number__c                = '12345678901' + idx,
            PAN__c                          = 'ABCDE123' + idx + 'F',
            UAN_Universal_Account_Number__c = '98765432109' + idx
        );
    }
    
    /**
* @description : Builds a mock RestRequest wired into RestContext
*                so the API class can read it.
* @param       : requestBodyJson — serialised JSON body string.
*                Pass null to send a request with no body.
*/
    private static void setRestContext(String requestBodyJson) {
        RestRequest req  = new RestRequest();
        RestResponse res = new RestResponse();
        
        req.requestURI  = '/services/apexrest/OrgDirectoryAPI/';
        req.httpMethod  = 'POST';
        if (requestBodyJson != null) {
            req.requestBody = Blob.valueOf(requestBodyJson);
        }
        
        RestContext.request  = req;
        RestContext.response = res;
    }
    
    /**
* @description : The API writes straight into RestContext.response and
*                its wrapper classes are private, so the response body
*                is read back as an untyped map.
*/
    private static Map<String, Object> parseResponse() {
        return (Map<String, Object>) JSON.deserializeUntyped(RestContext.response.responseBody.toString());
    }
    
    /**
* @description : Returns the employees of a parsed response as a list of maps.
*/
    private static List<Object> getEmployees(Map<String, Object> resMap) {
        return (List<Object>) resMap.get('employees');
    }
    
    /**
* @description : Returns the employee names of a parsed response.
*/
    private static Set<String> getEmployeeNames(Map<String, Object> resMap) {
        Set<String> names = new Set<String>();
        for (Object o : getEmployees(resMap)) {
            names.add((String) ((Map<String, Object>) o).get('employeeName'));
        }
        return names;
    }
    
    /**
* @description : Returns the one employee map matching the Contact Id.
*/
    private static Map<String, Object> findEmployee(Map<String, Object> resMap, Id contactId) {
        for (Object o : getEmployees(resMap)) {
            Map<String, Object> emp = (Map<String, Object>) o;
            if ((String) emp.get('employeeId') == String.valueOf(contactId)) {
                return emp;
            }
        }
        return null;
    }
    
    /**
* @description : Empty body should return the default directory:
*                every active employee with the success message.
*/
    @isTest
    static void testEmptyBody() {
        setRestContext('');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Empty body should return status 200.');
        Assert.areEqual('Organization directory retrieved successfully.', (String) resMap.get('successMessage'),
                        'Should return the success message.');
        Assert.areEqual(5, (Integer) resMap.get('totalPeople'),
                        'Total people should match the active employees.');
        Assert.areEqual(5, (Integer) resMap.get('totalListed'),
                        'All employees should fit on the first page.');
        Assert.areEqual(5, getEmployees(resMap).size(),
                        'Employees list should hold all employees.');
        Assert.areEqual(false, (Boolean) resMap.get('hasMore'),
                        'No further page should exist.');
        Assert.isNull(resMap.get('nextCursor'),
                      'Next cursor should be null when there is no further page.');
    }
    
    /**
* @description : A request with no body at all should behave the same
*                as an empty body.
*/
    @isTest
    static void testNullRequestBody() {
        setRestContext(null);
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Null body should return status 200.');
        Assert.areEqual(5, (Integer) resMap.get('totalListed'),
                        'All employees should be listed when no body is sent.');
    }
    
    /**
* @description : Every field of an employee in the response should be
*                populated from the Contact.
*/
    @isTest
    static void testEmployeeFields() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'orgemployee1@113.com' LIMIT 1];
        
        setRestContext('{}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> empMap = findEmployee(parseResponse(), emp.Id);
        
        Assert.isNotNull(empMap, 'Employee should be part of the response.');
        Assert.areEqual('Alpha Employee', (String) empMap.get('employeeName'),
                        'Name should match inserted Contact.');
        Assert.areEqual('Manager', (String) empMap.get('designation'),
                        'Designation should match inserted Contact.');
        Assert.areEqual('Management', (String) empMap.get('department'),
                        'Department should match inserted Contact.');
        Assert.areEqual('orgemployee1@113.com', (String) empMap.get('email'),
                        'Email should match inserted Contact.');
        Assert.areEqual('9876543211', (String) empMap.get('phone'),
                        'Phone should match inserted Contact.');
        Assert.areEqual('London', (String) empMap.get('location'),
                        'Location should match inserted Contact.');
    }
    
    /**
* @description : When the work email is blank the personal email
*                should be returned instead.
*/
    @isTest
    static void testPersonalEmailFallback() {
        Contact emp = [SELECT Id FROM Contact WHERE Personal_Email__c = 'echo.personal@113.com' LIMIT 1];
        
        setRestContext('{}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> empMap = findEmployee(parseResponse(), emp.Id);
        
        Assert.isNotNull(empMap, 'Employee should be part of the response.');
        Assert.areEqual('echo.personal@113.com', (String) empMap.get('email'),
                        'Personal email should be used when work email is blank.');
    }
    
    /**
* @description : The department and location names come from the picklist
*                labels and the totals should match their count.
*/
    @isTest
    static void testDepartmentAndLocationNames() {
        List<String> departmentLabels = new List<String>();
        for (Schema.PicklistEntry pe : Contact.Work_Department__c.getDescribe().getPicklistValues()) {
            departmentLabels.add(pe.getLabel());
        }
        List<String> locationLabels = new List<String>();
        for (Schema.PicklistEntry pe : Contact.Work_Location__c.getDescribe().getPicklistValues()) {
            locationLabels.add(pe.getLabel());
        }
        
        setRestContext('{}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(departmentLabels.size(), (Integer) resMap.get('totalDepartments'),
                        'Total departments should match the picklist size.');
        Assert.areEqual(locationLabels.size(), (Integer) resMap.get('totalLocations'),
                        'Total locations should match the picklist size.');
        Assert.areEqual(departmentLabels.size(), ((List<Object>) resMap.get('totalDepartmentsNames')).size(),
                        'Department names should match the picklist size.');
        Assert.areEqual(locationLabels.size(), ((List<Object>) resMap.get('totalLocationsNames')).size(),
                        'Location names should match the picklist size.');
        Assert.isTrue(((List<Object>) resMap.get('totalDepartmentsNames')).contains(departmentLabels[0]),
                      'Department names should hold the picklist labels.');
        Assert.isTrue(((List<Object>) resMap.get('totalLocationsNames')).contains(locationLabels[0]),
                      'Location names should hold the picklist labels.');
    }
    
    /**
* @description : A page size smaller than the number of employees should
*                return only that many rows plus a cursor for the next page.
*/
    @isTest
    static void testPageSize() {
        setRestContext('{"pageSize": 2}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Should return status 200.');
        Assert.areEqual(5, (Integer) resMap.get('totalPeople'),
                        'Total people should ignore the page size.');
        Assert.areEqual(2, (Integer) resMap.get('totalListed'),
                        'Only one page of employees should be listed.');
        Assert.areEqual(true, (Boolean) resMap.get('hasMore'),
                        'More employees should be available.');
        Assert.isNotNull(resMap.get('nextCursor'),
                         'Next cursor should be returned when more employees exist.');
        Assert.isNotNull(((Map<String, Object>) resMap.get('nextCursor')).get('lastId'),
                         'Next cursor should hold the last Id.');
    }
    
    /**
* @description : Walking through every page with the returned cursor should
*                return each employee exactly once.
*/
    @isTest
    static void testPaginationCoversAllEmployees() {
        Set<String> seenIds = new Set<String>();
        Integer pageCount   = 0;
        Boolean hasMore     = true;
        Map<String, Object> cursor = null;
        
        Test.startTest();
        while (hasMore && pageCount < 10) {
            Map<String, Object> reqMap = new Map<String, Object>{ 'pageSize' => 2 };
            if (cursor != null) {
                reqMap.put('lastRole', cursor.get('lastRole'));
                reqMap.put('lastId', cursor.get('lastId'));
            }
            setRestContext(JSON.serialize(reqMap));
            OrgDirectoryAPI.getOrganizationDirectory();
            
            Map<String, Object> resMap = parseResponse();
            Assert.areEqual(200, RestContext.response.statusCode,
                            'Every page should return status 200.');
            for (Object o : getEmployees(resMap)) {
                String empId = (String) ((Map<String, Object>) o).get('employeeId');
                Assert.isFalse(seenIds.contains(empId), 'Employee should not repeat across pages.');
                seenIds.add(empId);
            }
            
            hasMore = (Boolean) resMap.get('hasMore');
            cursor  = (Map<String, Object>) resMap.get('nextCursor');
            pageCount++;
        }
        Test.stopTest();
        
        Assert.areEqual(3, pageCount, '5 employees with a page size of 2 should take 3 pages.');
        Assert.areEqual(5, seenIds.size(), 'All employees should be returned across the pages.');
    }
    
    /**
* @description : A cursor with only the last Id and no last role should
*                still be accepted (the null-role branch).
*/
    @isTest
    static void testCursorWithoutLastRole() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'orgemployee1@113.com' LIMIT 1];
        
        setRestContext('{"lastId":"' + emp.Id + '"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Cursor without a role should return status 200.');
        Assert.areEqual(5, (Integer) resMap.get('totalPeople'),
                        'Total people should not be affected by the cursor.');
    }
    
    /**
* @description : A cursor with both the last role and last Id should
*                still be accepted (the role branch).
*/
    @isTest
    static void testCursorWithLastRole() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'orgemployee1@113.com' LIMIT 1];
        
        setRestContext('{"lastRole":"A","lastId":"' + emp.Id + '"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Cursor with a role should return status 200.');
        Assert.areEqual(5, (Integer) resMap.get('totalPeople'),
                        'Total people should not be affected by the cursor.');
    }
    
    /**
* @description : A page size of zero or less falls back to the default of 100.
*/
    @isTest
    static void testInvalidPageSizeUsesDefault() {
        setRestContext('{"pageSize": 0}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(5, (Integer) resMap.get('totalListed'),
                        'Default page size should list all employees.');
        Assert.areEqual(false, (Boolean) resMap.get('hasMore'),
                        'Default page size should not leave a next page.');
    }
    
    /**
* @description : A page size above 200 is capped, which is still enough
*                to list all the test employees.
*/
    @isTest
    static void testLargePageSizeIsCapped() {
        setRestContext('{"pageSize": 5000}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Large page size should still return status 200.');
        Assert.areEqual(5, (Integer) resMap.get('totalListed'),
                        'All employees should be listed.');
    }
    
    /**
* @description : Search term should match the employee name.
*/
    @isTest
    static void testSearchByName() {
        setRestContext('{"searchTerm":"Charlie"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(1, (Integer) resMap.get('totalPeople'),
                        'Only one employee should match the name.');
        Assert.isTrue(getEmployeeNames(resMap).contains('Charlie Employee'),
                      'Charlie should be returned.');
    }
    
    /**
* @description : Search term should match the email and ignore
*                the spaces around it.
*/
    @isTest
    static void testSearchByEmail() {
        setRestContext('{"searchTerm":"  orgemployee2@113.com  "}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(1, (Integer) resMap.get('totalPeople'),
                        'Only one employee should match the email.');
        Assert.isTrue(getEmployeeNames(resMap).contains('Bravo Employee'),
                      'Bravo should be returned.');
    }
    
    /**
* @description : Search term should match the designation.
*                All test employees share the same designation.
*/
    @isTest
    static void testSearchByDesignation() {
        setRestContext('{"searchTerm":"Manager"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(5, (Integer) resMap.get('totalPeople'),
                        'All employees have the Manager designation.');
    }
    
    /**
* @description : A search term that matches nobody should return an
*                empty list and not an error.
*/
    @isTest
    static void testSearchNoMatch() {
        setRestContext('{"searchTerm":"zzzNoSuchPerson"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'No match should still return status 200.');
        Assert.areEqual(0, (Integer) resMap.get('totalPeople'),
                        'Total people should be zero.');
        Assert.areEqual(0, (Integer) resMap.get('totalListed'),
                        'Nobody should be listed.');
        Assert.isTrue(getEmployees(resMap).isEmpty(),
                      'Employees list should be empty.');
        Assert.areEqual(false, (Boolean) resMap.get('hasMore'),
                        'No next page should exist.');
    }
    
    /**
* @description : Department filter should return the employees of that
*                department and nobody for a department without employees.
*/
    @isTest
    static void testFilterByDepartment() {
        setRestContext('{"department":"Management"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Assert.areEqual(5, (Integer) parseResponse().get('totalPeople'),
                        'All employees belong to the Management department.');
        
        setRestContext('{"department":"NoSuchDepartment"}');
        OrgDirectoryAPI.getOrganizationDirectory();
        
        Assert.areEqual(0, (Integer) parseResponse().get('totalPeople'),
                        'No employee should belong to an unknown department.');
    }
    
    /**
* @description : Location filter should return the employees of that
*                location and nobody for a location without employees.
*/
    @isTest
    static void testFilterByLocation() {
        setRestContext('{"location":"London"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Assert.areEqual(5, (Integer) parseResponse().get('totalPeople'),
                        'All employees belong to the London location.');
        
        setRestContext('{"location":"NoSuchLocation"}');
        OrgDirectoryAPI.getOrganizationDirectory();
        
        Assert.areEqual(0, (Integer) parseResponse().get('totalPeople'),
                        'No employee should belong to an unknown location.');
    }
    
    /**
* @description : Department, location and search filters should work
*                together and all of them have to match.
*/
    @isTest
    static void testCombinedFilters() {
        // Matches all 5 employees by department and location, narrowed down to Alpha by the search term
        setRestContext('{"department":"Management","location":"London","searchTerm":"Alpha"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(1, (Integer) resMap.get('totalPeople'),
                        'Only one employee should match all the filters.');
        Assert.isTrue(getEmployeeNames(resMap).contains('Alpha Employee'),
                      'Alpha should be returned.');
        
        // One filter that does not match is enough to get nothing
        setRestContext('{"department":"Management","location":"NoSuchLocation"}');
        OrgDirectoryAPI.getOrganizationDirectory();
        
        Assert.areEqual(0, (Integer) parseResponse().get('totalPeople'),
                        'No employee should match a conflicting department and location.');
    }
    
    /**
* @description : Employees that are not active should not be part of
*                the directory.
*/
    @isTest
    static void testInactiveEmployeeExcluded() {
        String inactiveValue = null;
        for (Schema.PicklistEntry pe : Contact.Status__c.getDescribe().getPicklistValues()) {
            if (pe.getValue() != 'Active') inactiveValue = pe.getValue();
        }
        Assert.isNotNull(inactiveValue, 'No inactive value found in Status picklist');
        
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'orgemployee3@113.com' LIMIT 1];
        emp.Status__c = inactiveValue;
        update emp;
        
        setRestContext('{}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        
        Assert.areEqual(4, (Integer) resMap.get('totalPeople'),
                        'Inactive employee should not be counted.');
        Assert.isFalse(getEmployeeNames(resMap).contains('Charlie Employee'),
                       'Inactive employee should not be listed.');
    }
    
    /**
* @description : Employee with a profile photo and a public link should get
*                the download url, everybody else should get none.
*/
    @isTest
    static void testProfilePhotoUrl() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'orgemployee1@113.com' LIMIT 1];
        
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
        
        ContentVersion cv = new ContentVersion(
            Title = 'photo', PathOnClient = 'photo.png',
            VersionData = Blob.valueOf('photo'),
            FirstPublishLocationId = emp.Id,
            Document_Category__c = categoryValue,
            Document_Type__c = typeValue);
        insert cv;
        
        // The public link the API reads the download url from
        ContentDistribution cd = new ContentDistribution(
            Name = 'photo',
            ContentVersionId = cv.Id,
            PreferencesAllowViewInBrowser = true);
        insert cd;
        cd = [SELECT ContentDownloadUrl FROM ContentDistribution WHERE Id = :cd.Id];
        
        setRestContext('{}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> resMap = parseResponse();
        Map<String, Object> withPhoto = findEmployee(resMap, emp.Id);
        
        Assert.isNotNull(withPhoto, 'Employee should be part of the response.');
        Assert.areEqual(cd.ContentDownloadUrl, (String) withPhoto.get('profilePhotoUrl'),
                        'Employee with a photo should get the download url.');
        
        Contact other = [SELECT Id FROM Contact WHERE Email = 'orgemployee2@113.com' LIMIT 1];
        Assert.isNull(findEmployee(resMap, other.Id).get('profilePhotoUrl'),
                      'Employee without a photo should get no url.');
    }
    
    /**
* @description : A profile photo that has no public link yet should
*                give an empty url and not an error.
*/
    @isTest
    static void testProfilePhotoWithoutPublicLink() {
        Contact emp = [SELECT Id FROM Contact WHERE Email = 'orgemployee1@113.com' LIMIT 1];
        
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
        
        setRestContext('{}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Map<String, Object> empMap = findEmployee(parseResponse(), emp.Id);
        
        Assert.areEqual(200, RestContext.response.statusCode,
                        'Should return status 200.');
        Assert.isNull(empMap.get('profilePhotoUrl'),
                      'Photo without a public link should give no url.');
    }
    
    // Covers the catch block
    @isTest
    static void testInvalidJson() {
        setRestContext('this is not json');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Assert.areEqual(400, RestContext.response.statusCode,
                        'Invalid JSON should return status 400.');
        Assert.isTrue(RestContext.response.responseBody.toString().contains('___'),
                      'Got: ' + RestContext.response.responseBody.toString());
    }
    
    // Covers the catch block with a body that is valid JSON but has a bad Id
    @isTest
    static void testInvalidLastId() {
        setRestContext('{"lastId":"not-an-id"}');
        
        Test.startTest();
        OrgDirectoryAPI.getOrganizationDirectory();
        Test.stopTest();
        
        Assert.areEqual(400, RestContext.response.statusCode,
                        'Invalid cursor Id should return status 400.');
        Assert.isNotNull(RestContext.response.responseBody,
                         'Error response body should not be null.');
    }
}