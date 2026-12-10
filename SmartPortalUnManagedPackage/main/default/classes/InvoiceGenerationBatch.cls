public class InvoiceGenerationBatch implements Database.Batchable<SObject>, Database.Stateful, Schedulable {
    
    // ---- Settings that are still hardcoded ----
    @TestVisible private static String CONTRACTOR_ROLE = 'Contractor'; // Contact.Job_Type__c value
    private static final Decimal HOURS_PER_DAY    = 8;            // CHECK
    private static final String  NEW_STATUS       = 'Raised';     // CHECK: Invoice Status__c picklist value
    private static final Integer DEFAULT_DUE_DAYS = 15;           // only used if no Payment Due Day is configured
    @TestVisible private static Map<String, Tax_Rule__mdt> taxRulesOverride;
	@TestVisible private static Timesheet_Configuration__mdt configOverride;
    
    private Date thisMonthStart = Date.today().toStartOfMonth();
    private Id testContactId;   // optional: run for just one contractor while testing
    
    // ---- Logging (kept across chunks) ----
    private List<String> logs = new List<String>();
    private Integer invoicesCreated = 0;
    private Integer errorCount = 0;
    
    public InvoiceGenerationBatch() {}
    
    public InvoiceGenerationBatch(Id contactId) {
        this.testContactId = contactId;
    }
    
    // ---------------- Schedulable (runs DAILY, only acts on the generation day) ----------------
    public void execute(SchedulableContext sc) {
        Timesheet_Configuration__mdt cfg = getConfig();
        
        if (cfg != null && cfg.Invoice_Generation_Day__c != null) {
            Date today = Date.today();
            Integer lastDay = Date.daysInMonth(today.year(), today.month());
            Integer targetDay = Math.min(cfg.Invoice_Generation_Day__c.intValue(), lastDay);
            if (today.day() != targetDay) return;   // not the generation day, do nothing
        }
        Database.executeBatch(new InvoiceGenerationBatch(), 50);
    }
    
    // ---------------- Batchable (scope = Contacts, so one person is never split across chunks) ----------------
    public Database.QueryLocator start(Database.BatchableContext bc) {
        log('START | cutoff (billing only weeks before) = ' + thisMonthStart
            + ' | testContactId = ' + testContactId
            + ' | running user = ' + UserInfo.getUserName());
        
        if (testContactId != null) {
            return Database.getQueryLocator([
                SELECT Id, Name, Home_Country__c
                FROM Contact
                WHERE Id = :testContactId
            ]);
        }
        
        return Database.getQueryLocator([
            SELECT Id, Name, Home_Country__c
            FROM Contact
            WHERE Job_Type__c = :CONTRACTOR_ROLE
              AND Id IN (SELECT Employee__c FROM ProjectAssignment__c)
        ]);
    }
    
    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        Savepoint sp = Database.setSavepoint();
        String step = 'S0 begin';
        
        try {
            Map<Id, Contact> contactMap = new Map<Id, Contact>((List<Contact>) scope);
            Date cutoff = thisMonthStart;
            log('CHUNK | contractors in scope = ' + contactMap.size());
            
            step = 'S1 load metadata (tax rules, config)';
            Map<String, Tax_Rule__mdt> taxByCountry = getTaxRules();
            Timesheet_Configuration__mdt cfg = getConfig();
            log('Active tax rules: ' + taxByCountry.keySet() + ' | config found: ' + (cfg != null));
            
            step = 'S2 query timesheets (all assignments of these contractors)';
            List<Timesheet__c> sheets = [
                SELECT Id, Name, Assignment__c, Week_Start_Date__c, Weekly_Working_Hours__c,
                       Assignment__r.Employee__c, Assignment__r.Rate__c, Assignment__r.CurrencyIsoCode
                FROM Timesheet__c
                WHERE Assignment__r.Employee__c IN :contactMap.keySet()
                  AND Status__c = 'Approved'
                  AND Invoice_Number__c = null
                  AND Week_Start_Date__c < :cutoff
            ];
            log('Eligible timesheets found: ' + sheets.size());
            if (sheets.isEmpty()) {
                log('No billable timesheets in this chunk - nothing to do');
                return;
            }
            
            step = 'S3 group timesheets by person + month + currency';
            Map<String, List<Timesheet__c>> groups = new Map<String, List<Timesheet__c>>();
            for (Timesheet__c ts : sheets) {
                Date monthStart = ts.Week_Start_Date__c.toStartOfMonth();
                String key = ts.Assignment__r.Employee__c + '|' + String.valueOf(monthStart)
                    + '|' + ts.Assignment__r.CurrencyIsoCode;
                if (!groups.containsKey(key)) {
                    groups.put(key, new List<Timesheet__c>());
                }
                groups.get(key).add(ts);
            }
            log('Groups (person+month+currency): ' + groups.size());
            
            step = 'S4 build invoices';
            Date raised = Date.today();
            Date dueDate = calcDueDate(raised, cfg);
            
            List<String> keys = new List<String>();
            List<Invoice__c> invoices = new List<Invoice__c>();
            
            for (String key : groups.keySet()) {
                List<String> parts = key.split('\\|');
                Id employeeId = (Id) parts[0];
                Date monthStart = Date.valueOf(parts[1]);
                String currencyCode = parts[2];
                Contact con = contactMap.get(employeeId);
                
                Tax_Rule__mdt rule = taxByCountry.get(con.Home_Country__c);
                if (rule == null) {
                    log('SKIPPED ' + con.Name + ' ' + monthStart + ' - no active Tax Rule for country "'
                        + con.Home_Country__c + '"');
                    continue;
                }
                
                // Hours and rate per assignment
                Map<Id, Decimal> hoursByAssignment = new Map<Id, Decimal>();
                Map<Id, Decimal> rateByAssignment  = new Map<Id, Decimal>();
                Decimal totalHours = 0;
                Decimal weighted   = 0;
                
                for (Timesheet__c ts : groups.get(key)) {
                    Decimal h = (ts.Weekly_Working_Hours__c == null ? 0 : ts.Weekly_Working_Hours__c);
                    Decimal r = (ts.Assignment__r.Rate__c == null ? 0 : ts.Assignment__r.Rate__c);
                    
                    totalHours += h;
                    weighted   += h * r;
                    
                    Decimal soFar = hoursByAssignment.containsKey(ts.Assignment__c)
                        ? hoursByAssignment.get(ts.Assignment__c) : 0;
                    hoursByAssignment.put(ts.Assignment__c, soFar + h);
                    rateByAssignment.put(ts.Assignment__c, r);
                }
                
                // Weighted average rate (simple average if there are no hours at all)
                Decimal rate;
                if (totalHours > 0) {
                    rate = weighted / totalHours;
                } else {
                    Decimal sum = 0;
                    for (Decimal r : rateByAssignment.values()) sum += r;
                    rate = rateByAssignment.isEmpty() ? 0 : sum / rateByAssignment.size();
                }
                rate = rate.setScale(2);
                
                // Primary assignment = the one with the most hours
                Id primaryAssignment;
                Decimal bestHours = -1;
                for (Id aId : hoursByAssignment.keySet()) {
                    if (hoursByAssignment.get(aId) > bestHours) {
                        bestHours = hoursByAssignment.get(aId);
                        primaryAssignment = aId;
                    }
                }
                
                Invoice__c inv = new Invoice__c();
                inv.Contact__c            = employeeId;
                inv.Project_Assignment__c = primaryAssignment;   // field name on Invoice keeps the underscore
                inv.CurrencyIsoCode       = currencyCode;
                inv.Invoice_Month__c      = monthStart;
                inv.Raised_Date__c        = raised;
                inv.Payment_Due_Date__c   = dueDate;
                inv.Status__c             = NEW_STATUS;
                inv.Rate__c               = rate;
                inv.Approved_hours__c     = totalHours;
                inv.Total_Hours_Billed__c = totalHours;
                inv.Total_Days_Billed__c  = (totalHours / HOURS_PER_DAY).setScale(2);
                inv.Tax_Label__c          = rule.Tax_Label__c;
                inv.Tax_Rate_Percent__c   = rule.Tax_Rate_Percent__c;
                inv.PDF_Generated__c      = false;
                
                keys.add(key);
                invoices.add(inv);
                log('Built invoice: ' + con.Name + ' | ' + monthStart + ' | ' + currencyCode
                    + ' | assignments ' + hoursByAssignment.size() + ' | timesheets ' + groups.get(key).size()
                    + ' | hours ' + totalHours + ' | weighted rate ' + rate
                    + ' | hours by assignment ' + hoursByAssignment
                    + ' | rates ' + rateByAssignment);
            }
            
            if (invoices.isEmpty()) {
                log('No invoices built in this chunk');
                return;
            }
            
            step = 'S5 INSERT Invoice__c';
            log('Inserting ' + invoices.size() + ' invoice(s)...');
            insert invoices;   // invoices[i] matches keys[i]
            log('INSERT OK. Invoice Ids: ' + collectIds(invoices));
            
            step = 'S6 prepare timesheet update';
            List<Timesheet__c> toUpdate = new List<Timesheet__c>();
            for (Integer i = 0; i < keys.size(); i++) {
                for (Timesheet__c ts : groups.get(keys[i])) {
                    // only Id + Invoice_Number__c are sent, nothing else
                    toUpdate.add(new Timesheet__c(Id = ts.Id, Invoice_Number__c = invoices[i].Id));
                }
            }
            logFieldAccess();
            
            step = 'S7 UPDATE Timesheet__c (set Invoice_Number__c)';
            log('Updating ' + toUpdate.size() + ' timesheet(s)...');
            update toUpdate;
            invoicesCreated += invoices.size();   // counted only after the update succeeds
            log('UPDATE OK');
            
        } catch (Exception e) {
            Database.rollback(sp);   // undo the invoice insert so nothing is half-done
            errorCount++;
            logException(step, e);
        }
    }
    
    public void finish(Database.BatchableContext bc) {
        AsyncApexJob job = [
            SELECT Status, NumberOfErrors, JobItemsProcessed, TotalJobItems, ExtendedStatus
            FROM AsyncApexJob WHERE Id = :bc.getJobId()
        ];
        log('FINISH | job status ' + job.Status + ' | items ' + job.JobItemsProcessed + '/' + job.TotalJobItems
            + ' | job errors ' + job.NumberOfErrors + ' | invoices created ' + invoicesCreated
            + ' | chunks with errors ' + errorCount
            + (job.ExtendedStatus != null ? ' | extended status: ' + job.ExtendedStatus : ''));
        
        saveLogFile();
        
        // Start the PDF batch for all invoices where PDF Generated is unchecked
        Database.executeBatch(new InvoicePdfBatch(), 1);
    }
    
    // ---------------- Logging helpers ----------------
    
    private void log(String msg) {
        String line = System.now().format('HH:mm:ss') + ' | ' + msg;
        logs.add(line);
        System.debug(LoggingLevel.INFO, line);
    }
    
    private void logException(String step, Exception e) {
        log('!!!!! ERROR at step: ' + step);
        log('Type    : ' + e.getTypeName());
        log('Message : ' + e.getMessage());
        log('Line    : ' + e.getLineNumber());
        log('Cause   : ' + (e.getCause() != null ? e.getCause().getMessage() : 'none'));
        log('Stack   : ' + e.getStackTraceString());
        
        if (e instanceof DmlException) {
            DmlException de = (DmlException) e;
            for (Integer i = 0; i < de.getNumDml(); i++) {
                log('DML #' + i + ' | row ' + de.getDmlIndex(i) + ' | id ' + de.getDmlId(i)
                    + ' | code ' + de.getDmlType(i) + ' | fields ' + de.getDmlFieldNames(i)
                    + ' | msg ' + de.getDmlMessage(i));
            }
        }
        log('Limits | SOQL ' + Limits.getQueries() + '/' + Limits.getLimitQueries()
            + ' | DML stmts ' + Limits.getDmlStatements() + '/' + Limits.getLimitDmlStatements()
            + ' | CPU ' + Limits.getCpuTime() + '/' + Limits.getLimitCpuTime());
    }
    
    // Shows whether the running user can read/update the Timesheet fields this batch uses
    private void logFieldAccess() {
        Map<String, Schema.SObjectField> f = Schema.SObjectType.Timesheet__c.fields.getMap();
        log('FLS Timesheet__c (user ' + UserInfo.getUserName() + '):'
            + ' Invoice_Number__c updateable=' + f.get('Invoice_Number__c').getDescribe().isUpdateable()
            + ' | Assignment__c updateable=' + f.get('Assignment__c').getDescribe().isUpdateable()
            + ' | Status__c accessible=' + f.get('Status__c').getDescribe().isAccessible()
            + ' | Week_Start_Date__c accessible=' + f.get('Week_Start_Date__c').getDescribe().isAccessible()
            + ' | Assignment__c accessible=' + f.get('Assignment__c').getDescribe().isAccessible()
            + ' | Weekly_Working_Hours__c accessible=' + f.get('Weekly_Working_Hours__c').getDescribe().isAccessible()
            + ' | object updateable=' + Schema.SObjectType.Timesheet__c.isUpdateable());
    }
    
    private String collectIds(List<SObject> records) {
        List<String> ids = new List<String>();
        for (SObject r : records) ids.add(String.valueOf(r.Id));
        return String.join(ids, ', ');
    }
    
    // Saves the full log as a text file: Files tab -> Owned by Me -> "InvoiceBatchLog-..."
    private void saveLogFile() {
        try {
            ContentVersion cv = new ContentVersion();
            cv.Title        = 'InvoiceBatchLog-' + System.now().format('yyyyMMdd-HHmmss');
            cv.PathOnClient = cv.Title + '.txt';
            cv.VersionData  = Blob.valueOf(String.join(logs, '\n'));
            insert cv;
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Could not save log file: ' + e.getMessage());
        }
    }
    
    // ---------------- Helpers ----------------
    
    // First Timesheet Configuration record (null if none exists)
    private static Timesheet_Configuration__mdt getConfig() {
        List<Timesheet_Configuration__mdt> all = Timesheet_Configuration__mdt.getAll().values();
        return all.isEmpty() ? null : all[0];
    }
    
    // Active tax rules keyed by country
    private static Map<String, Tax_Rule__mdt> getTaxRules() {
        Map<String, Tax_Rule__mdt> result = new Map<String, Tax_Rule__mdt>();
        for (Tax_Rule__mdt r : Tax_Rule__mdt.getAll().values()) {
            if (r.Active__c == true) {
                result.put(r.Country__c, r);
            }
        }
        return result;
    }
    
    // Payment Due Day = day of month. Next occurrence after the raised date.
    private static Date calcDueDate(Date raised, Timesheet_Configuration__mdt cfg) {
        if (cfg == null || cfg.Payment_Due_Day__c == null) {
            return raised.addDays(DEFAULT_DUE_DAYS);
        }
        Integer dueDay = cfg.Payment_Due_Day__c.intValue();
        
        Date candidate = Date.newInstance(raised.year(), raised.month(),
        Math.min(dueDay, Date.daysInMonth(raised.year(), raised.month())));
        
        if (candidate <= raised) {
            Date next = raised.toStartOfMonth().addMonths(1);
            candidate = Date.newInstance(next.year(), next.month(),
            Math.min(dueDay, Date.daysInMonth(next.year(), next.month())));
        }
        return candidate;
    }
}