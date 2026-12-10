/**
 * @description REST API endpoint to give Leave request.
 * @createdDate - 22/05/2026
 * @createdBy - Aditya Rai
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@RestResource(urlMapping='/UserDataAPI/*')
global with sharing class UserDataAPI {
    
    public class addressDetails {
        String  city ;
        String  country;
        String  geocodeAccuracy;
        String  latitude;
        String  longitude;
        String  postalCode;
        String  state;
        String  street;
    }
    
    @HttpPost
    global static UserDataWrapper.UserDataResponse fetchUserData() {
        
        UserDataWrapper.UserDataResponse res = new UserDataWrapper.UserDataResponse();
        
        try {
            
            RestRequest req = RestContext.request;
            String body = req.requestBody.toString();
            String stringReq = req.httpMethod + req.requestURI + req.requestBody.toString();
            UserDataWrapper.UserDataRequest requestObj = (UserDataWrapper.UserDataRequest)JSON.deserialize(body,UserDataWrapper.UserDataRequest.class);
            
            // Email Validation
            if (String.isBlank(requestObj.email)) {
                res.message = System.Label.EmailidRequired;
                return res;
            }
            
            // Fetch Details
            String officeIp = UserDataService.fetchOfficeIP();
            Contact userData = UserDataService.getContactByEmail(requestObj.email);
            
            
            // User Not Found if Data is null
            if (userData == null) {
                res.message = System.Label.UserEmailidNotFound;
                return res;
            }
            Leave_Balance__c leaveBalanceObj = UserDataService.LeaveBalance(userData.Id);
            
            // User is On Leave
            if(UserDataService.isEmployeeOnLeave(userData.ID)){
                res.message = 'You cannot login today because you are on leave';
    			return res;
            }
            
            
            
            // Response Mapping
            res.message      = System.Label.UserFound;
            res.contactId    = userData.Id;
            res.name         = userData.Name;
            res.phone        = userData.Phone;
            res.email        = userData.Email;
            res.personalEmail = userData.Personal_Email__c;
            res.manager = userData.Manager__r != null ? userData.Manager__r.Name : null;
            res.status       = userData.Status__c;
            res.location     = userData.Work_Location__c;
            res.joiningDate  = userData.Join_Date__c;
            res.employeeCode = userData.Employee_Code__c;
            res.department = UserDataService.getDepartmentLabel(Contact.Work_Department__c,userData.Work_Department__c);
            res.designation = UserDataService.getDepartmentLabel(Contact.Designation__c,userData.Designation__c);
            res.workMode     = userData.Work_Mode__c;
            res.jobType = userData.Job_Type__c;
            res.remainingLeaves = leaveBalanceObj.Remaining_Leaves__c;
            res.leavesUsed = leaveBalanceObj.Leaves_used__c;
            res.totalLeaves = leaveBalanceObj.Total_Leaves__c;
            res.gender = userData.Gender__c;
            res.DOB = userData.Date_of_Birth__c;
            res.bloodGroup = userData.Blood_Group__c;
            res.maritalStatus = userData.Marital_Status__c;
            res.nationality = userData.Nationality__c;
            res.currentAddress = JSON.serializePretty(userData.OtherAddress);
            res.permanenetAddress = JSON.serializePretty(userData.MailingAddress);
            res.projectName = UserDataService.assignedProject(userData.Id);
            res.basicSalary = userData.Basic_Salary__c.toString();
            res.hRA = userData.House_Rent_Allowance__c.toString();
            res.dA = userData.Dearness_Allowance__c.toString();
            res.ctc = userData.CTC__c + '';
            res.officeIp = String.isNotBlank(officeIp) ? officeIp : System.Label.IPNotSetYet;
            res.Aadhar_Number = userData.Aadhar_Number__c;
            res.PAN = userData.PAN__c;
            res.Bank_Account_Number = userData.Bank_Account_Number__c;
            res.UAN_Universal_Account_Number = userData.UAN_Universal_Account_Number__c;
            res.Account_Holder_Name = userData.Bank_Account_Holder_Name__c;
            res.Bank_Name = userData.Bank_Name__c;
            res.ifsc_code = userData.IFSC_Code__c;
            res.Reporting_Time = userData.Work_Start_Time__c +'--'+ userData.Work_End_Time__c;
            res.role = userData.Role_Formula__c;
            
            
            //Changes made by Surjeet on 13/10/2026 for Quarterly Review
            // Quarterly review: visible only while the form window is open
            try {
                ReviewCycleResolver.ReviewCycle cycle = TeamReviewService.getOpenCycle();
                if (TeamReviewService.isReviewEligible(userData, cycle)) {
                    res.quarterlyReviewVisible  = true;
                    res.quarterlyReviewStatus   = TeamReviewService.reviewStatus(
                        TeamReviewService.getReviewRecord(userData.Id, cycle.DeveloperName));
                    res.quarterlyReviewLastDate = cycle.Form_Last_Date;
                }
            } catch (Exception reviewEx) {
                res.quarterlyReviewVisible = false;
                res.message = 'Review check failed: ' + reviewEx.getMessage() + ' Line ' + reviewEx.getLineNumber();
            }
            //Changes made by Surjeet on 13/10/2026 for Quarterly Review
            
            // Manager review: visible only while the manager's window is open
            try {
                ReviewCycleResolver.ReviewCycle mCycle = TeamReviewService.getManagerCycle();
                if (TeamReviewService.isManagerEligible(userData, mCycle)) {
                    res.managerReviewVisible  = true;
                    res.managerReviewLastDate = mCycle.Rating_Last_Date;
                }
            } catch (Exception managerEx) {
                res.managerReviewVisible = false;
            }
            // Getting annual Holidays response stored in Metadata
            addressDetails contactAddress = (addressDetails)JSON.deserialize(res.permanenetAddress, addressDetails.class);
            if (contactAddress != null) {
                String metadataDevName = contactAddress.country + '_' + Date.today().year();
                List<Country_Bank_Holiday__mdt> allHolidaysString = [ SELECT MasterLabel,DeveloperName,JSON_Response__c FROM Country_Bank_Holiday__mdt WHERE DeveloperName =: metadataDevName LIMIT 1];
                if (!allHolidaysString.isEmpty()) {
                    res.public_Holidays_String = allHolidaysString[0].JSON_Response__c;
                }
                
            }
            
            //getting uploaded documents
            
            String userDataJobType = String.valueOf(userData.Job_Type__c).replace(' ', '_');
            List<Employee_Document_Requirement__mdt> employeeTypeDocumentRequirement = [SELECT MasterLabel, DeveloperName, Required_Documents__c FROM Employee_Document_Requirement__mdt WHERE DeveloperName = :userDataJobType LIMIT 1];
            if(!employeeTypeDocumentRequirement.isEmpty()){
                List<ContentDocumentLink> docLinks = [SELECT Id,ContentDocument.Title,ContentDocumentId FROM ContentDocumentLink
                      WHERE LinkedEntityId = :userData.Id];
                Set<Id> contentDocIds = new Set<Id>();
                if(!docLinks.isEmpty()){
                    for(contentDocumentLink eachDocLink : docLinks){
                        // system.debug(eachDocLink.ContentDocument.Title);
                        contentDocIds.add(eachDocLink.ContentDocumentId);
                    }
                }
                // else if(docLinks.isEmpty()){
                    // system.debug('Empty uploaded docs');
                // }
                List<ContentDocument> allDocs = [SELECT Id,Title,LatestPublishedVersion.Document_Category__c,LatestPublishedVersion.Document_Type__c,ContentSize FROM ContentDocument WHERE Id = :contentDocIds];
                Map<String,userdataWrapper.documentDetails> docTypeToIdMap = new Map<String,userdataWrapper.documentDetails>();
                if(!allDocs.isEmpty()){
                    for(ContentDocument eachDoc : allDocs){
                        // system.debug(eachDoc.LatestPublishedVersion.Document_Type__c + '____' + eachDoc.Title);
                        userdataWrapper.documentDetails docDetail = new userdataWrapper.documentDetails();
                        docDetail.docId = eachDoc.Id;
                        docDetail.docName = eachDoc.Title;
                        docDetail.docSize = String.valueOf(eachDoc.ContentSize);
                        docTypeToIdMap.put(eachDoc.LatestPublishedVersion.Document_Type__c, docDetail);
                    }
                }
                List<String> requiredDocuments = (List<String>)JSON.deserialize(employeeTypeDocumentRequirement[0].Required_Documents__c, List<String>.class);
                for (String eachRequiredDocument : requiredDocuments) {
                    userdataWrapper.UploadedDocuments doc = new userDataWrapper.UploadedDocuments();
                    doc.docType = eachRequiredDocument;
                    if(docTypeToIdMap.containsKey(eachRequiredDocument)){
                        doc.isUploaded = true;
                        doc.docObject = docTypeToIdMap.get(eachRequiredDocument);
                        // doc.documentId = docTypeToIdMap.get(eachRequiredDocument);
                    } else {
                        doc.isUploaded = false;
                    }
                    res.uploadedDocuments.add(doc);
                }
            }
            
            
            //integration logs
            String stringRes = res.toString();
            EventLogger.integrationLog(stringReq, stringRes, 'UserDataAPI', 'HttpPost');

             //Changes made by Surjeet on 21/10/2026
            try {
                List<ContentVersion> pv = [SELECT FileExtension, VersionData FROM ContentVersion
                                        WHERE FirstPublishLocationId = :userData.Id
                                        AND Document_Type__c = 'Profile_Photo' AND IsLatest = true
                                        ORDER BY CreatedDate DESC LIMIT 1];
                if (!pv.isEmpty()) {
                    String ext = pv[0].FileExtension == null ? '' : pv[0].FileExtension.toLowerCase();
                    if (ext == 'png' || ext == 'jpg' || ext == 'jpeg') {
                        res.profilePhotoType   = 'image/' + (ext == 'jpg' ? 'jpeg' : ext);
                        res.profilePhotoBase64 = EncodingUtil.base64Encode(pv[0].VersionData);
                    }
                }
            } catch (Exception photoEx) {
                res.message = 'Photo error: ' + photoEx.getMessage(); // temporary, remove after testing
}
         //Changes made by Surjeet on 21/10/2026
            
        }
        
        catch (Exception e) {
            
            res.message = 'Exception Thrown, Error: ' + e.getMessage() + '::Line ' + e.getLineNumber() + '::' + e.getTypeName();
            
        }
        return res;
    }
}