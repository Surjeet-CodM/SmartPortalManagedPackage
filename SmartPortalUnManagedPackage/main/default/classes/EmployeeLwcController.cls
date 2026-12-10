public with sharing class EmployeeLwcController {
    
    @AuraEnabled(cacheable=true)
    public static List<Contact> getEmployees(Id accountId) {
        
        List<Contact> activeEmployees = [SELECT Id,Name,Email,Work_Location__c,Salary__c FROM Contact WHERE Status__c = 'Active' AND AccountId =: accountId];
        
        return activeEmployees;
        
    }
    
    
    @AuraEnabled
    public static Id runBatch( List<Id> employeeIds, Date salaryCreditDate, Date salarySlipGenerateDate ,Id accountId) {
        
        System.debug('Line____' + accountId);
        
        if (employeeIds == null || employeeIds.isEmpty()) {
            throw new AuraHandledException('No employees were selected.');
        }
        
        if (salaryCreditDate == null || salarySlipGenerateDate == null) {
            throw new AuraHandledException('Please select both dates.');
        }
        
        Integer month = salarySlipGenerateDate.month() - 1;
        Integer year = salarySlipGenerateDate.year();
        
        if (month == 0) {
            month = 12;
            year--;
        }
        try{
            
            Id jobId =  Database.executeBatch(new GenerateMonthlySalaryBatch(employeeIds, salaryCreditDate, month, year, accountId),10);
            return jobId;
            
        }catch (Exception e) {
            throw new AuraHandledException('Failed to start the salary generation batch: ' + e.getMessage());
        }
        
        
    }
    
    @AuraEnabled(cacheable=false)
    public static Logger__c getBatchSummary(Id jobId) {
        
        
        Id infoRecordTypeId =
            Schema.SObjectType.Logger__c
            .getRecordTypeInfosByDeveloperName()
            .get('Info')
            .getRecordTypeId();
        
        List<Logger__c> logs = [SELECT Batch_Status__c,
                                Total_Employees_Fetched__c,
                                Total_Employees_Processed__c,
                                Salaries_Created__c,
                                Salaries_Failed__c,
                                Duplicate_Salaries_Skipped__c,
                                Total_Batch_Errors__c,
                                Batch_Chunks_Processed__c,
                                Total_Batch_Chunks__c
                                FROM Logger__c
                                WHERE Batch_Job_Id__c = :jobId AND RecordTypeId = :infoRecordTypeId LIMIT 1];
        
        return logs.isEmpty() ? null : logs[0];
        
    }
    
    @AuraEnabled(cacheable=false)
    public static AsyncApexJob getJobStatus(Id jobId) {
        List<AsyncApexJob> batchJob = [ SELECT Id,Status,JobItemsProcessed,TotalJobItems,NumberOfErrors 
                                        FROM AsyncApexJob
                                        WHERE Id = :jobId LIMIT 1];
        
        if (!batchJob.isEmpty()) {
            return batchJob[0];
        }else {
            return null;
        }
    }
}