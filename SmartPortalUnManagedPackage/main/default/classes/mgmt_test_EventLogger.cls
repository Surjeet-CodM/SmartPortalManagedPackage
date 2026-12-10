/**
 * @description Provides methods for Error Logging.
 * @createdDate : 16/11/2026
 * @createdBy : Abhay
 * @LastModifiedDate
 * @LastModifiedBy
 */
@IsTest
private class mgmt_test_EventLogger {
    
    // Test error logging
    @IsTest
    static void testErrorLog() {
        
        Exception testException;
        
        try {
            Integer num = 1;
            Integer result = num / 0;
        } catch (Exception e) {
            testException = e;
        }
        
        Test.startTest();
        
        EventLogger.errorLog(
            testException,
            'TestClass',
            'testErrorLog',
            'High',
            null
        );
        
        Test.stopTest();
        
        Logger__c loggedError = [
            SELECT Id, Error_Message__c, Stack_Trace__c,
            Class_Name__c, Method_Name__c, Severity__c,
            Record_Id__c, RecordType.Name
            FROM Logger__c
            WHERE Class_Name__c = 'TestClass'
            AND Method_Name__c = 'testErrorLog'
            LIMIT 1
        ];
        
        System.assertEquals(testException.getMessage(), loggedError.Error_Message__c);
        System.assertNotEquals(null, loggedError.Stack_Trace__c);
        System.assertEquals('TestClass', loggedError.Class_Name__c);
        System.assertEquals('testErrorLog', loggedError.Method_Name__c);
        System.assertEquals('Critical', loggedError.Severity__c);
        System.assertEquals('Error', loggedError.RecordType.Name);
    }
    
    // Test integration logging
    @IsTest
    static void testIntegrationLog() {
        
        String request = '{"employeeId":"123"}';
        String response = '{"status":"Success"}';
        
        Test.startTest();
        
        EventLogger.integrationLog(
            request,
            response,
            'TestIntegrationClass',
            'testIntegrationLog'
        );
        
        Test.stopTest();
        
        Logger__c loggedIntegration = [
            SELECT Id, Request_Payload__c, Response_Payload__c,
            Class_Name__c, Method_Name__c, RecordType.Name
            FROM Logger__c
            WHERE Class_Name__c = 'TestIntegrationClass'
            AND Method_Name__c = 'testIntegrationLog'
            LIMIT 1
        ];
        
        System.assertEquals(request, loggedIntegration.Request_Payload__c);
        System.assertEquals(response, loggedIntegration.Response_Payload__c);
        System.assertEquals('TestIntegrationClass', loggedIntegration.Class_Name__c);
        System.assertEquals('testIntegrationLog', loggedIntegration.Method_Name__c);
        System.assertEquals('Integration', loggedIntegration.RecordType.Name);
    }
    
    // Test login event logging
    @IsTest
    static void testLoginEventLog() {
        
        String request = '{"username":"test@example.com"}';
        String response = '{"status":"Success"}';
        String responseBody = 'Login successful';
        
        Test.startTest();
        
        EventLogger.loginEventLog(
            request,
            response,
            responseBody,
            'TestLoginClass',
            'testLoginEventLog'
        );
        
        Test.stopTest();
        
        Logger__c loggedLogin = [
            SELECT Id, Request_Payload__c, Response_Payload__c,
            Response_Message__c, Class_Name__c,
            Method_Name__c, RecordType.Name
            FROM Logger__c
            WHERE Class_Name__c = 'TestLoginClass'
            AND Method_Name__c = 'testLoginEventLog'
            LIMIT 1
        ];
        
        System.assertEquals(request, loggedLogin.Request_Payload__c);
        System.assertEquals(response, loggedLogin.Response_Payload__c);
        System.assertEquals(responseBody, loggedLogin.Response_Message__c);
        System.assertEquals('TestLoginClass', loggedLogin.Class_Name__c);
        System.assertEquals('testLoginEventLog', loggedLogin.Method_Name__c);
        System.assertEquals('Integration', loggedLogin.RecordType.Name);
    }
}