/**
 * @description
 * Weekly Timesheet Reminder Batch (covers every condition).
 * Checks the previous week (Monday to Sunday) for every Active assignment.
 *
 * 1. NOT STARTED  - no timesheet record exists for the week (employee never opened it)
 *                   -> a DRAFT timesheet is created first, then the employee is
 *                      reminded exactly like case 2 (template email + notification).
 *                      If the Draft cannot be created, a plain text email + notification is sent.
 * 2. NOT SUBMITTED - status Draft / Rejected / blank
 *                   -> email (template: Weekly Timesheet Submission Reminder) + notification to the employee
 * 3. WAITING FOR APPROVAL - status Submitted / Pending For Approval
 *                   -> email (template: Weekly Timesheet Approval Reminder) + notification to the approver
 * 4. Approved -> nothing
 *
 * @createdDate 05/10/2026
 * @createdBy Surjeet
 */
global class TimesheetSubmissionReminderBatch
implements Database.Batchable<SObject>, Database.Stateful, Schedulable {
    
    // Email templates (found by developer name OR by the label shown in the template list)
    private static final String DEV_SUBMIT     = 'Weekly_Timesheet_Submission_Reminder';
    private static final String DEV_APPROVAL   = 'Weekly_Timesheet_Approval_Reminder';
    private static final String LABEL_SUBMIT   = 'Weekly Timesheet Submission Reminder';
    private static final String LABEL_APPROVAL = 'Weekly Timesheet Approval Reminder';
    
    // Notification settings. Add 'Timesheet Reminder' to the Notification Type picklist.
    private static final String NAME_EMPLOYEE = 'Timesheet Submission Reminder';
    private static final String NAME_APPROVER = 'Timesheet Approval Reminder';
    private static final String TYPE_EMPLOYEE = 'Timesheet Reminder';
    private static final String TYPE_APPROVER = 'Approval';
    
    // Status value used for the automatically created timesheets (must exist in the Status picklist)
    private static final String STATUS_DRAFT = 'Draft';
    
    private static final String SENDER_NAME = 'Smart Portal';
    
    // DEMO MODE: when set, only this employee is processed and older weeks are included
    private Id demoContactId;
    
    // Loaded at the start of every chunk (see execute)
    private Id submissionTemplateId;
    private Id approvalTemplateId;
    
    // ---- Debug log (kept across chunks because the batch is Stateful) ----
    private static final Integer MAX_LOG_LINES = 3000;
    private List<String> logs = new List<String>();
    private Integer droppedLogLines = 0;
    private Integer notificationsSaved = 0;
    private Integer emailsQueued = 0;
    private Integer emailsAccepted = 0;
    private Integer emailsFailed = 0;
    private Integer noAddress = 0;
    
    // Small holder for whoever receives a reminder
    private class Person {
        Id contactId;
        String name;
        String email;
    }
    
    // ============================================================
    // CONSTRUCTORS
    // ============================================================
    global TimesheetSubmissionReminderBatch() {}
    
    // Demo / test constructor: pass the Contact Id of the employee
    global TimesheetSubmissionReminderBatch(Id contactId) {
        this.demoContactId = contactId;
    }
    
    // ============================================================
    // SCHEDULER
    // ============================================================
    global void execute(SchedulableContext sc) {
        Database.executeBatch(new TimesheetSubmissionReminderBatch(), 200);
    }
    
    // ============================================================
    // START: Active assignments (one row per assignment)
    // Scope is the assignment, not the timesheet, so an employee
    // with NO timesheet record is still found.
    // ============================================================
    global Database.QueryLocator start(Database.BatchableContext bc) {
        
        log('START | mode = ' + (demoContactId != null
            ? 'DEMO for contact ' + demoContactId
            : 'NORMAL (all employees)')
            + ' | running user = ' + UserInfo.getUserName());
        
        if (demoContactId != null) {
            Id demoId = demoContactId;
            return Database.getQueryLocator([
                SELECT Id, Employee__c, Employee__r.Name,
                       Employee__r.Personal_Email__c, Employee__r.Email
                FROM ProjectAssignment__c
                WHERE Status__c = 'Active'
                  AND Employee__c = :demoId
            ]);
        }
        
        return Database.getQueryLocator([
            SELECT Id, Employee__c, Employee__r.Name,
                   Employee__r.Personal_Email__c, Employee__r.Email
            FROM ProjectAssignment__c
            WHERE Status__c = 'Active'
              AND Employee__c != NULL
        ]);
    }
    
    // ============================================================
    // EXECUTE: one chunk of assignments
    // ============================================================
    global void execute(Database.BatchableContext bc, List<SObject> scope) {
        
        loadTemplates();
        
        Date previousWeekStart = getPreviousWeekStart();
        
        // Normal run: only the previous week. Demo run: previous week and all older weeks.
        Date earliestWeek = (demoContactId != null)
            ? Date.newInstance(2000, 1, 1)
            : previousWeekStart;
        
        List<ProjectAssignment__c> assignments = (List<ProjectAssignment__c>) scope;
        
        log('CHUNK | assignments in this chunk = ' + assignments.size()
            + ' | previous week starts ' + previousWeekStart
            + ' | earliest week checked ' + earliestWeek
            + ' | submission template = ' + (submissionTemplateId != null
            ? String.valueOf(submissionTemplateId) : 'NOT FOUND (plain text will be used)')
            + ' | approval template = ' + (approvalTemplateId != null
            ? String.valueOf(approvalTemplateId) : 'NOT FOUND (plain text will be used)'));
        
        Set<Id> assignmentIds = new Set<Id>();
        for (ProjectAssignment__c pa : assignments) {
            assignmentIds.add(pa.Id);
        }
        
        // All timesheets (any status) in the date range for these assignments
        List<Timesheet__c> sheets = [
            SELECT Id, Name, Status__c, Week_Start_Date__c, Week_End_Date__c,
                   Employee__c, Employee__r.Name,
                   Employee__r.Personal_Email__c, Employee__r.Email,
                   Employee__r.Manager__c, Employee__r.Manager__r.Name,
                   Employee__r.Manager__r.Personal_Email__c, Employee__r.Manager__r.Email,
                   Assignment__c, Assignment__r.Assignment_Manager__c,
                   Assignment__r.Assignment_Manager__r.Name,
                   Assignment__r.Assignment_Manager__r.Personal_Email__c,
                   Assignment__r.Assignment_Manager__r.Email
            FROM Timesheet__c
            WHERE Assignment__c IN :assignmentIds
              AND Week_Start_Date__c >= :earliestWeek
              AND Week_Start_Date__c <= :previousWeekStart
        ];
        log('Timesheets found in the date range: ' + sheets.size());
        
        // Which assignments already have a timesheet record for the previous week?
        Set<Id> assignmentsWithPreviousWeek = new Set<Id>();
        for (Timesheet__c ts : sheets) {
            if (ts.Week_Start_Date__c == previousWeekStart) {
                assignmentsWithPreviousWeek.add(ts.Assignment__c);
            }
        }
        
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        List<Notification__c> notifications = new List<Notification__c>();
        
        // CASE 1: NOT STARTED (no record at all for the previous week)
        // -> create a Draft timesheet; it then goes through the normal "not submitted" reminder below
        List<ProjectAssignment__c> missing = new List<ProjectAssignment__c>();
        for (ProjectAssignment__c pa : assignments) {
            if (!assignmentsWithPreviousWeek.contains(pa.Id)) {
                missing.add(pa);
            }
        }
        if (!missing.isEmpty()) {
            log('NOT STARTED: ' + missing.size() + ' assignment(s) have no timesheet for the previous week -> creating Draft(s)');
            sheets.addAll(createDraftTimesheets(missing, previousWeekStart, emails, notifications));
        }
        
        // CASE 2 and 3: timesheet exists (including the Drafts just created)
        for (Timesheet__c ts : sheets) {
            if (isNotSubmitted(ts.Status__c)) {
                log('TS ' + ts.Name + ' | status = ' + ts.Status__c
                    + ' | week ' + ts.Week_Start_Date__c + ' -> remind the EMPLOYEE');
                addEmployeeReminder(ts, emails, notifications);
                
            } else if (isWaitingForApproval(ts.Status__c)) {
                log('TS ' + ts.Name + ' | status = ' + ts.Status__c
                    + ' | week ' + ts.Week_Start_Date__c + ' -> remind the APPROVER');
                addApproverReminder(ts, emails, notifications);
                
            } else {
                log('TS ' + ts.Name + ' | status = ' + ts.Status__c + ' -> nothing to do');
            }
        }
        
        log('Queued in this chunk: ' + notifications.size() + ' notification(s), '
            + emails.size() + ' email(s)');
        
        // Notifications first, then emails
        if (!notifications.isEmpty()) {
            saveNotifications(notifications);
        }
        if (!emails.isEmpty()) {
            sendEmails(emails);
        }
    }
    
    // ============================================================
    // FINISH
    // ============================================================
    global void finish(Database.BatchableContext bc) {
        log('FINISH | notifications saved ' + notificationsSaved
            + ' | emails queued ' + emailsQueued
            + ' | accepted by Salesforce ' + emailsAccepted
            + ' | failed ' + emailsFailed
            + ' | skipped (no email address) ' + noAddress
            + (droppedLogLines > 0 ? ' | log lines dropped (too many) ' + droppedLogLines : ''));
        
        saveLogFile();
    }
    
    // ============================================================
    // PREVIOUS WEEK START (Monday)
    // Example: batch runs Monday 05-Oct-2026 -> previous week starts 28-Sep-2026.
    // format('u') returns the day number of the week (1 = Monday ... 7 = Sunday).
    // ============================================================
    private static Date getPreviousWeekStart() {
        Date today = Date.today();
        Integer dayOfWeek = Integer.valueOf(
            DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0)).format('u')
            );
        Date currentMonday = today.addDays(-(dayOfWeek - 1));
        return currentMonday.addDays(-7);
    }
    
    // ============================================================
    // CREATE DRAFT TIMESHEETS for assignments that have none for the week.
    // Returns the created records (re-queried with all fields the reminders need).
    // If a Draft cannot be created, that employee gets the plain text
    // "not started" reminder instead, so nobody is missed.
    // ============================================================
    private List<Timesheet__c> createDraftTimesheets(
        List<ProjectAssignment__c> missing,
    Date weekStart,
    List<Messaging.SingleEmailMessage> emails,
    List<Notification__c> notifications
    ) {
        List<Timesheet__c> drafts = new List<Timesheet__c>();
        for (ProjectAssignment__c pa : missing) {
            drafts.add(new Timesheet__c(
                Assignment__c      = pa.Id,
            Employee__c        = pa.Employee__c,
            Week_Start_Date__c = weekStart,
            Status__c          = STATUS_DRAFT
                ));
        }
        
        // false = one failure does not stop the others
        List<Database.SaveResult> results = Database.insert(drafts, false);
        
        Set<Id> createdIds = new Set<Id>();
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                createdIds.add(results[i].getId());
                log('  Draft timesheet created ' + results[i].getId()
                    + ' for assignment ' + missing[i].Id
                    + ' (employee ' + missing[i].Employee__r.Name + ')');
            } else {
                for (Database.Error err : results[i].getErrors()) {
                    log('!!! Draft timesheet NOT created for assignment ' + missing[i].Id
                        + ': ' + err.getMessage());
                }
                // Fallback: still remind the employee (plain text)
                addNotStartedReminder(missing[i], weekStart, emails, notifications);
            }
        }
        
        if (createdIds.isEmpty()) {
            return new List<Timesheet__c>();
        }
        
        return [
            SELECT Id, Name, Status__c, Week_Start_Date__c, Week_End_Date__c,
                   Employee__c, Employee__r.Name,
                   Employee__r.Personal_Email__c, Employee__r.Email,
                   Employee__r.Manager__c, Employee__r.Manager__r.Name,
                   Employee__r.Manager__r.Personal_Email__c, Employee__r.Manager__r.Email,
                   Assignment__c, Assignment__r.Assignment_Manager__c,
                   Assignment__r.Assignment_Manager__r.Name,
                   Assignment__r.Assignment_Manager__r.Personal_Email__c,
                   Assignment__r.Assignment_Manager__r.Email
            FROM Timesheet__c
            WHERE Id IN :createdIds
        ];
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
            log('!!! Submission email template not found or not active. Plain text email will be used.');
        }
        if (approvalTemplateId == null) {
            log('!!! Approval email template not found or not active. Plain text email will be used.');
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
    // FALLBACK: NOT STARTED REMINDER (Draft could not be created)
    // Always plain text: the email template needs a Timesheet record
    // for its merge fields.
    // ============================================================
    private void addNotStartedReminder(
        ProjectAssignment__c pa,
    Date weekStart,
    List<Messaging.SingleEmailMessage> emails,
    List<Notification__c> notifications
    ) {
        String message = 'You have not started your timesheet for '
            + weekText(weekStart, weekStart.addDays(6)) + '. '
            + 'Please fill it in and submit it as soon as possible.';
        
        log('  NOT STARTED reminder (plain text) | to ' + pa.Employee__r.Name
            + ' (' + pa.Employee__c + ') | address ' + describeAddress(pa.Employee__r));
        
        // Notification (always created)
        notifications.add(buildNotification(
            pa.Employee__c, NAME_EMPLOYEE, TYPE_EMPLOYEE, message
            ));
        
        // Email (only if the employee has an email address)
        String toAddress = getEmailAddress(pa.Employee__r);
        if (toAddress != null) {
            emails.add(buildEmail(
                null,                    // no template, plain text
            pa.Employee__c,
            null,                    // no related Timesheet
            toAddress,
            'Reminder: please submit your timesheet',
            'Hi ' + pa.Employee__r.Name + ',\n\n' + message + '\n\nThank you,\n' + SENDER_NAME
                ));
            emailsQueued++;
        } else {
            noAddress++;
            log('  !!! NO EMAIL for ' + pa.Employee__r.Name + ' - only the notification is created');
        }
    }
    
    // ============================================================
    // CASE 2: EMPLOYEE REMINDER (timesheet exists but not submitted)
    // ============================================================
    private void addEmployeeReminder(
        Timesheet__c ts,
    List<Messaging.SingleEmailMessage> emails,
    List<Notification__c> notifications
    ) {
        String message = 'Your timesheet ' + ts.Name + ' for ' + weekText(ts)
            + ' has not been submitted (status: ' + ts.Status__c + '). '
            + 'Please submit it as soon as possible.';
        
        log('  EMPLOYEE reminder | ' + ts.Name + ' | to ' + ts.Employee__r.Name
            + ' (' + ts.Employee__c + ') | address ' + describeAddress(ts.Employee__r));
        
        // Notification (always created)
        notifications.add(buildNotification(
            ts.Employee__c, NAME_EMPLOYEE, TYPE_EMPLOYEE, message
            ));
        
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
            emailsQueued++;
            log('  email queued to ' + toAddress + ' using '
                + (submissionTemplateId != null ? 'the submission TEMPLATE' : 'PLAIN TEXT (template not found)'));
        } else {
            noAddress++;
            log('  !!! NO EMAIL for ' + ts.Employee__r.Name
                + ' (Work Email and Email are both blank) - only the notification is created');
        }
    }
    
    // ============================================================
    // CASE 3: APPROVER REMINDER
    // ============================================================
    private void addApproverReminder(
        Timesheet__c ts,
    List<Messaging.SingleEmailMessage> emails,
    List<Notification__c> notifications
    ) {
        Person approver = getApprover(ts);
        if (approver == null) {
            log('  !!! APPROVER reminder SKIPPED | ' + ts.Name + ' | ' + ts.Employee__r.Name
                + ' has no Manager on the Contact -> no notification and no email');
            return; // no approver / manager found for this timesheet
        }
        
        String message = 'Timesheet ' + ts.Name + ' submitted by ' + ts.Employee__r.Name
            + ' for ' + weekText(ts) + ' is waiting for your approval or rejection.';
        
        log('  APPROVER reminder | ' + ts.Name + ' | submitted by ' + ts.Employee__r.Name
            + ' | to manager ' + approver.name + ' (' + approver.contactId + ')'
            + ' | address ' + describeAddress(ts.Employee__r.Manager__r));
        
        // Notification (always created)
        notifications.add(buildNotification(
            approver.contactId, NAME_APPROVER, TYPE_APPROVER, message
            ));
        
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
            emailsQueued++;
            log('  email queued to ' + approver.email + ' using '
                + (approvalTemplateId != null ? 'the approval TEMPLATE' : 'PLAIN TEXT (template not found)'));
        } else {
            noAddress++;
            log('  !!! NO EMAIL for manager ' + approver.name
                + ' (Work Email and Email are both blank) - only the notification is created');
        }
    }
    
    // ============================================================
    // WHO APPROVES: always the employee's Manager (Contact.Manager__c)
    // ============================================================
    private Person getApprover(Timesheet__c ts) {
        if (ts.Employee__r == null || ts.Employee__r.Manager__c == null) {
            return null;
        }
        Person p = new Person();
        p.contactId = ts.Employee__r.Manager__c;
        p.name  = ts.Employee__r.Manager__r.Name;
        p.email = getEmailAddress(ts.Employee__r.Manager__r);
        return p;
    }
    
    // ============================================================
    // BUILD HELPERS
    // ============================================================
    
    private Notification__c buildNotification(
        Id recipientId, String name, String type, String message
    ) {
        return new Notification__c(
            Name         = name,
        Recipient__c = recipientId,
        Type__c      = type,
        Message__c   = message,
        Sent_Date__c = Date.today(),
        Read__c      = false
            );
    }
    
    /*
     * Uses the email template when one is passed in.
     *  - targetContactId: Contact used to fill the template (its recipient)
     *  - timesheetId:     related record for the template's merge fields
     *  - toAddress:       where the email really goes (Work Email, else Email)
     * setTreatTargetObjectAsRecipient(false) makes Salesforce send to toAddress
     * instead of the Contact's standard Email field.
     *
     * If templateId is null (template not found, or no timesheet exists),
     * a plain text email is sent instead.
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
        return weekText(ts.Week_Start_Date__c, ts.Week_End_Date__c);
    }
    
    private String weekText(Date weekStart, Date weekEnd) {
        String start = (weekStart != null) ? weekStart.format() : '';
        String stop  = (weekEnd != null) ? weekEnd.format() : '';
        return 'the week ' + start + ' to ' + stop;
    }
    
    // Work Email first, then the standard Email field
    private String getEmailAddress(Contact c) {
        if (c == null) return null;
        if (!String.isBlank(c.Personal_Email__c)) return c.Personal_Email__c;
        if (!String.isBlank(c.Email)) return c.Email;
        return null;
    }
    
    // For the log: which address will be used, where it came from, and what both fields contain
    private String describeAddress(Contact c) {
        if (c == null) return 'NO CONTACT';
        String used = getEmailAddress(c);
        String source = String.isBlank(c.Personal_Email__c)
            ? (String.isBlank(c.Email) ? 'none' : 'Email')
            : 'Work Email';
        return (used == null
            ? 'USING NOTHING (Work Email and Email are both blank)'
            : 'USING ' + used + ' (from ' + source + ')')
            + ' | Work Email = ' + c.Personal_Email__c
            + ' | Email = ' + c.Email;
    }
    
    // ============================================================
    // SAVE / SEND (every result goes to the log)
    // ============================================================
    
    private void saveNotifications(List<Notification__c> notifications) {
        List<Database.SaveResult> results = Database.insert(notifications, false);
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                notificationsSaved++;
                log('NOTIFICATION saved | recipient ' + notifications[i].Recipient__c
                    + ' | ' + notifications[i].Name);
            } else {
                for (Database.Error err : results[i].getErrors()) {
                    log('!!! NOTIFICATION NOT saved | recipient ' + notifications[i].Recipient__c
                        + ': ' + err.getMessage());
                }
            }
        }
    }
    
    private void sendEmails(List<Messaging.SingleEmailMessage> emails) {
        try {
            // false = one bad email does not stop the others
            List<Messaging.SendEmailResult> results = Messaging.sendEmail(emails, false);
            for (Integer i = 0; i < results.size(); i++) {
                String toList = String.valueOf(emails[i].getToAddresses());
                String how = (emails[i].getTemplateId() != null) ? 'template' : 'plain text';
                
                if (results[i].isSuccess()) {
                    emailsAccepted++;
                    log('EMAIL ACCEPTED by Salesforce | to ' + toList + ' | ' + how
                        + ' | related record ' + emails[i].getWhatId()
                        + ' | (accepted does not mean delivered: check Setup > Email Log Files)');
                } else {
                    emailsFailed++;
                    for (Messaging.SendEmailError err : results[i].getErrors()) {
                        log('!!! EMAIL FAILED | to ' + toList + ' | ' + how
                            + ' | ' + err.getStatusCode() + ': ' + err.getMessage());
                    }
                }
            }
        } catch (Exception e) {
            log('!!! sendEmail threw an exception: ' + e.getMessage());
        }
    }
    
    // ============================================================
    // LOGGING
    // ============================================================
    
    private void log(String msg) {
        String line = System.now().format('HH:mm:ss') + ' | ' + msg;
        System.debug(LoggingLevel.INFO, line);
        if (logs.size() < MAX_LOG_LINES) {
            logs.add(line);
        } else {
            droppedLogLines++;
        }
    }
    
    // Saves the full log as a text file: Files tab -> Owned by Me -> "TimesheetReminderLog-..."
    private void saveLogFile() {
        try {
            ContentVersion cv = new ContentVersion();
            cv.Title        = 'TimesheetReminderLog-' + System.now().format('yyyyMMdd-HHmmss');
            cv.PathOnClient = cv.Title + '.txt';
            cv.VersionData  = Blob.valueOf(String.join(logs, '\n'));
            insert cv;
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Could not save log file: ' + e.getMessage());
        }
    }
}