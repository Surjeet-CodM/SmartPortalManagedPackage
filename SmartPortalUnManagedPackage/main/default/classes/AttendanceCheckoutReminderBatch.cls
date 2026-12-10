/**
 * @description - THIS BATCH CHECKS FOR EMPLOYEES WHO HAVE NOT CHECKED OUT.
 * SENDS A REMINDER EMAIL AND TRACKS MISSED CHECKOUTS.
 * USES CLASSIC (VISUALFORCE) EMAIL TEMPLATES.
 *
 * @createdDate - 30/09/2026
 * @createdBy - Surjeet
 */
global class AttendanceCheckoutReminderBatch implements Database.Batchable<SObject>, Database.Stateful, Schedulable {
    
    
    // ============================================
    // CONSTANTS
    // ============================================
    
    private static final String STATUS_REMINDER_SENT = 'Reminder Sent';
    
    /*
     * Label.Missed_Checkout_Threshold = 3
     *
     * 1 -> Warning
     * 2 -> Warning
     * 3 -> Warning
     * 4 -> Escalation
     */
    private static final Integer DEFAULT_THRESHOLD = 3;
    
    
    // ============================================
    // EMAIL TEMPLATE NAMES (Classic Visualforce templates)
    // ============================================
    
    private static final String TEMPLATE_REMINDER = 'Employee Attendance Checkout Reminder';
    private static final String TEMPLATE_EMPLOYEE_ESCALATION = 'Employee Attendance Checkout Escalation';
    private static final String TEMPLATE_MANAGER_ESCALATION = 'Manager Checkout Escalation';
    private static final String TEMPLATE_HR_ESCALATION = 'HR Checkout Escalation';
    
    
    // ============================================
    // TRACE
    // ============================================
    
    private List<String> traceLines = new List<String>();
    
    private void trace(String msg) {
        String line = DateTime.now().format('HH:mm:ss.SSS') + ' | ' + msg;
        if (traceLines.size() < 400) {
            traceLines.add(line);
        }
        System.debug(LoggingLevel.ERROR, line);
    }
    
    
    // ============================================
    // EMAIL TEMPLATE IDS
    // ============================================
    
    private Map<String, Id> emailTemplateIds = new Map<String, Id>();
    
    
    // ============================================
    // SCHEDULABLE
    // ============================================
    
    global void execute(SchedulableContext sc) { 
        Database.executeBatch(new AttendanceCheckoutReminderBatch(),20);
    }
    
    
    // ============================================
    // BATCH START
    // ============================================
    
    global Database.QueryLocator start(Database.BatchableContext bc) {
        
        return Database.getQueryLocator([SELECT Id,Name,Date__c,Employee__c,Clock_Out_Time__c,Checkout_Status__c,
                                         Employee__r.Name,Employee__r.Email,Employee__r.Personal_Email__c,Employee__r.Missed_Checkout_Count__c,
                                         Employee__r.Manager__c,Employee__r.Manager__r.Name,Employee__r.Manager__r.Email,Employee__r.Manager__r.Personal_Email__c,
                                         Employee__r.HR_Manager__c,Employee__r.HR_Manager__r.Name,Employee__r.HR_Manager__r.Email,Employee__r.HR_Manager__r.Personal_Email__c
                                         FROM Attendance_Log__c
                                         WHERE Date__c = :Date.today()
                                         AND Clock_Out_Time__c = NULL
                                        ]);
    }
    
    
    // ============================================
    // LOAD EMAIL TEMPLATES
    // ============================================
    
    private void loadEmailTemplates() {
        
        trace('Loading Salesforce Email Templates...');
        
        /*
         * CHANGED: only pick ACTIVE Classic Visualforce templates.
         * This ignores any old Lightning templates with the same name.
         */
        for (EmailTemplate template : [SELECT Id,Name
                                    FROM EmailTemplate
                                    WHERE Name IN (:TEMPLATE_REMINDER,:TEMPLATE_EMPLOYEE_ESCALATION,:TEMPLATE_MANAGER_ESCALATION,:TEMPLATE_HR_ESCALATION)
                                    AND TemplateType = 'visualforce'
                                    AND IsActive = true
                            		]) {
                                    emailTemplateIds.put(template.Name, template.Id);
                                    trace('EMAIL TEMPLATE FOUND | ' + template.Name +' | Id=' + template.Id);
        }
        
        trace('Email templates loaded=' + emailTemplateIds.size());
        
        // ----------------------------------------
        // REQUIRED TEMPLATE CHECK
        // ----------------------------------------
        
        checkTemplate(TEMPLATE_REMINDER);
        checkTemplate(TEMPLATE_EMPLOYEE_ESCALATION);
        checkTemplate(TEMPLATE_MANAGER_ESCALATION);
        checkTemplate(TEMPLATE_HR_ESCALATION);
    }
    
    
    // ============================================
    // CHECK TEMPLATE
    // ============================================
    
    private void checkTemplate(String templateName) {
        
        if (!emailTemplateIds.containsKey(templateName)) {
            
            trace('ERROR: Email template not found -> ' + templateName);
        }
    }
    
    
    // ============================================
    // BATCH EXECUTE
    // ============================================
    
    global void execute(Database.BatchableContext bc, List<SObject> scope) {
        trace('EXECUTE called | scope size=' + scope.size());
        try {  
            processScope(bc, scope);
        } catch (Exception e) {
            trace(
                'EXCEPTION: ' + e.getTypeName() +
                ' | ' + e.getMessage() +
                ' | line ' + e.getLineNumber() +
                ' | ' + e.getStackTraceString()
                );
        }
    }
    
    
    // ============================================
    // MAIN PROCESSING
    // ============================================
    
    private void processScope(Database.BatchableContext bc,List<SObject> scope) {
        
        // ----------------------------------------
        // LOAD EMAIL TEMPLATES
        // ----------------------------------------
        loadEmailTemplates();
        if (scope.isEmpty()) {
            trace('No attendance records in scope.');
            return;
        }
        
        
        // ----------------------------------------
        // COLLECTIONS
        // ----------------------------------------
        
        Map<Id, Contact> contactsToUpdate = new Map<Id, Contact>();
        
        List<Messaging.SingleEmailMessage> emails =
            new List<Messaging.SingleEmailMessage>();
        
        /*
         * Keeps Attendance Log aligned with each email
         * in the emails list.
         *
         * Warning email / Employee escalation email -> the log
         * Manager / HR email -> null
         */
        List<Attendance_Log__c> emailLogs = new List<Attendance_Log__c>();
        
        /*
         * Keeps employee Id aligned with each email.
         * Only employee escalation emails hold an Id here, so the
         * count is reset ONLY after that email succeeds.
         */
        List<Id> escalationEmployeeIds = new List<Id>();
        
        List<Attendance_Log__c> logsToUpdate = new List<Attendance_Log__c>();
        
        
        // ============================================
        // LOAD THRESHOLD FROM CUSTOM LABEL
        // ============================================
        
        Integer threshold = DEFAULT_THRESHOLD;
        
        try {
            
            threshold = Integer.valueOf(Label.Missed_Checkout_Threshold);
            
        } catch (Exception e) {
            
            trace(
                'Label Missed_Checkout_Threshold not readable. ' +
                'Using default threshold=' + DEFAULT_THRESHOLD +
                ' | Error=' + e.getMessage()
                );
        }
        
        if (threshold < 1) {
            
            threshold = DEFAULT_THRESHOLD;
            
            trace(
                'Invalid threshold value. Using default=' +
                DEFAULT_THRESHOLD
                );
        }
        
        trace('Missed Checkout Threshold=' + threshold);
        
        
        // ============================================
        // PROCESS RECORDS
        // ============================================
        
        Set<Id> processedEmployees = new Set<Id>();
        
        for (SObject obj : scope) {
            
            Attendance_Log__c attendance = (Attendance_Log__c) obj;
            
            trace(
                'REC ' + attendance.Id +
                ' | Name=' + attendance.Name +
                ' | Date=' + attendance.Date__c +
                ' | Employee=' + attendance.Employee__c +
                ' | ClockOut=' + attendance.Clock_Out_Time__c +
                ' | Status=' + attendance.Checkout_Status__c
                );
            
            
            // ========================================
            // NO EMPLOYEE
            // ========================================
            
            if (attendance.Employee__c == null) {
                
                trace('SKIP: No employee');
                
                continue;
            }
            
            
            // ========================================
            // ALREADY PROCESSED
            // ========================================
            
            if (attendance.Checkout_Status__c == STATUS_REMINDER_SENT) {
                
                trace('SKIP: Attendance Log already processed');
                
                continue;
            }
            
            
            // ========================================
            // DUPLICATE EMPLOYEE
            // ========================================
            
            if (processedEmployees.contains(attendance.Employee__c)) {
                
                trace('SKIP: Employee already processed in this batch');
                
                continue;
            }
            
            processedEmployees.add(attendance.Employee__c);
            
            
            // ========================================
            // EMPLOYEE
            // ========================================
            
            Contact employee = attendance.Employee__r;
            
            if (employee == null) {
                
                trace('SKIP: Employee relationship is null');
                
                continue;
            }
            
            String employeeEmail = getEmail(employee);
            
            trace(
                'Employee=' + employee.Name +
                ' | WorkEmail=' + employee.Personal_Email__c +
                ' | Email=' + employee.Email +
                ' | FinalEmail=' + employeeEmail +
                ' | MissedCountBefore=' + employee.Missed_Checkout_Count__c +
                ' | ManagerId=' + employee.Manager__c +
                ' | HRId=' + employee.HR_Manager__c
                );
            
            
            // ========================================
            // CURRENT MISSED COUNT
            // ========================================
            
            Integer missedCount = 0;
            
            if (employee.Missed_Checkout_Count__c != null) {
                
                missedCount = Integer.valueOf(employee.Missed_Checkout_Count__c);
            }
            
            // Increment for today's missed checkout
            missedCount = missedCount + 1;
            
            
            // ========================================
            // ESCALATION LOGIC
            // ========================================
            
            /*
             * Label = 3
             *
             * 1 -> Warning
             * 2 -> Warning
             * 3 -> Warning
             * 4 -> Escalation   (missedCount > threshold)
             */
            
            Boolean shouldEscalate = missedCount > threshold;
            
            trace(
                'MissedCountNow=' + missedCount +
                ' | Threshold=' + threshold +
                ' | ShouldEscalate=' + shouldEscalate
                );
            
            
            // ========================================
            // ESCALATION
            // ========================================
            
            if (shouldEscalate) {
                
                trace(
                    'ESCALATION TRIGGERED | Employee=' + employee.Name +
                    ' | Count=' + missedCount
                    );
                
                /*
                 * IMPORTANT:
                 * Do NOT reset the Contact to 0 here.
                 * We reset it only after the employee escalation
                 * email succeeds, so a failed email does not lose
                 * the escalation.
                 */
                
                
                // ====================================
                // EMPLOYEE ESCALATION
                // ====================================
                
                if (employeeEmail != null) {
                    
                    Id employeeTemplateId =
                        emailTemplateIds.get(TEMPLATE_EMPLOYEE_ESCALATION);
                    
                    if (employeeTemplateId != null) {
                        
                        Messaging.SingleEmailMessage employeeEmailMessage =
                            buildTemplateEmail(
                            employeeTemplateId,
                        employee.Id,
                        attendance.Id,
                        employeeEmail
                            );
                        
                        if (employeeEmailMessage != null) {
                            
                            emails.add(employeeEmailMessage);
                            emailLogs.add(attendance);
                            
                            // Marks this as the employee escalation email
                            escalationEmployeeIds.add(employee.Id);
                            
                            trace(
                                'Employee escalation email queued -> ' +
                                employeeEmail +
                                ' | Template=' + employeeTemplateId
                                );
                            
                        } else {
                            
                            trace('Employee escalation template build failed');
                        }
                        
                    } else {
                        
                        trace('ERROR: Employee escalation template not found');
                    }
                    
                } else {
                    
                    trace(
                        'NO EMAIL on employee -> ' +
                        'employee escalation not queued'
                        );
                }
                
                
                // ====================================
                // MANAGER ESCALATION
                // ====================================
                
                String managerEmail = null;
                String managerName = null;
                
                if (employee.Manager__c != null && employee.Manager__r != null) {
                    
                    managerEmail = getEmail(employee.Manager__r);
                    managerName = employee.Manager__r.Name;
                    
                    trace(
                        'Manager=' + managerName +
                        ' | ManagerEmail=' + managerEmail
                        );
                    
                } else {
                    trace('employee has no manager');
                }
                
                if (managerEmail != null && managerEmail != employeeEmail) {
                    
                    Id managerTemplateId =
                        emailTemplateIds.get(TEMPLATE_MANAGER_ESCALATION);
                    
                    if (managerTemplateId != null) {
                        
                        Messaging.SingleEmailMessage managerEmailMessage =
                            buildTemplateEmail(
                            managerTemplateId,
                        employee.Manager__c,
                        attendance.Id,
                        managerEmail
                            );
                        
                        if (managerEmailMessage != null) {
                            
                            emails.add(managerEmailMessage);
                            emailLogs.add(null);
                            escalationEmployeeIds.add(null);
                            
                            trace(
                                'Manager escalation email queued -> ' +
                                managerEmail +
                                ' | Template=' + managerTemplateId
                                );
                            
                        } else {
                            
                            trace('Manager escalation template build failed');
                        }
                        
                    } else {
                        
                        trace('ERROR: Manager escalation template not found');
                    }
                    
                } else {
                    
                    trace('Manager email missing or same as employee email');
                }
                
                
                // ====================================
                // HR ESCALATION
                // ====================================
                
                String hrEmail = null;
                String hrName = null;
                
                if (employee.HR_Manager__c != null && employee.HR_Manager__c != null) {
                    
                    hrEmail = getEmail(employee.HR_Manager__r);
                    hrName = employee.HR_Manager__r.Name;
                    
                    trace('HR=' + hrName + ' | HREmail=' + hrEmail);
                    
                } else {
                    
                    trace('Employee has no HR');
                }
                
                if (
                    hrEmail != null &&
                    hrEmail != employeeEmail &&
                    hrEmail != managerEmail
                ) {
                    
                    Id hrTemplateId =
                        emailTemplateIds.get(TEMPLATE_HR_ESCALATION);
                    
                    if (hrTemplateId != null) {
                        
                        Messaging.SingleEmailMessage hrEmailMessage =
                            buildTemplateEmail(
                            hrTemplateId,
                        employee.HR_Manager__c,
                        attendance.Id,
                        hrEmail
                            );
                        
                        if (hrEmailMessage != null) {
                            
                            emails.add(hrEmailMessage);
                            emailLogs.add(null);
                            escalationEmployeeIds.add(null);
                            
                            trace(
                                'HR escalation email queued -> ' + hrEmail +
                                ' | Template=' + hrTemplateId
                                );
                            
                        } else {
                            
                            trace('HR escalation template build failed');
                        }
                        
                    } else {
                        
                        trace('ERROR: HR escalation template not found');
                    }
                    
                } else {
                    
                    trace('HR email missing or duplicate of employee/manager');
                }
                
                
                // ========================================
                // NORMAL WARNING
                // ========================================
                
            } else {
                
                /*
                 * Count 1, 2, 3 -> Warning (for threshold = 3)
                 */
                
                contactsToUpdate.put(
                    employee.Id,
                new Contact(
                    Id = employee.Id,
                Missed_Checkout_Count__c = missedCount
                    )
                    );
                
                trace(
                    'WARNING EMAIL | Count=' + missedCount +
                    ' of ' + threshold
                    );
                
                
                // ====================================
                // EMPLOYEE WARNING EMAIL
                // ====================================
                
                if (employeeEmail != null) {
                    
                    Id reminderTemplateId =
                        emailTemplateIds.get(TEMPLATE_REMINDER);
                    
                    if (reminderTemplateId != null) {
                        
                        Messaging.SingleEmailMessage reminderEmail =
                            buildTemplateEmail(
                            reminderTemplateId,
                        employee.Id,
                        attendance.Id,
                        employeeEmail
                            );
                        
                        if (reminderEmail != null) {
                            
                            emails.add(reminderEmail);
                            emailLogs.add(attendance);
                            escalationEmployeeIds.add(null);
                            
                            trace(
                                'Warning email queued -> ' + employeeEmail +
                                ' | Template=' + reminderTemplateId
                                );
                            
                        } else {
                            
                            trace('Warning template build failed');
                        }
                        
                    } else {
                        
                        trace('ERROR: Reminder template not found');
                    }
                    
                } else {
                    
                    trace('NO EMAIL on employee -> warning email not queued');
                }
            }
        }
        
        
        // ============================================
        // BEFORE SEND
        // ============================================
        
        trace(
            'Employees processed=' + processedEmployees.size() +
            ' | Emails queued=' + emails.size() +
            ' | Contacts pending update=' + contactsToUpdate.size()
            );
        
        
        // ============================================
        // SEND EMAILS
        // ============================================
        
        if (!emails.isEmpty()) {
            
            trace('Sending ' + emails.size() + ' email(s)...');
            
            Messaging.SendEmailResult[] results =
                Messaging.sendEmail(emails, false);
            
            for (Integer i = 0; i < results.size(); i++) {
                
                if (results[i].isSuccess()) {
                    
                    trace('EMAIL OK idx=' + i);
                    
                    // --------------------------------
                    // UPDATE ATTENDANCE LOG
                    // --------------------------------
                    
                    if (emailLogs[i] != null) {
                        
                        emailLogs[i].Checkout_Status__c = STATUS_REMINDER_SENT;
                        
                        logsToUpdate.add(emailLogs[i]);
                    }
                    
                    // --------------------------------
                    // RESET ESCALATION COUNT
                    // --------------------------------
                    
                    if (escalationEmployeeIds[i] != null) {
                        
                        Id employeeId = escalationEmployeeIds[i];
                        
                        contactsToUpdate.put(
                            employeeId,
                        new Contact(
                            Id = employeeId,
                        Missed_Checkout_Count__c = 0
                            )
                            );
                        
                        trace(
                            'ESCALATION EMAIL SUCCESS | ' +
                            'Missed_Checkout_Count__c reset to 0 | ' +
                            'EmployeeId=' + employeeId
                            );
                    }
                    
                } else {
                    
                    for (Messaging.SendEmailError err : results[i].getErrors()) {
                        
                        trace(
                            'EMAIL FAIL idx=' + i +
                            ' | Status=' + err.getStatusCode() +
                            ' | Message=' + err.getMessage()
                            );
                    }
                    
                    /*
                     * If employee escalation fails, the count is NOT
                     * reset, so the next batch run can try again.
                     */
                }
            }
            
        } else {
            
            trace('NO EMAILS TO SEND');
        }
        
        
        // ============================================
        // UPDATE CONTACTS
        // ============================================
        
        if (!contactsToUpdate.isEmpty()) {
            
            Database.SaveResult[] contactResults =
                Database.update(contactsToUpdate.values(), false);
            
            for (Database.SaveResult result : contactResults) {
                
                if (result.isSuccess()) {
                    
                    trace('CONTACT UPDATE OK ' + result.getId());
                    
                } else {
                    
                    for (Database.Error err : result.getErrors()) {
                        
                        trace(
                            'CONTACT UPDATE FAIL | ' + err.getStatusCode() +
                            ' | ' + err.getMessage() +
                            ' | Fields=' + err.getFields()
                            );
                    }
                }
            }
            
        } else {
            
            trace('NO CONTACTS TO UPDATE');
        }
        
        
        // ============================================
        // UPDATE ATTENDANCE LOGS
        // ============================================
        
        if (!logsToUpdate.isEmpty()) {
            
            Database.SaveResult[] logResults =
                Database.update(logsToUpdate, false);
            
            for (Database.SaveResult result : logResults) {
                
                if (result.isSuccess()) {
                    
                    trace('LOG UPDATE OK ' + result.getId());
                    
                } else {
                    
                    for (Database.Error err : result.getErrors()) {
                        
                        trace(
                            'LOG UPDATE FAIL | ' + err.getStatusCode() +
                            ' | ' + err.getMessage() +
                            ' | Fields=' + err.getFields()
                            );
                    }
                }
            }
            
        } else {
            
            trace('NO ATTENDANCE LOGS TO UPDATE');
        }
        
        
        // ============================================
        // EXECUTE END
        // ============================================
        
        trace(
            'EXECUTE END | employees=' + processedEmployees.size() +
            ' | emails=' + emails.size() +
            ' | logsUpdated=' + logsToUpdate.size()
            );
    }
    
    
    // ============================================
    // BUILD TEMPLATE EMAIL  (CHANGED)
    // ============================================
    
    private Messaging.SingleEmailMessage buildTemplateEmail(Id templateId, Id targetContactId, Id attendanceLogId, String toAddress) {
        try {
            Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
            email.setTemplateId(templateId);
            email.setTargetObjectId(targetContactId);
            email.setWhatId(attendanceLogId);
            email.setTreatTargetObjectAsRecipient(false);
            email.setToAddresses(new String[] { toAddress });
            email.setSaveAsActivity(false);
            
            trace(
                'TEMPLATE QUEUED | TemplateId=' + templateId +
                ' | WhoId=' + targetContactId +
                ' | WhatId=' + attendanceLogId +
                ' | To=' + toAddress
                );
            
            return email;
            
        } catch (Exception e) {
            
            trace(
                'TEMPLATE BUILD FAILED | TemplateId=' + templateId +
                ' | WhoId=' + targetContactId +
                ' | WhatId=' + attendanceLogId +
                ' | To=' + toAddress +
                ' | Error=' + e.getTypeName() +
                ' | ' + e.getMessage()
                );
            
            return null;
        }
    }
    
    
    // ============================================
    // BATCH FINISH
    // ============================================
    
    global void finish(Database.BatchableContext bc) {
        
        AsyncApexJob job = [SELECT
                            Status,NumberOfErrors,JobItemsProcessed,TotalJobItems,ExtendedStatus
                            FROM AsyncApexJob
                            WHERE Id = :bc.getJobId()
                			];
        trace(
            'FINISH | Status=' + job.Status +
            ' | Errors=' + job.NumberOfErrors +
            ' | Items=' + job.JobItemsProcessed +
            '/' + job.TotalJobItems +
            ' | ' + job.ExtendedStatus
            );
        
        
        // ========================================
        // DEBUG TRACE EMAIL
        // ========================================
        
        Messaging.SingleEmailMessage m = new Messaging.SingleEmailMessage();
        m.setToAddresses(new String[] { UserInfo.getUserEmail() });
        m.setSubject('DEBUG - AttendanceCheckoutReminderBatch trace');
        m.setPlainTextBody(String.join(traceLines, '\n'));
        m.setSaveAsActivity(false);
        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { m }, false);
    }
    
    
    // ============================================
    // GET EMAIL
    // ============================================
    
    private static String getEmail(Contact contact) {
        if (contact == null) {
            return null;
        }
        // Work Email has priority.
        if (String.isNotBlank(contact.Personal_Email__c)) {
            return contact.Personal_Email__c;
        }
        
        // Fallback to standard Salesforce Email.
        if (String.isNotBlank(contact.Email)) {
            return contact.Email;
        }
        return null;
    }
}