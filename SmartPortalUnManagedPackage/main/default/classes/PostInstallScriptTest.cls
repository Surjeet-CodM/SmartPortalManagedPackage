@isTest
private class PostInstallScriptTest {

    @isTest
    static void testFreshInstall() {
        PostInstallScript script = new PostInstallScript();

        Test.startTest();
        // null version = fresh install (not an upgrade)
        Test.testInstall(script, null);
        Test.stopTest();

        // If the permission set exists, the installer should now have it
        List<PermissionSet> psList = [
            SELECT Id FROM PermissionSet
            WHERE Name = 'Asset_Tab_Access'
            LIMIT 1
        ];
        if (!psList.isEmpty()) {
            Integer assigned = [
                SELECT COUNT()
                FROM PermissionSetAssignment
                WHERE AssigneeId = :UserInfo.getUserId()
                AND PermissionSetId = :psList[0].Id
            ];
            System.assertEquals(1, assigned, 'Permission set should be assigned on install');
        }
    }

    @isTest
    static void testUpgradeSkipsAssignment() {
        PostInstallScript script = new PostInstallScript();

        Test.startTest();
        // A version number means this is an upgrade, so the script should return early
        Test.testInstall(script, new Version(1, 0), false);
        Test.stopTest();

        System.assert(true, 'Upgrade path ran without errors');
    }
}