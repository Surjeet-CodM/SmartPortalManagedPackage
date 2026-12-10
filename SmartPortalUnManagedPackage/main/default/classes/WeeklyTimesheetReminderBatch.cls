/**
* @description
* Weekly Timesheet Reminder Batch.
* Checks the previous week's timesheets (Monday to Sunday).
*
* 1. Not submitted (Draft / Rejected / blank):
*    - email (template: Weekly Timesheet Submission Reminder) to the employee
* 2. Submitted but not approved (Submitted / Pending For Approval):
*    - email (template: Weekly Timesheet Approval Reminder) to the approver
*
* NORMAL RUN : new WeeklyTimesheetReminderBatch()          -> previous week only, all employees
* DEMO RUN   : new WeeklyTimesheetReminderBatch(contactId) -> ONE employee, previous week AND all
*                                                             older weeks that are not approved yet
*
* @createdDate 05/10/2026
* @createdBy Surjeet
*/
global class WeeklyTimesheetReminderBatch
implements Database.Batchable<SObject>, Schedulable {
    
    // Email templates (found by developer name OR by the label shown in the template list)
    private static final String DEV_SUBMIT   = 'Weekly_Timesheet_Submission_Reminder';
    private static final String DEV_APPROVAL = 'Weekly_Timesheet_Approval_Reminder';
    private static final String LABEL_SUBMIT   = 'Weekly Timesheet Submission Reminder';
    private static final String LABEL_APPROVAL = 'Weekly Timesheet Approval Reminder';
    
    private static final String SENDER_NAME = 'Smart Portal';
    
    // DEMO MODE: when set, only this employee is processed and older weeks are included
    private Id demoContactId;
    
    // Loaded at the start of every chunk (see execute)
    private Id submissionTemplateId;
    private Id approvalTemplateId;
    
    // Small holder for whoever receives a reminder
    private class Person {
        Id contactId;
        String name;
        String email;
    }
    
    // ============================================================
    // CONSTRUCTORS
    // ============================================================
    global WeeklyTimesheetReminderBatch() {}
    
    // Demo / test constructor: pass the Contact Id of the employee
    global WeeklyTimesheetReminderBatch(Id contactId) {
        this.demoContactId = contactId;
    }
    
    // ============================================================
    // SCHEDULER (optional)
    // ============================================================
    global void execute(SchedulableContext sc) {
        Database.executeBatch(new WeeklyTimesheetReminderBatch(), 200);
    }
    
    // ============================================================
    // START
    // ============================================================
    global Database.QueryLocator start(Database.BatchableContext bc) {
        
        /*
* Monday of the previous week.
* Example: batch runs Monday 05-Oct-2026 -> previous week starts 28-Sep-2026.
* format('u') returns the day number of the week (1 = Monday ... 7 = Sunday).
*/
        Date today = Date.today();
        Integer dayOfWeek = Integer.valueOf(
            DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0)).format('u')
        );
        Date currentMonday = today.addDays(-(dayOfWeek - 1));
        Date previousWeekStart = currentMonday.addDays(-7);
        
        // ---------------- DEMO MODE ----------------
        // One employee, previous week and all older weeks, not Approved yet
        if (demoContactId != null) {
            Id demoId = demoContactId;
            return Database.getQueryLocator([
                SELECT Id, Name, Status__c, Week_Start_Date__c, Week_End_Date__c,
                Employee__c, Employee__r.Name,
                Employee__r.Personal_Email__c, Employee__r.Email,
                Employee__r.Manager__c, Employee__r.Manager__r.Name,
                Employee__r.Manager__r.Personal_Email__c, Employee__r.Manager__r.Email,
                Timesheet_Approver__c, Timesheet_Approver__r.Name,
                Timesheet_Approver__r.Personal_Email__c, Timesheet_Approver__r.Email,
                Assignment__c, Assignment__r.Assignment_Manager__c,
                Assignment__r.Assignment_Manager__r.Name,
                Assignment__r.Assignment_Manager__r.Personal_Email__c,
                Assignment__r.Assignment_Manager__r.Email
                FROM Timesheet__c
                WHERE Employee__c = :demoId
                AND Week_Start_Date__c <= :previousWeekStart
                AND Assignment__r.Status__c = 'Active'
                AND Status__c != 'Approved'
            ]);
        }
        
        // ---------------- NORMAL MODE ----------------
        /*
* Previous week's timesheets that are not Approved yet,
* for employees on an Active assignment.
*/
        return Database.getQueryLocator([
            SELECT Id, Name, Status__c, Week_Start_Date__c, Week_End_Date__c,
            Employee__c, Employee__r.Name,
            Employee__r.Personal_Email__c, Employee__r.Email,
            Employee__r.Manager__c, Employee__r.Manager__r.Name,
            Employee__r.Manager__r.Personal_Email__c, Employee__r.Manager__r.Email,
            Timesheet_Approver__c, Timesheet_Approver__r.Name,
            Timesheet_Approver__r.Personal_Email__c, Timesheet_Approver__r.Email,
            Assignment__c, Assignment__r.Assignment_Manager__c,
            Assignment__r.Assignment_Manager__r.Name,
            Assignment__r.Assignment_Manager__r.Personal_Email__c,
            Assignment__r.Assignment_Manager__r.Email
            FROM Timesheet__c
            WHERE Week_Start_Date__c = :previousWeekStart
            AND Employee__c != NULL
            AND Assignment__r.Status__c = 'Active'
            AND Status__c != 'Approved'
        ]);
    }
    
    // ============================================================
    // EXECUTE: handles one chunk and sends emails
    // ============================================================
    global void execute(Database.BatchableContext bc, List<SObject> scope) {
        
        loadTemplates();
        
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        
        for (Timesheet__c ts : (List<Timesheet__c>) scope) {
            
            if (isNotSubmitted(ts.Status__c)) {
                addEmployeeReminder(ts, emails);
                
            } else if (isWaitingForApproval(ts.Status__c)) {
                addApproverReminder(ts, emails);
            }
        }
        
        if (!emails.isEmpty()) {
            sendEmails(emails);
        }
    }
    
    // ============================================================
    // FINISH
    // ============================================================
    global void finish(Database.BatchableContext bc) {
        // Nothing to do. Everything is handled per chunk in execute().
    }
    
    // ============================================================
    // FIND THE EMAIL TEMPLATES
    // ============================================================
    private void loadTemplates() {
        submissionTemplateId = null;
        approvalTemplateId = null;
        
        Set<String> devNames = new Set<String>{ DEV_SUBMIT, DEV_APPROVAL };
            Set<String> labels   = new Set<String>{ LABEL_SUBMIT, LABEL_APPROVAL };
                
                for (EmailTemplate t : [
                    SELECT Id, Name, DeveloperName
                    FROM EmailTemplate
                    WHERE IsActive = true
                    AND (DeveloperName IN :devNames OR Name IN :labels)
                ]) {
                    if (t.DeveloperName == DEV_SUBMIT || t.Name == LABEL_SUBMIT) {
                        submissionTemplateId = t.Id;
                    } else if (t.DeveloperName == DEV_APPROVAL || t.Name == LABEL_APPROVAL) {
                        approvalTemplateId = t.Id;
                    }
                }
        
        if (submissionTemplateId == null) {
            System.debug(LoggingLevel.WARN, 'Submission email template not found or not active. Plain text email will be used.');
        }
        if (approvalTemplateId == null) {
            System.debug(LoggingLevel.WARN, 'Approval email template not found or not active. Plain text email will be used.');
        }
    }
    
    // ============================================================
    // STATUS CHECKS (match the Timesheet Status picklist)
    // ============================================================
    
    // Employee still has to submit (or resubmit)
    private Boolean isNotSubmitted(String status) {
        return String.isBlank(status)
            || status == 'Draft'
            || status == 'Rejected';
    }
    
    // Employee submitted, approver has to act
    private Boolean isWaitingForApproval(String status) {
        return status == 'Submitted'
            || status == 'Pending For Approval';
    }
    
    // ============================================================
    // EMPLOYEE REMINDER
    // ============================================================
    private void addEmployeeReminder(
        Timesheet__c ts,
        List<Messaging.SingleEmailMessage> emails
    ) {
        String message = 'Your timesheet ' + ts.Name + ' for ' + weekText(ts)
            + ' has not been submitted (status: ' + ts.Status__c + '). '
            + 'Please submit it as soon as possible.';
        
        // Email (only if the employee has an email address)
        String toAddress = getEmailAddress(ts.Employee__r);
        if (toAddress != null) {
            emails.add(buildEmail(
                submissionTemplateId,
                ts.Employee__c,          // recipient of the template
                ts.Id,                   // related record (Timesheet)
                toAddress,
                'Reminder: please submit your timesheet',
                'Hi ' + ts.Employee__r.Name + ',\n\n' + message + '\n\nThank you,\n' + SENDER_NAME
            ));
        }
    }
    
    // ============================================================
    // APPROVER REMINDER
    // ============================================================
    private void addApproverReminder(
        Timesheet__c ts,
        List<Messaging.SingleEmailMessage> emails
    ) {
        Person approver = getApprover(ts);
        if (approver == null) {
            return; // no approver / manager found for this timesheet
        }
        
        String message = 'Timesheet ' + ts.Name + ' submitted by ' + ts.Employee__r.Name
            + ' for ' + weekText(ts) + ' is waiting for your approval or rejection.';
        
        // Email (only if the approver has an email address)
        if (approver.email != null) {
            emails.add(buildEmail(
                approvalTemplateId,
                approver.contactId,      // recipient of the template (the approver)
                ts.Id,                   // related record (Timesheet)
                approver.email,
                'Reminder: timesheet waiting for your approval',
                'Hi ' + approver.name + ',\n\n' + message + '\n\nThank you,\n' + SENDER_NAME
            ));
        }
    }
    
    // ============================================================
    // WHO APPROVES: Assignment Manager, then Timesheet Approver,
    // then the employee's Manager
    // ============================================================
    private Person getApprover(Timesheet__c ts) {
        Person p = new Person();
        
        if (ts.Assignment__r != null && ts.Assignment__r.Assignment_Manager__c != null) {
            p.contactId = ts.Assignment__r.Assignment_Manager__c;
            p.name  = ts.Assignment__r.Assignment_Manager__r.Name;
            p.email = getEmailAddress(ts.Assignment__r.Assignment_Manager__r);
            return p;
        }
        if (ts.Timesheet_Approver__c != null) {
            p.contactId = ts.Timesheet_Approver__c;
            p.name  = ts.Timesheet_Approver__r.Name;
            p.email = getEmailAddress(ts.Timesheet_Approver__r);
            return p;
        }
        if (ts.Employee__r != null && ts.Employee__r.Manager__c != null) {
            p.contactId = ts.Employee__r.Manager__c;
            p.name  = ts.Employee__r.Manager__r.Name;
            p.email = getEmailAddress(ts.Employee__r.Manager__r);
            return p;
        }
        return null;
    }
    
    // ============================================================
    // BUILD HELPERS
    // ============================================================
    
    /*
* Uses the email template when it was found.
*  - targetContactId: Contact used to fill the template (its recipient)
*  - timesheetId:     related record for the template's merge fields
*  - toAddress:       where the email really goes (Work Email, else Email)
* setTreatTargetObjectAsRecipient(false) makes Salesforce send to toAddress
* instead of the Contact's standard Email field.
*
* If the template was not found, a plain text email is sent instead.
*/
    private Messaging.SingleEmailMessage buildEmail(
        Id templateId, Id targetContactId, Id timesheetId,
        String toAddress, String fallbackSubject, String fallbackBody
    ) {
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ toAddress });
        mail.setSenderDisplayName(SENDER_NAME);
        
        if (templateId != null) {
            mail.setTemplateId(templateId);
            mail.setTargetObjectId(targetContactId);
            mail.setWhatId(timesheetId);
            mail.setTreatTargetObjectAsRecipient(false);
            mail.setSaveAsActivity(false);
        } else {
            mail.setSubject(fallbackSubject);
            mail.setPlainTextBody(fallbackBody);
        }
        return mail;
    }
    
    private String weekText(Timesheet__c ts) {
        String start = (ts.Week_Start_Date__c != null) ? ts.Week_Start_Date__c.format() : '';
        String stop  = (ts.Week_End_Date__c != null) ? ts.Week_End_Date__c.format() : '';
        return 'the week ' + start + ' to ' + stop;
    }
    
    // Work Email first, then the standard Email field
    private String getEmailAddress(Contact c) {
        if (c == null) return null;
        if (!String.isBlank(c.Personal_Email__c)) return c.Personal_Email__c;
        if (!String.isBlank(c.Email)) return c.Email;
        return null;
    }
    
    // ============================================================
    // SEND (log errors instead of failing silently)
    // ============================================================
    
    private void sendEmails(List<Messaging.SingleEmailMessage> emails) {
        try {
            // false = one bad email does not stop the others
            List<Messaging.SendEmailResult> results = Messaging.sendEmail(emails, false);
            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) {
                    for (Messaging.SendEmailError err : results[i].getErrors()) {
                        System.debug(LoggingLevel.ERROR,
                                     'Email NOT sent to ' + emails[i].getToAddresses()
                                     + ': ' + err.getMessage());
                    }
                }
            }
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Email sending failed: ' + e.getMessage());
        }
    }
}