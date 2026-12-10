/**
 * @description Rest API class for user Sign Up.
 * @createdDate - 22/06/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
@RestResource( urlMapping = '/userLoginAPI/*')
global with sharing class userLoginAPI {
    
    @HttpPost
    global static void userLogin() {
        Map<String,Object> reqMap = (Map<String,Object>) JSON.deserializeUntyped(RestContext.request.requestBody.toString());
        
        String Email = (String)reqMap.get('Email');
        
        List<Contact> userExists = [SELECT Id,Name,Email,Personal_Email__c,Role_Formula__c,Status__c,Password__c FROM Contact 
                                WHERE (Email =: Email OR Personal_Email__c =: Email)
                                AND Status__c = 'Active' 
                                // AND Role__c IN ('INTERN', 'Contractor', 'External User') 
                                LIMIT 1] ;
        
        if( userExists.isEmpty() || userExists == null ){
            // RestContext.response.responseBody = Blob.valueOf(JSON.serialize('No Intern, Contractor or External User Exists with this Username'));
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize('No User Exists with this Username/Email'));
            RestContext.response.statusCode = 404;
            return;
        }else if(userExists[0].Password__c == (String)reqMap.get('Password')){
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize('User authenticated'));
            RestContext.response.statusCode = 200;
            EventLogger.loginEventLog(Email + ' attempted to Login', RestContext.response.toString(), RestContext.response.responseBody.toString(), 'userLoginAPI', 'userLogin');
            return;
        }else if(userExists[0].Password__c != (String)reqMap.get('Password')){
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize('Incorrect Password Entered'));
            Restcontext.response.statusCode = 404;
            return;
        }
        RestContext.response.responseBody = Blob.valueOf(JSON.serialize('Invalid Action'));
        RestContext.response.statusCode = 400;    
    }
}