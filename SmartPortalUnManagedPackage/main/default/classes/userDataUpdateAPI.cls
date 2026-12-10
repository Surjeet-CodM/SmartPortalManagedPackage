/**
 * @description Rest API class for user Sign Up.
 * @createdDate - 08/07/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */


@RestResource(urlMapping = '/userDataUpdateAPI/*')
global with sharing class userDataUpdateAPI{
    
    public class userDataUpdateWrapper{
        
        public String Id;
        // public String personalEmail;
        public String gender;
        public String DOB;
        public String bloodGroup;
        public String maritalStatus;
        public String bankAccountNo;
        public String aadhaarNumber;
        public String PANnumber;
        public String UANnumber;
        public String nationality;
        
        //permanenet address => Mailing address
        public String permanentPostalCode;
        public String permanentCountry;
        public String permanentState;
        public String permanentCity;
        public String permanentStreet;
        
        //current address => Other address
        public String currentPostalCode;
        public String currentCountry;
        public String currentState;
        public String currentCity;
        public String currentStreet;
        
    }
    
    @HttpPost
    global static void userDataUpdate() {
        
        try{
            
            
            
            userDataUpdateWrapper reqDataObj = (userDataUpdateWrapper) JSON.deserialize(RestContext.request.requestBody.toString(),userDataUpdateWrapper.class);
            
            if(noSuchContact(reqDataObj.Id)){
                
                RestContext.response.responseBody = Blob.valueOf(JSON.serialize('Wrong Contact ID sent,No such user exists'));
                return;
                
            }
            
            Boolean isContactUpdated =false;
            
            List<contact> emp = [SELECT Id, Name, Email, Personal_Email__c, Gender__c, Date_of_Birth__c, Blood_Group__c, Marital_Status__c, Aadhar_Number__c,
                             PAN__c, UAN_Universal_Account_Number__c, Bank_Account_Number__c, Nationality__c,
                             MailingPostalCode, MailingCountry, MailingState, MailingCity, MailingStreet, 
                             OtherPostalCode, OtherCountry,    OtherState, OtherCity, OtherStreet
                             FROM Contact WHERE Id =: reqDataObj.Id LIMIT 1];
            if(!emp.isEmpty()){
                
                // if (!String.isBlank(reqDataObj.personalEmail) && emp[0].Email != reqDataObj.personalEmail) {
                    
                    //     if (String.isBlank(emp[0].Personal_Email__c)) {
                        
                        //         RestContext.response.statusCode = 401;
                        //         RestContext.response.responseBody = Blob.valueOf(JSON.serialize('You can only update Personal Email, if you have a registered Work Email address'));
                        //         return;
                    //     }
                    
                    //     emp[0].Email = reqDataObj.personalEmail;
                    //     isContactUpdated = true;
                // }
                
                if (!String.isBlank(reqDataObj.gender) && emp[0].Gender__c != reqDataObj.gender) {
                    emp[0].Gender__c = reqDataObj.gender;
                    isContactUpdated = true;
                }
                
                
                if (!String.isBlank(reqDataObj.DOB) &&
                emp[0].Date_of_Birth__c != Date.valueOf(reqDataObj.DOB)) {
                    
                    emp[0].Date_of_Birth__c = Date.valueOf(reqDataObj.DOB);
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.bloodGroup) && emp[0].Blood_Group__c != reqDataObj.bloodGroup) {
                    emp[0].Blood_Group__c = reqDataObj.bloodGroup;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.maritalStatus) && emp[0].Marital_Status__c != reqDataObj.maritalStatus) {
                    emp[0].Marital_Status__c = reqDataObj.maritalStatus;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.aadhaarNumber) && emp[0].Aadhar_Number__c != reqDataObj.aadhaarNumber) {
                    emp[0].Aadhar_Number__c = reqDataObj.aadhaarNumber;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.PANnumber) && emp[0].PAN__c != reqDataObj.PANnumber) {
                    emp[0].PAN__c = reqDataObj.PANnumber;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.UANnumber) && emp[0].UAN_Universal_Account_Number__c != reqDataObj.UANnumber) {
                    emp[0].UAN_Universal_Account_Number__c = reqDataObj.UANnumber;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.bankAccountNo) && emp[0].Bank_Account_Number__c != reqDataObj.bankAccountNo) {
                    emp[0].Bank_Account_Number__c = reqDataObj.bankAccountNo;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.nationality) && emp[0].nationality__c != reqDataObj.nationality) {
                    emp[0].nationality__c = reqDataObj.nationality;
                    isContactUpdated = true;
                }
                
                // -----------------------------
                // current Address -> Other Address
                // -----------------------------
                
                if (!String.isBlank(reqDataObj.currentStreet) && emp[0].OtherStreet != reqDataObj.currentStreet) {
                    emp[0].OtherStreet = reqDataObj.currentStreet;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.currentCity) && emp[0].OtherCity != reqDataObj.currentCity) {
                    emp[0].OtherCity = reqDataObj.currentCity;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.currentState) && emp[0].OtherState != reqDataObj.currentState) {
                    emp[0].OtherState = reqDataObj.currentState;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.currentCountry) && emp[0].OtherCountry != reqDataObj.currentCountry) {
                    emp[0].OtherCountry = reqDataObj.currentCountry;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.currentPostalCode) && emp[0].OtherPostalCode != reqDataObj.currentPostalCode) {
                    emp[0].OtherPostalCode = reqDataObj.currentPostalCode;
                    isContactUpdated = true;
                }
                
                // -----------------------------
                // Permanent Address -> Mailing Address
                // -----------------------------
                
                if (!String.isBlank(reqDataObj.permanentStreet) && emp[0].MailingStreet != reqDataObj.permanentStreet) {
                    emp[0].MailingStreet = reqDataObj.permanentStreet;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.permanentCity) && emp[0].MailingCity != reqDataObj.permanentCity) {
                    emp[0].MailingCity = reqDataObj.permanentCity;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.permanentState) && emp[0].MailingState != reqDataObj.permanentState) {
                    emp[0].MailingState = reqDataObj.permanentState;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.permanentCountry) && emp[0].MailingCountry != reqDataObj.permanentCountry) {
                    emp[0].MailingCountry = reqDataObj.permanentCountry;
                    isContactUpdated = true;
                }
                
                if (!String.isBlank(reqDataObj.permanentPostalCode) && emp[0].MailingPostalCode != reqDataObj.permanentPostalCode) {
                    emp[0].MailingPostalCode = reqDataObj.permanentPostalCode;
                    isContactUpdated = true;
                }
                
                try{
                    if (isContactUpdated) {
                        update emp;
                        RestContext.response.responseBody = Blob.valueOf(JSON.serialize('Profile Details Updated Successfully'));
                        return;
                    }else if (!isContactUpdated) {
                        
                        RestContext.response.statusCode = 304;
                        RestContext.response.responseBody = Blob.valueOf(JSON.serialize('No changes were made to Profile Details'));
                        return;
                    }
                }catch(Exception e){
                    
                    RestContext.response.statusCode = 400;
                    RestContext.response.responseBody = Blob.valueOf(JSON.serialize(e.getMessage()+ '::' + e.getLineNumber()));
                    return;
                    
                }
            }
            
            
        }catch(Exception e){
            
            RestContext.response.statusCode = 400;
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize(e.getMessage()+ '::' + e.getLineNumber()));
            return;
            
        }
    }
    
    
    public static Boolean noSuchContact(String id){
        if (String.isBlank(id)) {
            return true;
            
        }else{
            List<Contact> employee = [SELECT Id, Name FROM contact WHERE Id =: id LIMIT 1];
            if (employee == null || employee.isEmpty()) {
                
                return true;
                
            }else {
                
                return false;
                
            }
        }
    }
    
}