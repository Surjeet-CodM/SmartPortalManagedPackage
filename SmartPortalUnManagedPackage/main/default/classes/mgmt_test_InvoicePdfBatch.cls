@IsTest
private class mgmt_test_InvoicePdfBatch {
    
    @TestSetup
    static void setupData() {
        // Add any required Invoice__c fields here if your org needs them
        Invoice__c inv = new Invoice__c();
        insert inv;
    }
    
    // Main test: the batch creates a PDF file and marks the invoice as done
    @IsTest
    static void testBatchGeneratesPdf() {
        Invoice__c inv = [SELECT Id, Name FROM Invoice__c LIMIT 1];
        
        Test.startTest();
        Database.executeBatch(new InvoicePdfBatch(), 1);
        Test.stopTest();
        
        Invoice__c updated = [SELECT PDF_Generated__c FROM Invoice__c WHERE Id = :inv.Id];
        Assert.isTrue(updated.PDF_Generated__c, 'Invoice should be marked as PDF generated.');
        
        List<ContentVersion> files = [
            SELECT Id, Title FROM ContentVersion
            WHERE FirstPublishLocationId = :inv.Id
        ];
        Assert.areEqual(1, files.size(), 'One PDF file should be attached to the invoice.');
        Assert.areEqual('Invoice-' + inv.Name, files[0].Title, 'File title should match the invoice name.');
    }
    
    // Invoices that already have a PDF must be skipped
    @IsTest
    static void testAlreadyGeneratedIsSkipped() {
        Invoice__c inv = [SELECT Id FROM Invoice__c LIMIT 1];
        inv.PDF_Generated__c = true;
        update inv;
        
        Test.startTest();
        Database.executeBatch(new InvoicePdfBatch(), 1);
        Test.stopTest();
        
        Integer fileCount = [SELECT COUNT() FROM ContentVersion WHERE FirstPublishLocationId = :inv.Id];
        Assert.areEqual(0, fileCount, 'No file should be created for an invoice that is already done.');
    }
}