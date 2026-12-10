/**
 * @description REST API endpoint for Organization Directory
 * @createdDate - 14/09/2026
 * @createdBy - Abhay
 * @LastModifiedDate - 07/10/2026
 * @LastModifiedBy - Surjeet
 * @Modification - Added pdfDocumentId (invoice PDF) and Contact__c to the response, added not-found and blank timesheetId responses
 */


@RestResource( urlMapping = '/TimesheetsInvoiceAPI/*' )
global with sharing class TimesheetsInvoiceAPI {
    
    class APIrequest{
        String timesheetId;
    }
    
    class APIresponse{
        String msg;
        Integer noOfEntries;
        String pdfDocumentId;               // NEW: ContentDocumentId of the invoice PDF (null if not generated yet)
        List<Timesheet_entry__c> allEntries;
        List<Invoice__c> invoice;
    }
    
    @HttpPost
    global static void fetchEntryAndInvoice() {
        try {
            APIrequest req = (APIrequest)JSON.deserialize(RestContext.request.requestBody.tostring(),APIrequest.class);
            APIresponse res = new APIresponse();
            if (!String.isBlank(req.timesheetId)) {
                List<Timesheet__c> sheet = [SELECT Id,Invoice_Number__c,Invoice_Number__r.Name FROM Timesheet__c WHERE Id= :req.timesheetId LIMIT 1];
                if (!sheet.isEmpty()) {
                    List<Timesheet_entry__c> entries = [SELECT Id,Entry_Date__c,Start_Time__c,Finish_Time__c,Daily_Working_Hours__c,Break_Minutes__c FROM Timesheet_entry__c WHERE Timesheet__c = :req.timesheetId ];
                    if (!entries.isEmpty()) {
                        res.allEntries = entries;
                        res.noOfEntries = entries.size();
                        res.msg = 'Timesheet entries fetched successfully___';
                    }else {
                        res.noOfEntries = 0;
                        res.msg = 'No Entries Found for this Timesheet___';
                    }
                    if (sheet[0].Invoice_Number__c != null) {
                        List<Invoice__c> invoice = [SELECT Id,Name,Contact__c,Status__c,Invoice_Month__c,Contact__R.Name,
                        Project_Assignment__r.Project__r.Name,Project_Assignment__r.Name,Approved_hours__c,Total_Days_Billed__c,
                        Total_Hours_Billed__c,Rate__c,Amount__c,CurrencyIsoCode,Tax_Label__c,Tax_Rate_Percent__c,
                        Tax_Amount__c,Total_Amount__c,Raised_Date__c,Payment_Due_Date__c ,Paid_Date__c,
                        Clear_Date__c,Approved_First_Try__c FROM Invoice__c WHERE Id = : sheet[0].Invoice_Number__c];
                        if (!invoice.isEmpty()) {
                            res.invoice = invoice;
                            res.msg += 'Invoice fetched successfully';
                            
                            // NEW: find the invoice PDF so the frontend can open it
                            List<ContentDocumentLink> pdf = [
                                SELECT ContentDocumentId
                                FROM ContentDocumentLink
                                WHERE LinkedEntityId = :invoice[0].Id
                                  AND ContentDocument.FileExtension = 'pdf'
                                LIMIT 1
                            ];
                            if (!pdf.isEmpty()) {
                                res.pdfDocumentId = pdf[0].ContentDocumentId;
                            } else {
                                res.msg += ' PDF is not generated yet.';
                            }
                        }else {
                            res.msg += 'Unable to fetch the Invoice linked to this Timesheet.';
                        }
                    }else {
                        res.msg += 'No Invoice is linked to this Timesheet.';
                    }
                    generateResponse(res, 200);
                } else {
                    generateResponse('Timesheet not found.', 404);   // NEW: no more empty response
                }
            } else {
                generateResponse('timesheetId is required.', 400);   // NEW: no more empty response
            }
        } catch (Exception e) {
            generateResponse(e.getMessage() +'___'+ e.getStackTraceString(), 404);
        }
    }
    
    public static void generateResponse(Object messageObj, Integer statusCode) {
        RestContext.response.statusCode = statusCode;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(messageObj));
    }
}