/**
 * @description Trigger to prevent duplicate email addresses for Employee contact records.
 * @createdDate - 05/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
trigger ContactDuplicateEmailTrigger on Contact  (before insert,before update) {
    
    if(Trigger.isBefore){
        
        if (Trigger.isInsert || Trigger.isUpdate) {
            
            ContactsTriggerHandler.preventDuplicateEmail(Trigger.new, Trigger.oldMap, Trigger.isInsert, Trigger.isUpdate);
        }
    }
}