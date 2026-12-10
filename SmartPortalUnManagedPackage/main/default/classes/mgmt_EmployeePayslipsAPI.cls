/**
 * @description REST API ENDPOINT FOR APPROVAL OF LEAVE REQUESTS AND TIMESHEETS
 * @createdDate - 27/10/2026
 * @createdBy - abhay
 *
 */
@RestResource(urlMapping='/mgmt_EmployeePayslipsAPI/*')
global with sharing class mgmt_EmployeePayslipsAPI {
    
    class reqBody{
        String employeeId;
        Integer year;
    }
    
    class resBody{
        String message;
        Integer latestNet;
        Integer annualGross;
        Integer annualNet;
        Integer annualDeductions;
        List<slip> slips= new List<slip>();
    }
    
    class slip{
        String Id;
        String month;
        String year;
        String slipNumber;
        String paidOnDate;
        String salaryGross;
        String salaryNet;
        String salaryDeductions;
        String pdfId;
    }
    
    @HttpPost
    global static void getPayslips() {
        
        try {
            reqBody req = (reqBody)JSON.deserialize(RestContext.request.requestBody.toString(), reqBody.class);
            resBody res = new resBody();
            if (req.employeeId != null || req.year != null) {
                List<Contact> emp = [SELECT Id FROM Contact WHERE Id = :req.employeeId LIMIT 1];
                if (!emp.isEmpty()) {
                    Integer yearLength = String.valueOf(req.year).length();
                    if (yearLength < 4) {
                        generateResponse('Invalid Year Value', 200);
                        return;
                    }else {
                        
                        
                        List<Employee_Salary__c>  salarySlips = [SELECT Id, Name, Salary_Month__c, Salary_Year__c, Gross_Salary__c, Net_Salary__c, Total_Deduction__c, Salary_Credit_Date__c FROM Employee_Salary__c WHERE Employee__c = : req.employeeId
                        AND ((Salary_Year__c =: req.year.toString() AND Salary_Month__c IN ('April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December')) 
                        OR (Salary_Year__c =: (req.year + 1).toString() AND Salary_Month__c IN ('January', 'February', 'March'))) ORDER BY CreatedDate ASC];
                        
                        
                        if (!salarySlips.isEmpty()) {
                            Integer latestNet = 0;
                            Integer totalNet = 0;
                            Integer totalGross = 0;
                            Integer totalDeduction = 0;
                            Set<Id> slipIds = new Set<Id>();
                            for (Employee_Salary__c each : salarySlips) {
                                
                                latestNet = each.Net_Salary__c != null ? Integer.valueOf(each.Net_Salary__c) : 0;
                                totalNet += each.Net_Salary__c != null ? Integer.valueOf(each.Net_Salary__c) : 0;
                                totalGross += each.Gross_Salary__c != null ? Integer.valueOf(each.Gross_Salary__c) : 0;
                                totalDeduction += each.Total_Deduction__c == null ? 0 : Integer.valueOf(each.Total_Deduction__c);
                                slip newSlip = new slip();
                                slipIds.add(each.Id);
                                newSlip.Id = String.valueOf(each.Id);
                                newSlip.month = String.valueOf(each.Salary_Month__c);
                                newSlip.year = String.valueOf(each.Salary_Year__c);
                                newSlip.slipNumber = String.valueOf(each.Name);
                                newSlip.paidOnDate = String.valueOf(each.Salary_Credit_Date__c);
                                newSlip.salaryGross = String.valueOf(each.Gross_Salary__c);
                                newSlip.salaryNet = String.valueOf(each.Net_Salary__c);
                                newSlip.salaryDeductions = String.valueOf(each.Total_Deduction__c);
                                
                                res.slips.add(newSlip);
                            }
                            
                            List<ContentDocumentLink> slipPdfLinks = [SELECT Id, LinkedEntityId, ContentDocumentId, ContentDocument.Title FROM ContentDocumentLink WHERE LinkedEntityId IN :slipIds];
                            if (!slipPdfLinks.isEmpty()) {
                                Map<String,String> slipToPdfMap = new Map<String,String>();
                                for (ContentDocumentLink each : slipPdfLinks) {
                                    slipToPdfMap.put(String.valueOf(each.LinkedEntityId),String.valueOf(each.ContentDocumentId));
                                }
                                for (slip each : res.slips) {
                                    each.pdfId = slipToPdfMap.get(each.Id);
                                }
                            }else {
                                for (slip each : res.slips) {
                                    each.pdfId = '';
                                }
                            }
                            
                            res.annualDeductions = totalDeduction;
                            res.annualGross = totalGross;
                            res.annualNet = totalNet;
                            res.latestNet = latestNet;
                            
                            res.message = 'Fetch successfull';
                            generateResponse(res, 200);
                            return;
                        }else {
                            res.message = 'No slips for this financial year';
                            generateResponse(res, 200);
                            return;
                        }
                    }
                }else {
                    generateResponse('Employee Not Found', 404);
                    return;
                }
            }else {
                generateResponse('Please provide an employee Id', 400);
                return;
            }
        } catch (Exception e) {
            generateResponse(e.getMessage() + '___' + e.getStackTraceString(), 400);
            return;
        }
        
    }
    
    public static void generateResponse(Object messageObj, Integer statusCode) {
        RestContext.response.statusCode = statusCode;
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize(messageObj));
    }
}