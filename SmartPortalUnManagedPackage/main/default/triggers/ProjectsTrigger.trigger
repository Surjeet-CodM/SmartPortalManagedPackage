/**
 * @description Trigger for Project Object
 * @createdDate - 05/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
trigger ProjectsTrigger on Project__c (before delete) {
    
    if (Trigger.isBefore) {
        
        if (Trigger.isDelete) {
            ProjectsTriggerHandler.preventDeleteWithApprovedTimesheets(Trigger.old);
        }
    }
}