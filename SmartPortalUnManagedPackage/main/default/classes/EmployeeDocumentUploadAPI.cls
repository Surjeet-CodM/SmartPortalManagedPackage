/**
 * @description REST API endpoint to upload employee documents
 * @createdDate - 26/08/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@RestResource(urlMapping = '/EmployeeDocumentUploadAPI/*')
global class EmployeeDocumentUploadAPI {
    
    public class EmployeeDocumentUploadResponse{
        String viewLink;
        String downloadLink;
        String successMessage;
        Integer docsCreated;
        Integer docLinksCreated;
        List <ContentDocumentLink> documentLinks ;
        List <ContentVersion> contentVersions ;
        List <ContentDistribution> contentDistribution ;
    }
    
    public class EmployeeDocumentUploadRequest {
        public String isUpload;
        public String isView;
        public String DocumentId;
        public Id employeeId;
        public String docName;
        public String docPath;
        public String docCategory;
        public String docType;
        public String docBase64;
    }
    
    @HttpPost
    global static void uploadDocs() {
        
        Blob docBlob ;
        ContentVersion document = new ContentVersion();
        ContentDistribution documentDistribution = new ContentDistribution();
        EmployeeDocumentUploadResponse res = new EmployeeDocumentUploadResponse();
        EmployeeDocumentUploadRequest req ;
        
        String requestBodyJSON = RestContext.request.requestBody.toString();
        
        if(String.isBlank(requestBodyJSON)){
            generateResponse(GLOBAL_CONSTANTS.docUpload_msg_REQUEST_BODY_EMPTY, GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
        }
        
        try {
            req = (EmployeeDocumentUploadRequest)JSON.deserialize(requestBodyJSON,EmployeeDocumentUploadRequest.class);
        } catch (Exception e) {
            generateResponse(GLOBAL_CONSTANTS.docUpload_msg_INVALID_REQUEST_FORMAT, GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
        }
        
        if(!String.isBlank(String.valueOf(req.employeeId))){
            
            List<Contact> emp = [SELECT Id FROM Contact WHERE Id = :req.employeeId LIMIT 1];
            if(!emp.isEmpty() && req.isUpload == 'true'){
                
                req.isView = 'false';
                if(!String.isBlank(req.docBase64)){
                    
                    if(req.docBase64.length() > GLOBAL_CONSTANTS.docUpload_MAX_BASE64_LENGTH){
                        generateResponse(GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_SIZE_TOO_LARGE, GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
                    }
                    try {
                        docBlob = EncodingUtil.base64Decode(req.docBase64);
                    } catch (Exception e) {
                        generateResponse(GLOBAL_CONSTANTS.docUpload_msg_INVALID_BASE64_DOCUMENT, GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
                    }
                }else {
                    generateResponse(GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_BASE64_REQUIRED, GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
                }
                
                document.Title = (!String.isBlank(req.docName)) ? req.docName : 'Unnamed Document';
                document.Document_Category__c = (!String.isBlank(req.docCategory)) ? req.docCategory : null;
                document.Document_Type__c = (!String.isBlank(req.docType)) ? req.docType : null;
                
                //Changes made by Surjeet on 21/10/2026
                Boolean isPhoto = (req.docType == 'Profile_Photo');
                String path = String.isBlank(req.docPath) ? '' : req.docPath.toLowerCase();
                Boolean validFile = isPhoto
                    ? (path.endsWith('.png') || path.endsWith('.jpg') || path.endsWith('.jpeg'))
                    : path.endsWith('.pdf');
                
                if (validFile) {
                    document.PathOnClient = req.docPath;
                } else {
                    generateResponse(isPhoto ? 'Profile Photo must be a PNG, JPG or JPEG image.'
                        : GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_NOT_PDF,
                    GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST);
                    return;
                }
                
                // Re-upload replaces the old passport photo (otherwise the old PDF could still be picked up)
                if (isPhoto) {
                    Set<Id> oldDocIds = new Set<Id>();
                    for (ContentVersion old : [SELECT ContentDocumentId FROM ContentVersion
                                            WHERE FirstPublishLocationId = :emp[0].Id
                    AND Document_Type__c = :req.docType AND IsLatest = true]) {
                        oldDocIds.add(old.ContentDocumentId);
                    }
                    if (!oldDocIds.isEmpty()) delete [SELECT Id FROM ContentDocument WHERE Id IN :oldDocIds];
                }
                //Changes made by Surjeet on 21/10/2026
                
                
                document.FirstPublishLocationId = emp[0].Id;
                document.VersionData = docBlob;
                
                try {
                    insert document;
                } catch (Exception e) {
                    generateResponse(e.getMessage() +'______'+ e.getStackTraceString(), GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
                }
                
                List<ContentVersion> savedDocs = [SELECT Id,Title,ContentDocumentId,ContentSize,FileType,Document_Category__c,Document_Type__c FROM ContentVersion WHERE Id = :document.Id LIMIT 1];
                if(savedDocs.isEmpty()){
                    generateResponse(GLOBAL_CONSTANTS.docUpload_msg_CONTENT_VERSION_NOT_FOUND, GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
                }
                
                
                //Changes made by Surjeet on 22/10/2026
                // Profile photo: create a permanent public link (no expiry)
                if (isPhoto) {
                    ContentDistribution photoLink = new ContentDistribution(
                        Name                             = 'Profile Photo ' + emp[0].Id,
                    ContentVersionId                 = savedDocs[0].Id,
                    PreferencesExpires               = false,
                    PreferencesAllowViewInBrowser    = true,
                    PreferencesAllowOriginalDownload = true,
                    PreferencesLinkLatestVersion     = true,
                    PreferencesNotifyOnVisit         = false
                        );
                    try {
                        insert photoLink;
                        res.contentDistribution = [SELECT Id, DistributionPublicUrl, ContentDownloadUrl
                                                FROM ContentDistribution WHERE Id = :photoLink.Id];
                    } catch (Exception e) {
                        generateResponse(e.getMessage(), GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
                    }
                }
                //Changes made by Surjeet on 22/10/2026
                
                
                List<ContentDocumentLink> savedDocLinks = [ SELECT Id,ContentDocumentId,LinkedEntityId,LinkedEntity.Name,ContentDocument.Title
                                                            FROM ContentDocumentLink 
                                                            WHERE ContentDocumentId = :savedDocs[0].ContentDocumentId AND LinkedEntityId = :emp[0].Id LIMIT 1];
                if (savedDocLinks.isEmpty()) {
                    generateResponse(GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_UPLOAD_FAILED, GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST);
                    List<contentDocument> documentsToDelete = [SELECT Id FROM ContentDocument WHERE Id = :savedDocs[0].ContentDocumentId LIMIT 1];
                    delete documentsToDelete;
                    return;
                }else {
                    res.successMessage = GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_UPLOADED_SUCCESSFULLY;
                    res.docsCreated = savedDocs.size();
                    res.docLinksCreated = savedDocLinks.size();
                    res.documentLinks = savedDocLinks;
                    res.contentVersions = savedDocs;
                    generateResponse(res, GLOBAL_CONSTANTS.docUpload_HTTP_SUCCESS);
                }
            }else if(!emp.isEmpty() && req.isView == 'true'){
                
                req.isUpload = 'false';
                if(!String.isBlank(req.DocumentId)){
                    List<ContentVersion> doc = [SELECT Id,Title FROM ContentVersion WHERE contentDocumentId = :req.DocumentId LIMIT 1];
                    if (!doc.isEmpty()) {
                        
                        documentDistribution.Name = 'Document View Link for ' + doc[0].Title;
                        documentDistribution.ContentVersionId = doc[0].Id;
                        documentDistribution.PreferencesExpires = true;
                        documentDistribution.ExpiryDate = Datetime.now().addMinutes(5);
                        documentDistribution.PreferencesAllowOriginalDownload = true;
                        documentDistribution.PreferencesAllowPDFDownload = true;
                        documentDistribution.PreferencesAllowViewInBrowser = true;
                        documentDistribution.PreferencesLinkLatestVersion = true;
                        documentDistribution.PreferencesNotifyOnVisit = false;
                        documentDistribution.RelatedRecordId = emp[0].Id;
                        
                        try {
                            insert documentDistribution;
                        } catch (DmlException e) {
                            generateResponse(e.getMessage() +'______'+ e.getStackTraceString(),GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
                        }
                        
                        List<ContentDistribution> docViewDistribution = [SELECT Id,ContentDocumentId,ContentVersionId,DistributionPublicUrl,PdfDownloadUrl,ContentDownloadUrl,ExpiryDate FROM ContentDistribution WHERE Id = :documentDistribution.Id LIMIT 1];
                        if (!docViewDistribution.isEmpty()) {
                            res.successMessage = GLOBAL_CONSTANTS.docUpload_msg_DOCUMENT_VIEW_LINK_GENERATED_SUCCESSFULLY;
                            res.viewLink = docViewDistribution[0].DistributionPublicUrl;
                            res.downloadLink = docViewDistribution[0].ContentDownloadUrl;
                            res.contentDistribution = docViewDistribution;
                        generateResponse(res, GLOBAL_CONSTANTS.docUpload_HTTP_SUCCESS);}
                    }
                }
                
            }else if(emp.isEmpty()){
                generateResponse(GLOBAL_CONSTANTS.docUpload_msg_EMPLOYEE_NOT_FOUND,GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
            }
        }else {
            generateResponse(GLOBAL_CONSTANTS.docUpload_msg_EMPLOYEE_ID_REQUIRED,GLOBAL_CONSTANTS.docUpload_HTTP_BAD_REQUEST); return;
        }
        
    }
    
    global static void generateResponse(Object errorObject, Integer errorStatusCode){
        RestContext.response.statusCode = errorStatusCode;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(errorObject));
    }
}