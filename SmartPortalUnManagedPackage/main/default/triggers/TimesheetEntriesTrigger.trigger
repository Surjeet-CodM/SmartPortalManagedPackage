/**
 * @description Trigger For Timesheet Entry Object
 * @createdDate - 05/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
trigger TimesheetEntriesTrigger on Timesheet_entry__c (before insert,before update,before delete) {
    
    if (Trigger.isBefore) {
        
        if (Trigger.isDelete) {
            TimesheetEntriesTriggerHandler.preventApprovedDelete(Trigger.old);
        }
        
        if (Trigger.isInsert || Trigger.isUpdate) {
            
            TimesheetEntriesTriggerHandler.entriesValidations(Trigger.new, Trigger.old, Trigger.isInsert, Trigger.isUpdate);
            TimesheetEntriesTriggerHandler.checkWeekendAllowed(Trigger.new);
            TimesheetEntriesTriggerHandler.preventDuplicate(Trigger.new, Trigger.oldMap, Trigger.isUpdate);
        }
    }
}