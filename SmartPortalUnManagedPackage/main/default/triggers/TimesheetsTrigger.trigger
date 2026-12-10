/**
 * @description Trigger for Timesheet Object
 * @createdDate - 05/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
trigger TimesheetsTrigger on Timesheet__c (before insert,before update,before delete) {
    
    if(Trigger.isBefore){
        
        if(Trigger.isDelete){
            TimesheetTriggerHandler.preventApprovedDelete(Trigger.old);
        }
        
        if(Trigger.isInsert || Trigger.isUpdate){
            
            if(Trigger.isUpdate){
            	TimesheetTriggerHandler.preventApprovedUpdate(Trigger.old, Trigger.newMap);
            }
            
            TimesheetTriggerHandler.timesheetValidations(Trigger.new, Trigger.oldMap, Trigger.isInsert, Trigger.isUpdate);
        }
    }
}