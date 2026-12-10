// /**
//  * description  : Batch class to generate monthly Salary__c records for active employees on the last day of each month. It avoids duplicate
//  * creation for the same month and sends email notifications using a predefined template. Errors are logged using the
//  * Error_Log__c object.
//  *
//  * author       : Shrawan Kumar
//  * createdDate  : 16-06-2025
//  */

global class GenerateMonthlySalaryBatch implements Database.Batchable<SObject>, Database.Stateful{
    
    // public static Database.QueryLocator start(Database.BatchableContext bc) {
        //     // Implementation of the start method
        //     return Database.getQueryLocator([SELECT Id, Name FROM Contact WHERE Status__c = 'Active' AND RecordType.DeveloperName = 'Employee']);
    // }
    // public static void execute(Database.BatchableContext bc, List<Contact> contacts) {}
    // public static void finish(Database.BatchableContext bc) {}
    
    public Integer totalEmployeesFetched = 0;
    public Integer totalEmployeesProcessed = 0;
    public Integer salariesCreated = 0;
    public Integer salariesFailed = 0;
    public Integer duplicateSalarySkipped = 0;
    Id accountRecordId;
    
    
    public List<Id> employeeIds;
    public Integer salaryMonth;
    public Integer salaryYear;
    public Date creditDate;
    public Datetime batchStartTime;
    
    global GenerateMonthlySalaryBatch(List<Id> employeeIds,Date salaryCreditDate, Integer month, Integer year, Id accountId){
        this.employeeIds = employeeIds;
        this.salaryMonth = month ;
        this.salaryYear = year ;
        this.creditDate = salaryCreditDate;
        this.accountRecordId = accountId;
        this.batchStartTime = System.now();
    }
    
    global Database.QueryLocator start(Database.BatchableContext bc) {
        
        system.debug('START RAN');
        system.debug([SELECT Id,Status,NumberOfErrors,JobItemsProcessed,TotalJobItems,CreatedById,CreatedBy.Email FROM AsyncApexJob WHERE Id = :bc.getJobId()]);
        
        
        Id employeeRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByName().get(GLOBAL_CONSTANTS.EMPLOYEE_RECORD_TYPE).getRecordTypeId();
        
        system.debug(([SELECT Id, Name, Email, Basic_Salary__c, House_Rent_Allowance__c, ///// Total No of Records
                        Mode_of_Payment__c, Dearness_Allowance__c, 
                        EPF__c, Medical_Claim__c, Employee_Code__c, Work_Department__c, 
                        Designation__c, Bank_Account_Number__c, Gender__c, 
                        PAN__c, UAN_Universal_Account_Number__c, Salary__c, TDS__c//, Leave_Encashment__c
                        FROM Contact
                        WHERE Id IN :employeeIds
                        AND (Email != NULL OR Personal_Email__c != NULL)
                        AND Status__c = 'Active'
                        AND RecordTypeId = :employeeRecordTypeId 
                        ]).size() + '    ' + salaryMonth + '-' + salaryYear + accountRecordId);
        
        totalEmployeesFetched = [SELECT COUNT()
                                FROM Contact
                                WHERE Id IN :employeeIds
                                AND (Email != NULL OR Personal_Email__c != NULL)
                                AND Status__c = 'Active'
                                AND RecordTypeId = :employeeRecordTypeId ];
        
        return Database.getQueryLocator([ SELECT Id, Name, Email, Basic_Salary__c, House_Rent_Allowance__c,
                                            Mode_of_Payment__c, Dearness_Allowance__c, CTC__c,
                                            EPF__c, Medical_Claim__c, Employee_Code__c, Work_Department__c, 
                                            Designation__c, Bank_Account_Number__c, Gender__c, 
                                            PAN__c, UAN_Universal_Account_Number__c, Salary__c, TDS__c//, Leave_Encashment__c
                                            FROM Contact
                                            WHERE Id IN :employeeIds
                                            AND (Email != NULL OR Personal_Email__c != NULL)
                                            AND Status__c = 'Active'
                                            AND RecordTypeId = :employeeRecordTypeId
                                        ]);
        
    }
    
    global void execute(Database.BatchableContext bc, List<Contact> contacts) {
        
        system.debug('EXECUTE RAN'+ '    ' + salaryMonth + '-' + salaryYear);
        system.debug([SELECT Id,Status,NumberOfErrors,JobItemsProcessed,TotalJobItems,CreatedById,CreatedBy.Email FROM AsyncApexJob WHERE Id = :bc.getJobId()]);
        
        
        try {
            if (contacts == null || contacts.isEmpty()) return;
            List<Employee_Salary__c> salariesToInsert = new List<Employee_Salary__c>();
            Map<Id, Contact> contactMap = new Map<Id, Contact>();
            for(Contact con : contacts) {
                contactMap.put(con.Id, con);
            }
            //Calculating already Processed and leaveDays of employees
            Set<Id> alreadyProcessed = !contactMap.isEmpty() ? currentMonthProcessedSalary(contactMap.keyset(),salaryMonth,salaryYear) : currentMonthProcessedSalary(null,salaryMonth,salaryYear);
            Map<Id, Decimal> leaveDaysMap = !contactMap.isEmpty() ? getLeaveCount(contactMap.keyset()) : getLeaveCount(null);
            system.debug('alreadyProcessed___________' + alreadyProcessed +'_______size_______' + alreadyProcessed.size());
            system.debug('leaveDaysMap_______________' + leaveDaysMap +'_______size_______' + leaveDaysMap.size());
            // Calculating Employees Salary Records
            for (Contact con : contacts) {
                if (alreadyProcessed != null && alreadyProcessed.contains(con.Id)) {
                    duplicateSalarySkipped++;
                    continue;
                }
                try {
                    totalEmployeesProcessed++;
                    Employee_Salary__c salary = calculateEmployeeSalary(leaveDaysMap, con, salaryMonth, salaryYear, creditDate);
                    system.debug('execute_________' + salary);
                    if (salary != null) {
                        salariesToInsert.add(salary);
                    }
                } catch (Exception ex) {
                    salariesFailed++;
                    system.debug('execute inner salary calculating catch ran');
                    EventLogger.errorLog(ex, 'GenerateMonthlySalaryBatch', 'execute', 'Critical',null);
                }
            }
            system.debug('Salaries Calculated________________' + salariesToInsert.size());
            // Inserting Salary Records
            if (!salariesToInsert.isEmpty()) {
                try {
                    system.debug('execute inner try ran Salaries insert');
                    //Inserting Employee_Salary__c records
                    insert salariesToInsert;
                    //Send Email to Employees with Salary PDF Attached using VisualForce Page Email Template
                    sendEmailMessage(salariesToInsert, contactMap);
                    //Enqueue Queueable job to Create PDFs from inserted salaries records and save them linked to the salary records as contentDocuments
                    System.enqueueJob(new mgmt_salarySlipPDFQueueable(salariesToInsert));
                    salariesCreated += salariesToInsert.size();
                } catch (Exception e) {
                    salariesFailed += salariesToInsert.size();
                    system.debug('execute inner catch ran salaries insert failed');
                    EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'execute', 'Critical',null);
                }
            }
        } catch (Exception e) {
            system.debug('execute main outer catch ran');
            EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'execute', 'Critical',null);
        }
    }
    
    
    /**
     * Method Name  : currentMonthProcessedSalary
     * Description  : This method receives list of contactIds and returns Set of Processed Salary Id.
     */
    public static Set<Id> currentMonthProcessedSalary(Set<Id> contactIds,Integer salaryMonth,Integer salaryYear) {
        
        system.debug('currentMonthProcessedSalary ran_______________Ids___________' + (contactIds == null ? 0 : contactIds.size()));
        
        Date today = Date.today();
        DateTime dt = Date.newInstance(salaryYear,salaryMonth,today.day());
        Integer daysInMonth = Date.daysInMonth(dt.year(), dt.month());
        String currentMonthName = dt.format('MMMM');
        String selectedYear = dt.year() + '';
        
        Set<Id> alreadyProcessed = new Set<Id>();
        try {
            if(contactIds != null && !contactIds.isEmpty()) {
                for (Employee_Salary__c sal : [ SELECT Id, Employee__c FROM Employee_Salary__c WHERE Employee__c IN :contactIds AND Salary_Month__c =: currentMonthName AND Salary_Year__c =: selectedYear]) {
                    alreadyProcessed.add(sal.Employee__c);
                }
            }else{alreadyProcessed = null;}
        } catch (Exception e) {
            EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'execute', 'Critical',null);
            alreadyProcessed = null;
        }
        return alreadyProcessed;
    }
    
    /**
     * Method Name  : getLeaveCount
     * Description  : This method receives contactIds and returns Map of LeaveId and related no. of leave days.
     */
    public static Map<Id, Decimal> getLeaveCount(Set<Id> contactIds) {
        system.debug('getLeaveCount ran_______________Ids___________' + (contactIds == null ? 0 : contactIds.size()));
        Map<Id, Decimal> leaveDaysMap = new Map<Id, Decimal> ();
        try {
            if(contactIds != null && !contactIds.isEmpty()) {
                for (AggregateResult ar : [SELECT Employee__c contactId, SUM(Number_of_Days__c) totalLeave FROM Leave_Request__c WHERE Employee__c IN :contactIds AND Status__c = :GLOBAL_CONSTANTS.APPROVED AND CreatedDate = THIS_MONTH GROUP BY Employee__c ]) {
                    leaveDaysMap.put((Id)ar.get('contactId'), (Decimal)ar.get('totalLeave'));
                }
            }else{
                leaveDaysMap = null;
            }
            return leaveDaysMap;
        } catch (Exception e) {
            EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'execute', 'Critical',null);
            leaveDaysMap = null;
        }
        return leaveDaysMap;
    }
    
    /**
     * Method Name  : calculateEmployeeSalary
     * Description  : This method leaveDaysMap, contact record and creates salary record accordingly.
     */
    public static Employee_Salary__c calculateEmployeeSalary (Map<Id, Decimal> leaveDaysMap, Contact con, Integer salaryMonth, Integer salaryYear, Date creditDate) {
        
        system.debug('calculateEmployeeSalary ran__________' + con.Id);
        
        Employee_Salary__c salariesToInsert = new Employee_Salary__c();
        
        Date today = Date.today();
        DateTime dt = Date.newInstance(salaryYear,salaryMonth,today.day());
        Integer daysInMonth = Date.daysInMonth(dt.year(), dt.month());
        String currentMonthName = dt.format('MMMM');
        String selectedYear = dt.year() + '';
        
        
        if(con == null) return null;
        
        Decimal ctc = con.CTC__c != null ? con.CTC__c : 0;
        Decimal basic = con.Basic_Salary__c != null ? con.Basic_Salary__c : 0;
        Decimal hra = con.House_Rent_Allowance__c != null ? con.House_Rent_Allowance__c : 0;
        Decimal da = con.Dearness_Allowance__c != null ? con.Dearness_Allowance__c : 0;
        Decimal epf = con.EPF__c != null ? con.EPF__c : 0;
        Decimal med = con.Medical_Claim__c != null ? con.Medical_Claim__c : 0;
        Decimal tds = con.TDS__c != null ? con.TDS__c : 0;
        Decimal perDaySalary = con.Salary__c != null ? (con.Salary__c)/ daysInMonth : 0;
        Decimal leaveEncashment = 0 ;//con.Leave_Encashment__c != null ? con.Leave_Encashment__c : 0;
        Decimal leaveDays = leaveDaysMap != null && leaveDaysMap.containsKey(con.Id) ? leaveDaysMap.get(con.Id) : 0;
        Decimal payableDays = daysInMonth;
        Decimal leaveDeduction = 0;
        Decimal grossPay = Date.today().month() == 12 ? basic + hra + da /*+ leaveEncashment */: basic + hra + da;
        Decimal grossDeduction = epf + tds + med ;
        String modOfPay = String.isNotBlank(con.Mode_of_Payment__c) ? con.Mode_of_Payment__c : '';
        
        try {
            
            Employee_Salary__c sal = new Employee_Salary__c(Employee__c = con.Id,
            CTC__c= ctc,
            Basic_Salary__c = basic,
            HRA__c = hra,
            DA__c = da,
            Provident_Fund__c = epf,
            TDS__c = tds,
            Medical_Claim__c = med,
            Bonus__c = 0,
            Leave_Encashment__c = 0,
            Leave_Deduction_Amount__c = leaveDeduction,
            Payable_Days__c = payableDays,
            Mode_of_Payment__c = modOfPay,
            Salary_Month__c = currentMonthName,
            Salary_Year__c = selectedYear,
            Salary_Credit_Date__c = creditDate);
            
            salariesToInsert = sal;
            
        } catch (Exception e) {
            EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'execute', 'Critical',null);
            salariesToInsert = null;
        }
        return salariesToInsert;
    }
    
    /**
     * Method Name  : sendEmailMessage
     * Description  : This method receives salaryList, contact Map and sends email to contact.
     */
    public static void sendEmailMessage(List<Employee_Salary__c> salaryList, Map<Id, Contact> contactMap) {
        EmailTemplate template = [SELECT Id FROM EmailTemplate WHERE DeveloperName = :GLOBAL_CONSTANTS.SALARY_INFO LIMIT 1];
        List<Messaging.SingleEmailMessage> emailsToSend = new List<Messaging.SingleEmailMessage>();
        if(!salaryList.isEmpty()) {
            for (Employee_Salary__c salary : salaryList) {
                Contact contact = contactMap.get(salary.Employee__c);
                if (contact == null) continue;
                
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setTargetObjectId(contact.Id);
                mail.setTemplateId(template.Id);
                mail.setWhatId(salary.Id);
                mail.setTreatTargetObjectAsRecipient(true);
                mail.setSaveAsActivity(false);
                emailsToSend.add(mail);
            }
        }
        try {
            if (!emailsToSend.isEmpty()) {
                Messaging.sendEmail(emailsToSend, false);
            }
        } catch (Exception e) {
            EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'execute', 'Critical',null);
        }
    }
    
    /**
     * Method Name  : Batch Finish method
     * Description  : This method runs when batch is finished and send finish mail to the the user who created the batch job
     */
    global void finish(Database.BatchableContext bc) {
        system.debug([SELECT Id,Status,NumberOfErrors,JobItemsProcessed,TotalJobItems,CreatedById,CreatedBy.Email FROM AsyncApexJob WHERE Id = :bc.getJobId()]);
        system.debug('finish ran');
        Id batchJobId = bc.getJobId();
        AsyncApexJob jobInfo = [SELECT Id,Status,NumberOfErrors,JobItemsProcessed,TotalJobItems,CreatedById,CreatedBy.Email
                                    FROM AsyncApexJob 
                                    WHERE Id = :batchJobId];
        system.debug(jobInfo);
        
        Id batchSummaryRecordTypeId = Schema.SObjectType.Logger__c.getRecordTypeInfosByDeveloperName().get('Info').getRecordTypeId();
        
        Logger__c log = new Logger__c();
        
        log.RecordTypeId = batchSummaryRecordTypeId;
        log.Account__c = accountRecordId;
        log.Batch_Job_Id__c = jobInfo.Id;
        log.Batch_Status__c = jobInfo.Status;
        
        log.Total_Employees_Fetched__c = totalEmployeesFetched;
        log.Total_Employees_Processed__c = totalEmployeesProcessed;
        log.Salaries_Created__c = salariesCreated;
        log.Salaries_Failed__c = salariesFailed;
        log.Duplicate_Salaries_Skipped__c = duplicateSalarySkipped;
        
        log.Total_Batch_Errors__c = jobInfo.NumberOfErrors;
        log.Batch_Chunks_Processed__c = jobInfo.JobItemsProcessed;
        log.Total_Batch_Chunks__c = jobInfo.TotalJobItems;
        
        log.Start_Time__c = batchStartTime;
        log.End_Time__c = System.now();
        
        try {
            insert log;
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            
            mail.setToAddresses(new String[] { jobInfo.CreatedBy.Email });
            // mail.setToAddresses(new String[] { 'abhaysharmak91@gmail.com' });
            mail.setSubject('Salary Generation Batch Completed');
            
            String body =
                'Hello,\n\n' +
                'Your salary generation batch has completed.\n\n' +
                'Batch Status: ' + jobInfo.Status + '\n' +
                'Employees Fetched: ' + totalEmployeesFetched + '\n' +
                'Employees Processed: ' + totalEmployeesProcessed + '\n' +
                'Salaries Created: ' + salariesCreated + '\n' +
                'Salaries Failed: ' + salariesFailed + '\n' +
                'Duplicate Salaries Skipped: ' + duplicateSalarySkipped + '\n' +
                'Batch Errors: ' + jobInfo.NumberOfErrors + '\n' +
                'Chunks Processed: ' + jobInfo.JobItemsProcessed + ' of ' + jobInfo.TotalJobItems + '\n\n' +
                'Start Time: ' + batchStartTime + '\n' +
                'End Time: ' + System.now();
            
            mail.setPlainTextBody(body);
            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
        } catch (Exception e) {
            EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'execute', 'Critical',null);
        }
    }
}