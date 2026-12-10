public class ContentDocumentLinkTriggerHandler {
    
    public static void validateEmployeeDocuments(List<ContentDocumentLink> newLinks) {
        
        Set<Id> employeeIds = new Set<Id>();
        Set<Id> contentDocumentIds = new Set<Id>();
        
        // Collect employee and ContentDocument IDs
        for (ContentDocumentLink link : newLinks) {
            if (link.LinkedEntityId == null || link.ContentDocumentId == null) {
                continue;
            }
            
            if (link.LinkedEntityId.getSObjectType() == Contact.SObjectType) {
                employeeIds.add(link.LinkedEntityId);
                contentDocumentIds.add(link.ContentDocumentId);
            }
        }
        
        if (employeeIds.isEmpty()) {
            return;
        }
        
        // Get employee information
        Map<Id, Contact> employeesById = new Map<Id, Contact>([SELECT Id,Job_Type__c FROM Contact WHERE Id IN :employeeIds]);
        
        // Get document types for incoming documents
        Map<Id, ContentDocument> documentsById = new Map<Id, ContentDocument>([SELECT Id,Title,LatestPublishedVersion.Document_Type__c FROM ContentDocument WHERE Id IN :contentDocumentIds]);
        
        // Get all employee document requirement metadata
        // Using getAll() instead of SOQL
        Map<String, Employee_Document_Requirement__mdt> requirementsByEmployeeType = new Map<String, Employee_Document_Requirement__mdt>();
        
        Map<String, Employee_Document_Requirement__mdt> allRequirements = Employee_Document_Requirement__mdt.getAll();
        
        for (Employee_Document_Requirement__mdt requirement : allRequirements.values()) {
            
            if (requirement.Active__c) {
                requirementsByEmployeeType.put( requirement.MasterLabel,requirement);
            }
        }
        
        // Get existing document types already linked to employees
        Map<Id, Set<String>> existingDocumentTypesByEmployee = new Map<Id, Set<String>>();
        
        for (ContentDocumentLink existingLink : [SELECT LinkedEntityId,ContentDocument.LatestPublishedVersion.Document_Type__c FROM ContentDocumentLink WHERE LinkedEntityId IN :employeeIds]) {
            if (existingLink.ContentDocument == null || existingLink.ContentDocument.LatestPublishedVersion == null) {
                continue;
            }
            
            String documentType = existingLink.ContentDocument.LatestPublishedVersion.Document_Type__c;
            
            if (String.isBlank(documentType)) {continue;}
            
            if (!existingDocumentTypesByEmployee.containsKey(existingLink.LinkedEntityId)) {
                
                existingDocumentTypesByEmployee.put(existingLink.LinkedEntityId,new Set<String>());
            }
            
            existingDocumentTypesByEmployee.get(existingLink.LinkedEntityId).add(documentType);
        }
        
        // Track duplicates within the current transaction
        Map<Id, Set<String>> incomingDocumentTypesByEmployee = new Map<Id, Set<String>>();
        
        // Validate each incoming link
        for (ContentDocumentLink link : newLinks) {
            
            if (link.LinkedEntityId == null || link.ContentDocumentId == null) {continue;}
            
            // Only validate documents linked to Contacts
            if (link.LinkedEntityId.getSObjectType() != Contact.SObjectType) {continue;}
            
            Contact employee = employeesById.get(link.LinkedEntityId);
            
            // Validate employee
            if (employee == null || String.isBlank(employee.Job_Type__c)) {
                link.addError('The employee type could not be determined.The document cannot be uploaded.');
                continue;
            }
            
            // Get requirements for employee type
            Employee_Document_Requirement__mdt requirement = requirementsByEmployeeType.get(employee.Job_Type__c);
            
            if (requirement == null) {
                link.addError('No active document requirements were found for employee type "' +employee.Job_Type__c +'".');continue;
            }
            
            // Get document
            ContentDocument document = documentsById.get(link.ContentDocumentId);
            
            if (document == null) {
                
                link.addError('The document could not be found.');continue;
            }
            
            // Make sure latest version exists
            if (document.LatestPublishedVersion == null) {
                link.addError('The latest published version of the document could not be found.'); continue;
            }
            
            // Get Document Type
            String documentType = document.LatestPublishedVersion.Document_Type__c;
            
            if (String.isBlank(documentType)) {
                link.addError('Document Type is required before the document can be uploaded.');
                continue;
            }
            
            // Make sure metadata has configured documents
            if (String.isBlank(requirement.Required_Documents__c)) {
                link.addError('No document requirements are configured for employee type "' +employee.Job_Type__c +'".');continue;
            }
            
            // Deserialize required documents
            List<String> requiredDocuments;
            
            try {
                requiredDocuments =(List<String>) JSON.deserialize(requirement.Required_Documents__c,List<String>.class);
            } catch (Exception e) {
                
                link.addError('The document requirements configuration for employee type "' +employee.Job_Type__c +'" is invalid.');continue;
            }
            
            if (requiredDocuments == null) {
                link.addError('The document requirements configuration for employee type "' +employee.Job_Type__c +'" is invalid.');continue;
            }
            
            // Check whether document type is allowed
            if (!requiredDocuments.contains(documentType)) {
                link.addError('The document "' + documentType +'" is not allowed for employee type "' +employee.Job_Type__c +'".');
                continue;
            }
            
            // Check whether employee already has this document type
            Set<String> existingTypes =existingDocumentTypesByEmployee.get(employee.Id);
            
            if (existingTypes != null &&
            existingTypes.contains(documentType)) {
                
                link.addError('The employee already has a "' + documentType +'" document uploaded.');
                
                continue;
            }
            
            // Check duplicates within the same transaction
            if (!incomingDocumentTypesByEmployee.containsKey(employee.Id)) {
                incomingDocumentTypesByEmployee.put(employee.Id,new Set<String>());
            }
            
            Set<String> incomingTypes = incomingDocumentTypesByEmployee.get(employee.Id);
            
            if (incomingTypes.contains(documentType)) {
                link.addError('Only one "' + documentType +'" document can be uploaded for an employee.');
                continue;
            }
            
            // Add document type to current transaction
            incomingTypes.add(documentType);
        }
    }
}