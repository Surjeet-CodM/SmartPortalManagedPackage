/**
* @description Test class for EmployeeDocumentUploadAPI
* @createdDate - 12/11/2026
* @createdBy - Abhay
* @LastModifiedDate -
* @LastModifiedBy -
*/

@isTest
private class mgmt_test_EmployeeDocumentUploadAPI {
    
    private static final String VALID_BASE64 = EncodingUtil.base64Encode(Blob.valueOf('Test document content'));
    private static final String PHOTO_TYPE   = 'Profile_Photo';
    
    // Test data shared by all test methods
    @TestSetup
    static void setupData() {
        
        Account acc = new Account(Name = 'Test Company');
        insert acc;
        
        Contact emp = new Contact(
            FirstName = 'Doc',
            LastName = 'Holder',
            AccountId = acc.Id,
            Status__c = 'Active',
            Work_Department__c = 'Development',
            Designation__c = 'Salesforce Administrator',
            Job_Type__c = 'Full Time'      // use the field and a valid value from your org
        );
        insert emp;
        
        // Existing document used by the view-link tests
        ContentVersion existing = new ContentVersion(
            Title = 'Existing Document',
            PathOnClient = 'existing.pdf',
            VersionData = Blob.valueOf('Existing content'),
            FirstPublishLocationId = emp.Id,
            Document_Category__c ='Employment',
            Document_Type__c = 'Offer Letter'
        );
        insert existing;
        
         ContentVersion existingphoto = new ContentVersion(
            Title = 'Existing Photo',
            PathOnClient = 'existingphoto.jpg',
            VersionData = Blob.valueOf('Existing Photo'),
            FirstPublishLocationId = emp.Id,
            Document_Category__c ='Identity and Personal',
            Document_Type__c = 'Profile_Photo'
        );
        insert existingphoto;
        
    }
    
    // Helper : default upload payload, tests override only what they need
    private static Map<String, Object> uploadPayload(Id empId,String docCate,String docType,String uploadType) {
        return new Map<String, Object>{
            'isUpload'   => 'true',
                'employeeId' => empId,
                'docName'    => 'Test Document',
                'docPath'    => 'test_document.'+ uploadType,
                'docBase64'  => VALID_BASE64,
                'docCategory' => docCate,
                'docType' => docType
                };
                    }
    
    private static Map<String, Object> callAPI(Map<String, Object> payload) {
        return callAPI(JSON.serialize(payload));
    }
    
    // Helper : builds the request, calls the API and returns the parsed response.
    // Error responses are plain strings, so they are wrapped under the 'raw' key.
    // No Test.startTest/stopTest here because some tests call the API twice.
    private static Map<String, Object> callAPI(String body) {
        RestRequest request = new RestRequest();
        RestResponse response = new RestResponse();
        request.requestUri = '/services/apexrest/EmployeeDocumentUploadAPI/';
        request.httpMethod = 'POST';
        request.requestBody = Blob.valueOf(body);
        RestContext.request = request;
        RestContext.response = response;
        
        EmployeeDocumentUploadAPI.uploadDocs();
        
        if (response.responseBody == null) {
            return new Map<String, Object>();
        }
        Object parsed = JSON.deserializeUntyped(response.responseBody.toString());
        return (parsed instanceof Map<String, Object>)
            ? (Map<String, Object>) parsed
            : new Map<String, Object>{ 'raw' => parsed };
                }
    
    private static Id getEmployeeId() {
        return [SELECT Id FROM Contact WHERE LastName = 'Holder' LIMIT 1].Id;
    }
    
    // ---------- Upload : success scenarios ----------
    
    @isTest
    static void testPhotoUpload(){
        Map<String, Object> payload = uploadPayload(getEmployeeId(),'Identity and Personal','Profile_Photo', 'jpg');
        Map<String, Object> res = callAPI(payload);
        system.debug('LINE___'+JSON.serialize(res));
        
        
    }
    
    // ---------- Upload : validation failures ----------
    
    @isTest
    static void testUpload_NotPdf() {
        Map<String, Object> payload = uploadPayload(getEmployeeId(),'Employment','Offer Letter', 'pdf');
        payload.put('docPath', 'document.txt');
        
        Map<String, Object> res = callAPI(payload);
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_NOT_PDF, res.get('raw'), 'Not PDF message mismatch');
    }
    
    @isTest
    static void testUpload_ProfilePhoto_InvalidExtension() {
        Map<String, Object> payload = uploadPayload(getEmployeeId(),'Employment','Offer Letter', 'pdf');
        payload.put('docType', PHOTO_TYPE);
        payload.put('docPath', 'photo.pdf');
        
        Map<String, Object> res = callAPI(payload);
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals('Profile Photo must be a PNG, JPG or JPEG image.', res.get('raw'), 'Photo extension message mismatch');
    }
    
    @isTest
    static void testUpload_Base64Missing() {
        Map<String, Object> payload = uploadPayload(getEmployeeId(),'Employment','Offer Letter', 'pdf');
        payload.put('docBase64', '');
        
        Map<String, Object> res = callAPI(payload);
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_BASE64_REQUIRED, res.get('raw'), 'Base64 required message mismatch');
    }
    
    @isTest
    static void testUpload_Base64TooLarge() {
        Map<String, Object> payload = uploadPayload(getEmployeeId(),'Employment','Offer Letter', 'pdf');
        payload.put('docBase64', 'A'.repeat(GLOBAL_CONSTANTS.docUpload_MAX_BASE64_LENGTH + 1));
        
        Map<String, Object> res = callAPI(payload);
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_SIZE_TOO_LARGE, res.get('raw'), 'Size message mismatch');
    }
    
    @isTest
    static void testUpload_InvalidBase64() {
        Map<String, Object> payload = uploadPayload(getEmployeeId(),'Employment','Offer Letter', 'pdf');
        payload.put('docBase64', '@@@@####');
        
        Map<String, Object> res = callAPI(payload);
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_INVALID_BASE64_DOCUMENT, res.get('raw'), 'Invalid base64 message mismatch');
    }
    
    // Insert failure : Title is limited to 255 characters, so 256 makes the DML throw
    @isTest
    static void testUpload_InsertFails() {
        Map<String, Object> payload = uploadPayload(getEmployeeId(),'Employment','Offer Letter', 'pdf');
        payload.put('docName', 'A'.repeat(256));
        
        Map<String, Object> res = callAPI(payload);
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assert(String.valueOf(res.get('raw')).contains('______'), 'Exception message and stack trace should be returned');
    }
    
    // ---------- Request level failures ----------
    
    @isTest
    static void testRequest_EmptyBody() {
        Map<String, Object> res = callAPI('');
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_REQUEST_BODY_EMPTY, res.get('raw'), 'Empty body message mismatch');
    }
    
    @isTest
    static void testRequest_MalformedJSON() {
        Map<String, Object> res = callAPI('{"employeeId": invalid');
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_INVALID_REQUEST_FORMAT, res.get('raw'), 'Invalid format message mismatch');
    }
    
    @isTest
    static void testRequest_MissingEmployeeId() {
        Map<String, Object> res = callAPI('{"isUpload":"true"}');
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_EMPLOYEE_ID_REQUIRED, res.get('raw'), 'Employee Id required message mismatch');
    }
    
    @isTest
    static void testRequest_EmployeeNotFound() {
        Contact temp = [SELECT Id FROM Contact WHERE LastName = 'Holder' LIMIT 1];
        Id deletedId = temp.Id;
        delete temp;
        
        Map<String, Object> res = callAPI(uploadPayload(deletedId,'Employment','Offer Letter', 'pdf'));
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST, RestContext.response.statusCode, 'Status code should be bad request');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_EMPLOYEE_NOT_FOUND, res.get('raw'), 'Employee not found message mismatch');
    }
    
    // ---------- View link ----------
    
    @isTest
    static void testView_Success() {
        Id empId = getEmployeeId();
        Id docId = [SELECT ContentDocumentId FROM ContentVersion WHERE Title = 'Existing Document' LIMIT 1].ContentDocumentId;
        
        Map<String, Object> res = callAPI(new Map<String, Object>{
            'isView'     => 'true',
                'employeeId' => empId,
                'DocumentId' => docId
                });
        
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_HTTP_SUCCESS, RestContext.response.statusCode, 'Status code should be success');
        System.assertEquals(GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_VIEW_LINK_GENERATED_SUCCESSFULLY, res.get('successMessage'), 'View link message mismatch');
        System.assertEquals(1, ((List<Object>) res.get('contentDistribution')).size(), 'One distribution should be returned');
        System.assertEquals(1, [SELECT COUNT() FROM ContentDistribution WHERE RelatedRecordId = :empId], 'Distribution should be created');
    }
    
    // The API writes no response when the document is not found, the Id is blank,
    // or neither isUpload nor isView is 'true'
    @isTest
    static void testView_NoResponseWritten() {
        Id empId = getEmployeeId();
        
        Map<String, Object> unknownDoc = callAPI(new Map<String, Object>{
            'isView' => 'true', 'employeeId' => empId, 'DocumentId' => '069000000000000AAA'
                });
        System.assert(unknownDoc.isEmpty(), 'No response expected for unknown document');
        
        Map<String, Object> blankDoc = callAPI(new Map<String, Object>{
            'isView' => 'true', 'employeeId' => empId, 'DocumentId' => ''
                });
        System.assert(blankDoc.isEmpty(), 'No response expected for blank document Id');
        
        Map<String, Object> noAction = callAPI(new Map<String, Object>{
            'employeeId' => empId
                });
        System.assert(noAction.isEmpty(), 'No response expected when no action flag is set');
        System.assertEquals(0, [SELECT COUNT() FROM ContentDistribution], 'No distribution should be created');
    }
}