/**
 * @description Trigger Handler for Contact Object
 * @createdDate - 12/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class ContactsTriggerHandler {
    
    public static void preventDuplicateEmail(List<Contact> newContacts,Map<Id,Contact> oldContactMap,Boolean isInsert ,Boolean  isUpdate){
        
        String EmployeeRecordtypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName().get('Employee').getRecordTypeId();
        
        Set<String> allEmailsInDatabase = new Set<String>();
        List<Contact> allEmployees = [SELECT Id,Email,Personal_Email__c,RecordTypeId FROM Contact WHERE RecordTypeId = : EmployeeRecordtypeId];
        
        if (!allEmployees.isEmpty()) {
            
            for (Contact each : allEmployees) {
                
                if (each.Email != null) {
                    
                    allEmailsInDatabase.add(each.Email.toLowerCase());
                }
                if (each.Personal_Email__c != null) {
                    
                    allEmailsInDatabase.add(each.Personal_Email__c.toLowerCase());
                }
            }
        }
        
        // Block Insertion in case Email or Personal Email already exists in records
        if(isInsert){
            
            Set<String> allNewEmails= new Set<String>();
            List<Contact> freshContacts = newContacts;
            
            for (Contact each : freshContacts) {
                
                if (each.RecordTypeId != EmployeeRecordtypeId) {
                    continue;
                }
                
                if ((each.Email != null) && allNewEmails.contains(each.Email.toLowerCase())) {
                    each.Email.addError(GLOBAL_CONSTANTS.contacts_ERROR_DUPLICATE_EMAIL_IN_INSERT);
                }else if (each.Email != null){
                    allNewEmails.add(each.Email.toLowerCase());
                }
                
                if ((each.Personal_Email__c != null) && allNewEmails.contains(each.Personal_Email__c.toLowerCase())) {
                    each.Personal_Email__c.addError(GLOBAL_CONSTANTS.contacts_ERROR_DUPLICATE_EMAIL_IN_INSERT);
                }else if (each.Personal_Email__c != null){
                    allNewEmails.add(each.Personal_Email__c.toLowerCase());
                }
                
                if (each.Email != null && allEmailsInDatabase.contains(each.Email.toLowerCase())) {
                    each.Email.addError(GLOBAL_CONSTANTS.contacts_ERROR_EMAIL_ALREADY_REGISTERED);
                }
                
                if (each.Personal_Email__c != null && allEmailsInDatabase.contains(each.Personal_Email__c.toLowerCase())) {
                    each.Personal_Email__c.addError(GLOBAL_CONSTANTS.contacts_ERROR_EMAIL_ALREADY_REGISTERED);
                }
            }
            
        }
        
        
        // Block Updation in case new Email or Personal Email already exists in records
        if(isUpdate){
            
            Map<Id, Contact> oldContacts = oldContactMap;
            
            for (Contact contactRec : newContacts) {
                
                if (contactRec.RecordTypeId != EmployeeRecordtypeId) {
                    continue;
                }
                
                Contact oldRec = oldContacts.get(contactRec.Id);
                
                // Work Email
                if (contactRec.Email != null && contactRec.Email.toLowerCase() != (oldRec.Email == null ? null : oldRec.Email.toLowerCase())) {
                    
                    for (Contact existing : allEmployees) {
                        
                        if (existing.Id == contactRec.Id) {
                            continue;
                        }
                        
                        if ((existing.Email != null && existing.Email.equalsIgnoreCase(contactRec.Email)) || (existing.Personal_Email__c != null && existing.Personal_Email__c.equalsIgnoreCase(contactRec.Email))) {
                            contactRec.Email.addError(GLOBAL_CONSTANTS.contacts_ERROR_EMAIL_ALREADY_REGISTERED);
                            break;
                        }
                    }
                }
                
                // Personal Email
                if (contactRec.Personal_Email__c != null && contactRec.Personal_Email__c.toLowerCase() != (oldRec.Personal_Email__c == null ? null : oldRec.Personal_Email__c.toLowerCase())) {
                    
                    for (Contact existing : allEmployees) {
                        if (existing.Id == contactRec.Id) {
                            continue;
                        }
                        
                        if ((existing.Email != null && existing.Email.equalsIgnoreCase(contactRec.Personal_Email__c)) || (existing.Personal_Email__c != null && existing.Personal_Email__c.equalsIgnoreCase(contactRec.Personal_Email__c))) {
                            contactRec.Personal_Email__c.addError(GLOBAL_CONSTANTS.contacts_ERROR_EMAIL_ALREADY_REGISTERED);
                            break;
                        }
                    }
                }
            }
        }
    }
}