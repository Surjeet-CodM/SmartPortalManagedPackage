public class mgmt_salarySlipPDFQueueable implements Queueable,Database.AllowsCallouts {
    
    public class SalaryProcessingException extends Exception {}
    
    List<Employee_Salary__c> insertedSalaries;
    
    @TestVisible
    static Boolean simulateRenderFailure = false;
    
    @TestVisible
    static Boolean simulateInsertFailure = false;
    
    public mgmt_salarySlipPDFQueueable(List<Employee_Salary__c> salaryRecordsList) {
        this.insertedSalaries = salaryRecordsList;
    }
    
    public void execute(QueueableContext qc){
        try {
            for (Employee_Salary__c each : insertedSalaries) {
                
                Boolean yetToRenderPdfFromVfPage = true;
                System.debug(each);
                Blob slipPdfBinary;
                PageReference salaryPDFpage = page.SalarySlipPDF;
                salaryPDFpage.getParameters().put('id',each.Id);
                try {
                    
                    if (Test.isRunningTest()) {
                        if (simulateRenderFailure) {
                            throw new SalaryProcessingException('Simulated PDF rendering failure');
                        }
                        slipPdfBinary = Blob.valueOf('Dummy PDF Content For Testing');
                    } else {
                        slipPdfBinary = salaryPDFpage.getContentAsPDF();
                    }
                    
                    if (slipPdfBinary != null) {
                        yetToRenderPdfFromVfPage = false;
                        System.debug('PDF size: ' + slipPdfBinary.size());
                    }
                    
                    // slipPdfBinary = salaryPDFpage.getContentAsPDF();
                    //yetToRenderPdfFromVfPage = false;
                    //System.debug('HTML size:::' + slipPdfBinary.size());
                } catch (Exception e) {
                    EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'generateSalaryPdf', 'Critical',null);
                }
                if (!yetToRenderPdfFromVfPage) {
                    
                    ContentVersion salaryFile = new ContentVersion();
                    salaryFile.Title = 'Salary_Slip_' + each.Salary_Month__c +'_'+each.Salary_Year__c;
                    salaryFile.PathOnClient = 'Salary_Slip_' + each.Salary_Month__c +'_'+each.Salary_Year__c +'.pdf';
                    salaryFile.FirstPublishLocationId = each.Id;
                    salaryFile.VersionData = slipPdfBinary;
                    try {
                        if (simulateInsertFailure) {
                            throw new SalaryProcessingException('Simulated ContentVersion insertion failure');
                        }
                        insert salaryFile;
                    } catch (Exception e) {
                        EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'generateSalaryPdf', 'Critical',null);
                    }
                }else {
                    System.debug('ERROR____Salaryslip pdf binary cannot be null');
                    EventLogger.errorLog(new SalaryProcessingException('ERROR____Salaryslip pdf binary cannot be null'), 'mgmt_salarySlipPDFQueueable', 'execute', 'Critical',null);
                }
            }
        } catch (Exception e) {
            EventLogger.errorLog(e, 'GenerateMonthlySalaryBatch', 'generateSalaryPdf', 'Critical',null);
        }
    }
}