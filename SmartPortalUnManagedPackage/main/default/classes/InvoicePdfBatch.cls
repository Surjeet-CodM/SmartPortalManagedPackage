public class InvoicePdfBatch implements Database.Batchable<SObject> {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Name
            FROM Invoice__c
            WHERE PDF_Generated__c = false
        ]);
    }

    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        for (Invoice__c inv : (List<Invoice__c>) scope) {   // run with batch size 1

            // 1) Render the PDF FIRST (must happen before any DML in this transaction)
            PageReference page = Page.InvoicePDF;
            page.getParameters().put('id', inv.Id);

            Blob pdfBody;
            if (Test.isRunningTest()) {
                pdfBody = Blob.valueOf('test pdf');
            } else {
                pdfBody = page.getContentAsPDF();
            }

            // 2) Save it as a File attached to the Invoice
            ContentVersion cv = new ContentVersion();
            cv.Title                  = 'Invoice-' + inv.Name;
            cv.PathOnClient           = 'Invoice-' + inv.Name + '.pdf';
            cv.VersionData            = pdfBody;
            cv.FirstPublishLocationId = inv.Id;   // attaches the file to the Invoice
            insert cv;

            // 3) Mark the invoice as done
            inv.PDF_Generated__c = true;
            update inv;
        }
    }

    public void finish(Database.BatchableContext bc) {}
}