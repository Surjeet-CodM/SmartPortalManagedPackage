/**
 * @description TriggerHandler for Project Object Trigger
 * @createdDate - 11/08/2026
 * @createdBy - abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public with sharing class ProjectsTriggerHandler {
    
    public static void preventDeleteWithApprovedTimesheets(List<Project__c> oldProjects){
        
        Set<Id> projectIds = new Set<Id>();
        for (Project__c project : oldProjects) {
            projectIds.add(project.Id);
        }
        
        Set<Id> projectsWithApprovedTimesheets = new Set<Id>();
        for (ProjectAssignment__c assignment : [ SELECT Id, Project__c,(SELECT Id FROM Timesheets__r WHERE Status__c = 'Approved' LIMIT 1) FROM ProjectAssignment__c WHERE Project__c IN :projectIds ]) {
            if (!assignment.Timesheets__r.isEmpty()) {
                projectsWithApprovedTimesheets.add(assignment.Project__c);
            }
        }
        
        for (Project__c project : oldProjects) {
            if (projectsWithApprovedTimesheets.contains(project.Id)) {
                project.addError(GLOBAL_CONSTANTS.projects_ERROR_HAS_APPROVED_TIMESHEETS);
            }
        }
    }
    
}