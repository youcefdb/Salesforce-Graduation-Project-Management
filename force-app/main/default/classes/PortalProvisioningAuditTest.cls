@IsTest
private class PortalProvisioningAuditTest {
  @IsTest
  static void testRunScanAndRepairAsAdmin() {
    Test.startTest();
    PortalProvisioningAudit.AuditSummary scanSummary = PortalProvisioningAudit.runScanAndRepair(
      false
    );
    PortalProvisioningAudit.AuditSummary repairSummary = PortalProvisioningAudit.runScanAndRepair(
      true
    );
    Test.stopTest();

    System.assertNotEquals(null, scanSummary);
    System.assert(
      scanSummary.totalScanned >= 1,
      'Should scan at least the running admin user'
    );
    PortalProvisioningAudit.UserAuditRow currentUserRow;
    for (PortalProvisioningAudit.UserAuditRow row : scanSummary.rows) {
      if (row.userId == UserInfo.getUserId()) {
        currentUserRow = row;
        break;
      }
    }
    System.assertNotEquals(
      null,
      currentUserRow,
      'The authorized administrator should be included in the audit result.'
    );
    System.assertEquals(
      'internal, no portal record required',
      currentUserRow.expectedRole
    );
    System.assertEquals(true, currentUserRow.ownerOk);
    System.assertNotEquals(null, repairSummary);
  }

  @IsTest
  static void testNonAdminRejected() {
    List<Profile> stdProfiles = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard' AND PermissionsModifyAllData = FALSE
      ORDER BY Name
      LIMIT 1
    ];
    System.assert(
      !stdProfiles.isEmpty(),
      'A non-admin standard profile is required for the denial test.'
    );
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
    System.assert(
      denied,
      'Non-admin users must be denied access to PortalProvisioningAudit'
    );
  }
}
