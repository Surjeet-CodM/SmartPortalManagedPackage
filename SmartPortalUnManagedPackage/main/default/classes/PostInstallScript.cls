global class PostInstallScript implements InstallHandler {

    global void onInstall(InstallContext context) {
        // Only run on a fresh install, not on upgrades
        if (context.isUpgrade()) {
            return;
        }

        // Namespace of the managed package (null if there is none)
        String className = PostInstallScript.class.getName();
        String ns = className.contains('.') ? className.substringBefore('.') : null;

        List<PermissionSet> psList = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Asset_Tab_Access'
            AND NamespacePrefix = :ns
            LIMIT 1
        ];
        if (psList.isEmpty()) {
            return;
        }

        Id installerId = context.installerID();

        // Avoid duplicate assignment
        Integer existing = [
            SELECT COUNT()
            FROM PermissionSetAssignment
            WHERE AssigneeId = :installerId
            AND PermissionSetId = :psList[0].Id
        ];

        if (existing == 0) {
            try {
                insert new PermissionSetAssignment(
                    AssigneeId = installerId,
                    PermissionSetId = psList[0].Id
                );
            } catch (Exception e) {
                System.debug('Post install failed: ' + e.getMessage());
            }
        }
    }
}