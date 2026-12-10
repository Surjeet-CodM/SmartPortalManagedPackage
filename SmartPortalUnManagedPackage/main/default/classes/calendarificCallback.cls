/**
 * @description callback class for calendarific that implements Metadata.DeployCallback
 * @createdDate - 29/06/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
public class calendarificCallback implements Metadata.DeployCallback {
    
    public void handleResult (Metadata.DeployResult rslt, Metadata.DeployCallbackContext mdcc) {
        
        system.debug('CallbackClass_____' + rslt.success);
        system.debug('LineError_________' + rslt.errorMessage);
        system.debug('Line1_________' + Country_Bank_Holiday__mdt.getAll().values().size());
        system.debug('Line2_________' + Country_Bank_Holiday__mdt.getAll());
        
        
    }
    
}