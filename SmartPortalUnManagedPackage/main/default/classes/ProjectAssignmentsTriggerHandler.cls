/**
 * @description TriggerHandler for Project Assignment Object Trigger
 * @createdDate - 11/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class ProjectAssignmentsTriggerHandler {
    
    public static void preventDeletionWithApprovedTimesheets(List<ProjectAssignment__c> oldAssignments){
        
        Set<Id> assignmentIds = new Set<Id>();
        for (ProjectAssignment__c assignment : oldAssignments) {
            assignmentIds.add(assignment.Id);
        }
        
        Set<Id> assignmentsWithApprovedTimesheets = new Set<Id>();
        for (Timesheet__c sheet : [ SELECT Assignment__c FROM Timesheet__c WHERE Assignment__c IN :assignmentIds AND Status__c = 'Approved' ]) {
            assignmentsWithApprovedTimesheets.add(sheet.Assignment__c);
        }
        
        for (ProjectAssignment__c assignment : oldAssignments) {
            if (assignmentsWithApprovedTimesheets.contains(assignment.Id)) {
                assignment.addError(GLOBAL_CONSTANTS.projectAssignments_ERROR_HAS_APPROVED_TIMESHEETS);
            }
        }
    }
    
    public static void assignmentsValidation(List<ProjectAssignment__c> newAssignments, Map<Id, ProjectAssignment__c> oldAssignmentsMap,Boolean isUpdate) {
        
        Decimal MAX_HOURS = 45;
        Set<Id> employeeIds = new Set<Id>();
        for (ProjectAssignment__c assignment : newAssignments) {
            
            if (assignment.Employee__c != null) {
                employeeIds.add(assignment.Employee__c);
            }
            if (isUpdate) {
                
                ProjectAssignment__c oldAssignment = oldAssignmentsMap.get(assignment.Id);
                if (oldAssignment.Employee__c != null) {
                    employeeIds.add(oldAssignment.Employee__c);
                }
            }
        }
        
        if (employeeIds.isEmpty()) {
            return;
        }
        
        Map<Id, Decimal> employeeHoursMap = new Map<Id, Decimal>();
        for (ProjectAssignment__c assignment : [ SELECT Id, Employee__c, Standard_Hours_Per_Week__c FROM ProjectAssignment__c WHERE Employee__c IN :employeeIds AND Status__c = 'Active']) {
            
            Decimal hours = assignment.Standard_Hours_Per_Week__c == null ? 0 : assignment.Standard_Hours_Per_Week__c;
            Decimal totalHours = employeeHoursMap.containsKey(assignment.Employee__c) ? employeeHoursMap.get(assignment.Employee__c) : 0;
            employeeHoursMap.put(assignment.Employee__c, totalHours + hours);
        }
        
        
        if (isUpdate) {
            for (ProjectAssignment__c newAssignment : newAssignments) {
                
                ProjectAssignment__c oldAssignment = oldAssignmentsMap.get(newAssignment.Id);
                if (oldAssignment.Status__c == 'Active' && oldAssignment.Employee__c != null) {
                    
                    Decimal oldHours = oldAssignment.Standard_Hours_Per_Week__c == null ? 0 : oldAssignment.Standard_Hours_Per_Week__c;
                    Decimal currentTotal = employeeHoursMap.containsKey(oldAssignment.Employee__c) ? employeeHoursMap.get(oldAssignment.Employee__c) : 0;
                    employeeHoursMap.put(oldAssignment.Employee__c, currentTotal - oldHours);
                }
            }
        }
        
        
        for (ProjectAssignment__c assignment : newAssignments) {
            
            if (assignment.Status__c != 'Active' || assignment.Employee__c == null) {
                continue;
            }
            
            Decimal newHours = assignment.Standard_Hours_Per_Week__c == null ? 0 : assignment.Standard_Hours_Per_Week__c;
            Decimal currentTotal = employeeHoursMap.containsKey(assignment.Employee__c) ? employeeHoursMap.get(assignment.Employee__c) : 0;
            Decimal totalHours = currentTotal + newHours;
            
            if (totalHours > MAX_HOURS) {
                assignment.addError(GLOBAL_CONSTANTS.projectAssignments_ERROR_EXCEEDS_MAX_WORKING_HOURS);
                continue;
            }
            
            employeeHoursMap.put(assignment.Employee__c, totalHours);
        }
        
    }
}