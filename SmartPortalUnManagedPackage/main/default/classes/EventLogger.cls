/**
 * @description Provides methods for Error Logging.
 * Primarily used by AccountTrigger and AccountController.
 * @group Service Layer
 * @createdDate
 * @createdBy
 * @LastModifiedDate
 * @LastModifiedBy
 */
public class EventLogger {
    /**
     * @description logs the error that may occur while API request and response.
     * @param errLog The instance of logger object.
     */  //public static void errorLog(Exception e, String className, String methodName, String Severity, Id recordId)
    public static void errorLog(Exception e, String className, String methodName, String Severity, Id recordId){
        Logger__c errLog = new Logger__c();
        errLog.Error_Message__c = e.getMessage();
        errLog.Stack_Trace__c = e.getStackTraceString();
        errLog.Class_Name__c = className;
        errLog.Method_Name__c = methodName;
        errLog.Severity__c = 'Critical';
        errLog.Record_Id__c = recordId;
        
        //fetching recordTypeId
        Schema.DescribeSObjectResult obj = Logger__c.SObjectType.getDescribe();
        Map<String, Schema.RecordTypeInfo> rtMapByName = obj.getRecordTypeInfosByName();
        Schema.RecordTypeInfo rtByNameErr = rtMapByName.get('Error');
        Id recordTypeIdErr = rtByNameErr.getRecordTypeId();
        System.debug('recordtypeId Error \n' + recordTypeIdErr );
        
        errLog.RecordTypeId = recordTypeIdErr;
        
        insert errLog;
    }
    /*
     * @description creating the inetgeration log of API callout.
     * @param response The argument used.
     * @example
     */
    public static void integrationLog(String request, String response, String className, String methodName)
    {
        
        Logger__c integrationlog = new Logger__c();
        integrationlog.Request_Payload__c = request;
        integrationlog.Response_Payload__c = response;
        integrationlog.Class_Name__c = className;
        integrationlog.Method_Name__c = methodName;
        //integrationlog.Record_Id__c = recordId;
        
        //fetching recordTypeId
        Schema.DescribeSObjectResult obj = Logger__c.SObjectType.getDescribe();
        Map<String, Schema.RecordTypeInfo> rtMapByName = obj.getRecordTypeInfosByName();
        Schema.RecordTypeInfo rtByNameInt = rtMapByName.get('Integration');
        Id recordTypeIdInt = rtByNameInt.getRecordTypeId();
        System.debug('recordtypeId Integration ' + recordTypeIdInt );
        
        integrationlog.RecordTypeId = recordTypeIdInt;
        
        insert integrationlog;
        
    }
    
    public static void loginEventLog(String request, String response, String responseBody, String className, String methodName)
    {
        Schema.DescribeSObjectResult obj = Logger__c.SObjectType.getDescribe();
        Map<String, Schema.RecordTypeInfo> rtMapByName = obj.getRecordTypeInfosByName();
        Schema.RecordTypeInfo rtByNameInt = rtMapByName.get('Integration');
        Id recordTypeIdInt = rtByNameInt.getRecordTypeId();
        System.debug('recordtypeId Integration ' + recordTypeIdInt );
        
        Logger__c integrationlog = new Logger__c();
        integrationlog.RecordTypeId = recordTypeIdInt;
        integrationlog.Class_Name__c = className;
        integrationlog.Method_Name__c = methodName;
        integrationlog.Request_Payload__c = request;
        integrationlog.Response_Payload__c = response;
        integrationlog.Response_Message__c = responseBody;
        
        insert integrationlog;
        
    }
}