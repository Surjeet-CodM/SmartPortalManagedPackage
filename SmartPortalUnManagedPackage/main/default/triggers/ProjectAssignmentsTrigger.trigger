/**
 * @description Trigger for Project Assignment Object
 * @createdDate - 05/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
trigger ProjectAssignmentsTrigger on ProjectAssignment__c (before insert,before update,before delete) {
    
    if (Trigger.isBefore) {
        
        if(Trigger.isDelete){
            
            ProjectAssignmentsTriggerHandler.preventDeletionWithApprovedTimesheets(Trigger.old);
        }
        
        if (Trigger.isInsert || Trigger.isUpdate) {
            
            // ProjectAssignmentsTriggerHandler.assignmentsValidation(Trigger.new, Trigger.oldMap, Trigger.isUpdate);
        }
    }
}