/**
* @description Trigger Handler for Contact Object
* @createdDate - 16/11/2026
* @createdBy - abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/
@IsTest
private class mgmt_test_ContentDocumentLinkTrgrHndlr {
    
    private static Contact createEmployee() {
        Contact employee = new Contact(
            FirstName = 'Test',
            LastName = 'Employee',
            Email = 'testemployee@test.com',
            Personal_Email__c = 'personalemployee@test.com',
            Status__c = 'Active',
            Work_Department__c = 'Development',
            Designation__c = 'Salesforce Developer',
            Job_Type__c = 'Full Time',
            RecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName().get('Employee').getRecordTypeId()
        );
        
        insert employee;
        return employee;
    }
    
    private static ContentDocumentLink createDocumentLink(Id employeeId, String documentCategory, String documentType) {
        
        ContentVersion version = new ContentVersion(
            Title = 'Test Employee Document',
            PathOnClient = 'TestDocument.pdf',
            VersionData = Blob.valueOf('Test document content'),
            Document_Category__c = documentCategory,
            Document_Type__c = documentType
        );
        
        insert version;
        
        ContentVersion insertedVersion = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :version.Id
        ];
        
        return new ContentDocumentLink(
            LinkedEntityId = employeeId,
            ContentDocumentId = insertedVersion.ContentDocumentId,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
    }
    
    // Test successful document upload
    @IsTest
    static void testValidDocumentUpload() {
        
        Contact employee = createEmployee();
        
        Employee_Document_Requirement__mdt requirement = Employee_Document_Requirement__mdt.getInstance('Full_Time');
        
        System.assertNotEquals(null, requirement, 'Full Time document requirement metadata must exist.');
        System.assertEquals(true, requirement.Active__c, 'Full Time requirement must be active.');
        System.assert(!String.isBlank(requirement.Required_Documents__c));
        
        List<String> requiredDocuments = (List<String>) JSON.deserialize(
            requirement.Required_Documents__c,
            List<String>.class
        );
        
        System.assert(!requiredDocuments.isEmpty());
        
        ContentDocumentLink link = createDocumentLink(employee.Id,'Identity and Personal','Government ID Proof');
        
        Test.startTest();
        insert link;
        Test.stopTest();
        
        System.assertNotEquals(null, link.Id);
    }
    
    // Test employee with blank Job Type
    @IsTest
    static void testMissingEmployeeJobType() {
        
        Contact employee = createEmployee();
        
        employee.Job_Type__c = null;
        update employee;
        
        ContentDocumentLink link = createDocumentLink(employee.Id,'Identity and Personal','Government ID Proof');
        
        Test.startTest();
        Database.SaveResult result = Database.insert(link, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
        System.assert(
            result.getErrors()[0].getMessage().contains('employee type could not be determined')
        );
    }
    
    // Test missing document type
    @IsTest
    static void testMissingDocumentType() {
        
        Contact employee = createEmployee();
        
        ContentDocumentLink link = createDocumentLink(
            employee.Id,
            'Identity and Personal',
            null
        );
        
        Test.startTest();
        Database.SaveResult result = Database.insert(link, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
        System.assert(
            result.getErrors()[0].getMessage().contains('Document Type is required')
        );
    }
    
    // Test document type not allowed for employee type
    @IsTest
    static void testInvalidDocumentType() {
        
        Contact employee = createEmployee();
        
        ContentDocumentLink link = createDocumentLink(
            employee.Id,
            'Contractual',
            'Signed Contract/Service Agreement'
        );
        
        Test.startTest();
        Database.SaveResult result = Database.insert(link, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
        System.assert(
            result.getErrors()[0].getMessage().contains('is not allowed')
        );
    } 
    // Test duplicate document already linked to employee
    @IsTest
    static void testExistingDuplicateDocument() {
        
        Contact employee = createEmployee();
        
        Employee_Document_Requirement__mdt requirement = Employee_Document_Requirement__mdt.getInstance('Full_Time');
        
        System.assertNotEquals(null, requirement);
        
        List<String> requiredDocuments = (List<String>) JSON.deserialize(
            requirement.Required_Documents__c,
            List<String>.class
        );
        
        System.assert(!requiredDocuments.isEmpty());
        
        ContentDocumentLink firstLink = createDocumentLink(employee.Id,'Identity and Personal','Government ID Proof');
        insert firstLink;
        
        ContentDocumentLink secondLink = createDocumentLink(employee.Id,'Identity and Personal','Government ID Proof');
        
        Test.startTest();
        Database.SaveResult result = Database.insert(secondLink, false);
        Test.stopTest();
        
        System.assertEquals(false, result.isSuccess());
        System.assert(
            result.getErrors()[0].getMessage().contains('already has')
        );
    }
    
    // Test duplicate document types within the same transaction
    @IsTest
    static void testDuplicateDocumentsInSameTransaction() {
        
        Contact employee = createEmployee();
        
        Employee_Document_Requirement__mdt requirement = Employee_Document_Requirement__mdt.getInstance('Full_Time');
        
        System.assertNotEquals(null, requirement);
        
        List<String> requiredDocuments = (List<String>) JSON.deserialize(
            requirement.Required_Documents__c,
            List<String>.class
        );
        
        System.assert(!requiredDocuments.isEmpty());
        
        List<ContentDocumentLink> links = new List<ContentDocumentLink>();
        
        links.add(createDocumentLink(employee.Id,'Identity and Personal','Government ID Proof'));
        links.add(createDocumentLink(employee.Id,'Identity and Personal','Government ID Proof'));
        
        Test.startTest();
        Database.SaveResult[] results = Database.insert(links, false);
        Test.stopTest();
        
        System.assertEquals(true, results[0].isSuccess(), 'First document should succeed.');
        System.assertEquals(false, results[1].isSuccess(), 'Second document should fail.');
        
        System.assert(
            results[1].getErrors()[0].getMessage().contains('Only one')
        );
    }
}