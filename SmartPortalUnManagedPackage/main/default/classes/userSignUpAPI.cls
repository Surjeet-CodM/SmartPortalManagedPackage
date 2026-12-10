/**
 * @description Rest API class for user Sign Up.
 * @createdDate - 22/06/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@RestResource(urlMapping='/userSignUpAPI/*')
global class userSignUpAPI {
    
    @HttpPost
    global static void handleUserSignUp() {
        
        Map<String,Object> req = (Map<String,Object>) JSON.deserializeUntyped(RestContext.request.requestBody.toString()) ;
        Boolean emailChecked = false ;
        Boolean existingFound = false;
        
        
        if((String.isBlank((String)req.get('Personal Email')) || ((String)req.get('Personal Email')).containsWhitespace())) {
            
            if((String.isBlank((String)req.get('Work Email')) || ((String)req.get('Work Email')).containsWhitespace()) ){RestContext.response.responseBody = Blob.valueOf(JSON.serialize('Email cannot be blank or contain spaces')); return;
            }else{
                
                emailChecked = true;
                
                existingFound = checkEmailInDataBase((String)req.get('Work Email'));
                if(existingFound)return;
                
            }
            
        }
        
        
        if((String.isBlank((String)req.get('Work Email')) || ((String)req.get('Work Email')).containsWhitespace())) {
            
            if((String.isBlank((String)req.get('Personal Email')) || ((String)req.get('Personal Email')).containsWhitespace()) ){RestContext.response.responseBody = Blob.valueOf(JSON.serialize('Email cannot be blank or contain spaces')); return;
            }else{
                
                emailChecked = true;
                
                existingFound = checkEmailInDataBase((String)req.get('Personal Email'));
                if(existingFound)return;
                
            }
            
        }
        
        
        if(String.isBlank((String)req.get('Last Name')) || String.isBlank((String)req.get('First Name')) ){RestContext.response.responseBody = Blob.valueOf(JSON.serialize('First Name or Last Name cannot be blank')); return;}
        
        
        if (!emailChecked) {
            
            existingFound = checkEmailInDataBase((String)req.get('Work Email'));
            if(existingFound)return;
            
            existingFound = checkEmailInDataBase((String)req.get('Personal Email'));
            if(existingFound)return;
            
        }
        
        
        
        Contact newInactiveUser = new Contact(// Email = ((String)req.get('Work Email') == null) || String.isBlank((String)req.get('Work Email')) ? (String)req.get('Personal Email') : (String)req.get('Work Email'),
        // Personal_Email__c = ( (String)req.get('Personal Email') == null || String.isBlank((String)req.get('Personal Email')) ) ? (String)req.get('Work Email') : (String)req.get('Personal Email'),
        Email =  (String)req.get('Work Email'),
        Personal_Email__c = (String)req.get('Personal Email'),
        LastName = (String)req.get('Last Name'),
        FirstName = (String)req.get('First Name'),
        Status__c = 'Inactive',
        // Role__c = (String)req.get('Role'),
        Password__c = (String)req.get('Password')
            );
        
        try {
            insert newInactiveUser;
        } catch (Exception e) {
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize(e.getMessage() + '_____' + e.getStackTraceString()));
            RestContext.response.statusCode = 400;
            return;
        }
        
        List<Contact> newSignUp = [SELECT Id FROM Contact WHERE Id = :newInactiveUser.Id];
        if (!newSignUp.isEmpty()) {
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize('User Sign Up request has been sent for Approval you will be notified soon'));
            RestContext.response.statusCode = 200;
        }
    }
    
    public static Boolean checkEmailInDataBase(String mail){
        
        List<Contact> existingPersonalEmail = [SELECT Id,Name FROM Contact WHERE Email =: mail OR Personal_Email__c =: mail LIMIT 1];
        if(!(existingPersonalEmail == null || existingPersonalEmail.isEmpty()) ){
            RestContext.response.responseBody = Blob.valueOf(JSON.serialize('Email already Registered'));
            RestContext.response.statusCode = 400;
            return true;
        }
        return false;
        
    }
    
}