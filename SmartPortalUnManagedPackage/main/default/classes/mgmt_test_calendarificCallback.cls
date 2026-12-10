/**
 * @description Test class for calendarificCallback
 * @createdDate - 11/11/2026
 * @createdBy - Abhay
 * @LastModifiedDate -
 * @LastModifiedBy -
 */

@isTest
private class mgmt_test_calendarificCallback {

    // Helper : builds a DeployResult with the given outcome
    private static Metadata.DeployResult buildResult(Boolean isSuccess, String errorMsg) {
        Metadata.DeployResult result = new Metadata.DeployResult();
        result.success = isSuccess;
        result.errorMessage = errorMsg;
        return result;
    }

    // Successful deployment
    @isTest
    static void testHandleResult_Success() {
        Metadata.DeployResult result = buildResult(true, null);
        Metadata.DeployCallbackContext context = new Metadata.DeployCallbackContext();

        Test.startTest();
        new calendarificCallback().handleResult(result, context);
        Test.stopTest();

        // The callback only logs, so we verify it completes without throwing and leaves the result untouched
        System.assertEquals(true, result.success, 'Result should not be modified by the callback');
    }

    // Failed deployment
    @isTest
    static void testHandleResult_Failure() {
        Metadata.DeployResult result = buildResult(false, 'Deployment failed for test');
        Metadata.DeployCallbackContext context = new Metadata.DeployCallbackContext();

        Test.startTest();
        new calendarificCallback().handleResult(result, context);
        Test.stopTest();

        System.assertEquals(false, result.success, 'Result should not be modified by the callback');
        System.assertEquals('Deployment failed for test', result.errorMessage, 'Error message should not be modified by the callback');
    }
}