trigger ContentDocumentLinkTrigger on ContentDocumentLink (before insert) {
    
    ContentDocumentLinkTriggerHandler.validateEmployeeDocuments(Trigger.new);
}