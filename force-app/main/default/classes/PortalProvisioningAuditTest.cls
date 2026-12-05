@IsTest
private class PortalProvisioningAuditTest {
    @IsTest
    static void testRunScanAndRepairAsAdmin() {
        Test.startTest();
        PortalProvisioningAudit.AuditSummary scanSummary =
            PortalProvisioningAudit.runScanAndRepair(false);
        PortalProvisioningAudit.AuditSummary repairSummary =
            PortalProvisioningAudit.runScanAndRepair(true);
        Test.stopTest();

        System.assertNotEquals(null, scanSummary);
        System.assert(scanSummary.totalScanned >= 1, 'Should scan at least the running admin user');
        System.assertNotEquals(null, repairSummary);
    }

    @IsTest
    static void testNonAdminRejected() {
        List<Profile> stdProfiles = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Standard User'
            LIMIT 1
        ];
        if (stdProfiles.isEmpty()) {
            return;
        }
        String token = String.valueOf(DateTime.now().getTime());
        User stdUser = new User(
            FirstName = 'Std',
            LastName = 'Audit',
            Email = 'std.audit.' + token + '@university.edu',
            Username = 'std.audit.' + token + '@university.edu.test',
            Alias = 'stdaud',
            TimeZoneSidKey = 'Europe/Paris',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = stdProfiles[0].Id
        );
        insert stdUser;

        Boolean denied = false;
        Test.startTest();
        System.runAs(stdUser) {
            try {
                PortalProvisioningAudit.runScanAndRepair(false);
            } catch (AuraHandledException e) {
                denied = true;
            }
        }
        Test.stopTest();
        System.assert(denied, 'Non-admin users must be denied access to PortalProvisioningAudit');
    }
}
