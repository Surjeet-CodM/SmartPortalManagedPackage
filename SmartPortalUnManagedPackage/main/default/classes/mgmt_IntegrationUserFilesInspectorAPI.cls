/**
 * @description REST API endpoint to view uploaded employee documents
 * @createdDate - 31/08/2026
 * @reCreatedDate - 03/11/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@RestResource(urlMapping = '/mgmt_IntegrationUserFilesInspectorAPI/*')
global with sharing class mgmt_IntegrationUserFilesInspectorAPI {
    
    
    class res{
        Integer znoOfVersions;
        Integer znoOfDocs;
        Integer znoOfDocLinks;
        Integer znoOfPublicLinks;
        List<ContentVersion> allversions;
        List<ContentDocument> allDocs;
        List<ContentDocumentLink> allDocLinks;
        List<ContentDistribution> allPublicLinks;
    }
    
    @HttpGet
    global static void fetchFilesData() {
        
        res response = new res();
        
        response.allversions = [SELECT Id,ContentDocumentId,IsLatest,Title,PathOnClient,IsDeleted,CreatedById,CreatedDate,ContentSize,FileType,FileExtension,Owner.Name FROM ContentVersion];
        response.allDocs = [SELECT Id,CreatedById,CreatedDate,Title,Owner.Name FROM ContentDocument];
        response.allPublicLinks = [SELECT Id,CreatedById,CreatedDate,ExpiryDate,DistributionPublicUrl,PdfDownloadUrl,Owner.Name FROM ContentDistribution];
        response.allDocLinks = [SELECT Id,LinkedEntityId,SystemModstamp,ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId IN  ('003Pv00001ODaVdIAL','003Pv00001OoihCIAR','003Pv00001QEmCJIA1',
                                                                                                                                            '003Pv00001QFGwEIAX','003Pv00001QSu3fIAD','003Pv00001QTM5vIAH','003Pv00001QTbFkIAL',
                                                                                                                                            '003Pv00001SNy1FIAT','003Pv00001Ssws0IAB','003Pv00001SyiFFIAZ','003Pv00001TKYkPIAX',
                                                                                                                                            '003Pv00001TPpQpIAL','003Pv00001UJmIVIA1','003Pv00001UKOfVIAX','003Pv00001VavopIAB',
                                                                                                                                            '003Pv00001VavoqIAB','003Pv00001VavorIAB','003Pv00001WwKeZIAV','003Pv00001XhaZNIAZ',
                                                                                                                                            '005Pv00000N4UyMIAV','005Pv00000OEAsvIAH','005Pv00000OnZ47IAF','005Pv00000PWiU9IAL',
                                                                                                                                            '005Pv00000Q4XjYIAV','005Pv00000Q4bAPIAZ','005QH000008eR05YAE','005QH000008eR1jYAE',
                                                                                                                                            '005QH000008eR1qYAE','005QH000008eVq6YAE','005QH000008ebKPYAY')];
        
        
        response.znoOfVersions = response.allversions.size();
        response.znoOfDocs = response.allDocs.size();
        response.znoOfDocLinks = response.allDocLinks.size();
        response.znoOfPublicLinks = response.allPublicLinks.size();
        delete response.allDocs;
        
        RestContext.response.statusCode = 200;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(response));
    }
}