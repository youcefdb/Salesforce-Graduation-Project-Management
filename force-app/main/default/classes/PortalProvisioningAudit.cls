/**
 * Admin-only self-healing & visibility utility that scans all external portal users,
 * reports missing linked records, owner mismatches, missing/wrong Permission Set Groups,
 * and Experience Cloud site membership, and optionally repairs them.
 */
public with sharing class PortalProvisioningAudit {
  public class UserAuditRow {
    public Id userId;
    public String name;
    public String profileName;
    public String licenseName;
    public Boolean isActive;
    public String expectedRole;
    public Id linkedRecordId;
    public Boolean ownerOk;
    public String assignedPsg;
    public Boolean psgOk;
    public Boolean siteMemberOk;
    public List<String> issues = new List<String>();
    public List<String> repaired = new List<String>();
  }

  public class AuditSummary {
    public Integer totalScanned = 0;
    public Integer healthyCount = 0;
    public Integer issueUserCount = 0;
    public Integer repairedCount = 0;
    public List<UserAuditRow> rows = new List<UserAuditRow>();
  }

  private static void requireAdmin() {
    Id currentUserId = UserInfo.getUserId();
    User current = [
      SELECT Profile.Name, Profile.PermissionsModifyAllData
      FROM User
      WHERE Id = :currentUserId
      LIMIT 1
    ];
    if (current.Profile.PermissionsModifyAllData != true) {
      throw new AuraHandledException(
        'Admin privileges required to run PortalProvisioningAudit.'
      );
    }
  }

  public static AuditSummary runScanAndRepair(Boolean repair) {
    requireAdmin();
    AuditSummary summary = new AuditSummary();

    List<User> extUsers = [
      SELECT
        Id,
        Name,
        Email,
        IsActive,
        UserType,
        Profile.Name,
        Profile.UserLicense.Name,
        Profile.PermissionsModifyAllData
      FROM User
      WHERE
        IsActive = TRUE
        AND (UserType IN (
          'CspLitePortal',
          'PowerCustomerSuccess',
          'CustomerSuccess',
          'PowerPartner'
        )
        OR (UserType = 'Standard'
        AND Profile.PermissionsModifyAllData = TRUE))
      ORDER BY CreatedDate DESC
    ];

    Set<Id> userIds = new Set<Id>();
    Map<String, Id> userIdByEmail = new Map<String, Id>();
    for (User u : extUsers) {
      if (isInternalAdmin(u)) {
        continue;
      }
      userIds.add(u.Id);
      if (String.isNotBlank(u.Email)) {
        userIdByEmail.put(u.Email.trim().toLowerCase(), u.Id);
      }
    }
    List<Id> scannedUserIds = new List<Id>(userIds);

    // Optional repair: auto-link by email before scanning
    if (repair == true && !userIdByEmail.isEmpty()) {
      Set<String> userEmails = userIdByEmail.keySet();
      List<Etudiant__c> unlinkedEtu = new List<Etudiant__c>();
      List<Etudiant__c> unlinkedStudents = Database.queryWithBinds(
        'SELECT Id, Email__c, Utilisateur_Salesforce__c, OwnerId ' +
          'FROM Etudiant__c ' +
          'WHERE Utilisateur_Salesforce__c = null AND Email__c IN :userEmails',
        new Map<String, Object>{ 'userEmails' => userEmails },
        AccessLevel.SYSTEM_MODE
      );
      for (Etudiant__c e : unlinkedStudents) {
        Id uid = userIdByEmail.get(e.Email__c.trim().toLowerCase());
        if (uid != null) {
          e.Utilisateur_Salesforce__c = uid;
          e.OwnerId = uid;
          unlinkedEtu.add(e);
        }
      }
      if (!unlinkedEtu.isEmpty()) {
        update unlinkedEtu;
      }

      List<Enseignant__c> unlinkedEns = new List<Enseignant__c>();
      List<Enseignant__c> unlinkedTeachers = Database.queryWithBinds(
        'SELECT Id, Email__c, Utilisateur_Salesforce__c, OwnerId ' +
          'FROM Enseignant__c ' +
          'WHERE Utilisateur_Salesforce__c = null AND Email__c IN :userEmails',
        new Map<String, Object>{ 'userEmails' => userEmails },
        AccessLevel.SYSTEM_MODE
      );
      for (Enseignant__c t : unlinkedTeachers) {
        Id uid = userIdByEmail.get(t.Email__c.trim().toLowerCase());
        if (uid != null) {
          t.Utilisateur_Salesforce__c = uid;
          t.OwnerId = uid;
          unlinkedEns.add(t);
        }
      }
      if (!unlinkedEns.isEmpty()) {
        update unlinkedEns;
      }
    }

    Map<Id, Etudiant__c> etuByUser = new Map<Id, Etudiant__c>();
    List<Etudiant__c> linkedStudents = Database.queryWithBinds(
      'SELECT Id, OwnerId, Utilisateur_Salesforce__c ' +
      'FROM Etudiant__c WHERE Utilisateur_Salesforce__c IN :scannedUserIds',
      new Map<String, Object>{ 'scannedUserIds' => scannedUserIds },
      AccessLevel.SYSTEM_MODE
    );
    for (Etudiant__c e : linkedStudents) {
      etuByUser.put(e.Utilisateur_Salesforce__c, e);
    }

    Map<Id, Enseignant__c> ensByUser = new Map<Id, Enseignant__c>();
    List<Enseignant__c> linkedTeachers = Database.queryWithBinds(
      'SELECT Id, OwnerId, Utilisateur_Salesforce__c ' +
      'FROM Enseignant__c WHERE Utilisateur_Salesforce__c IN :scannedUserIds',
      new Map<String, Object>{ 'scannedUserIds' => scannedUserIds },
      AccessLevel.SYSTEM_MODE
    );
    for (Enseignant__c t : linkedTeachers) {
      ensByUser.put(t.Utilisateur_Salesforce__c, t);
    }

    Map<Id, Responsable_c__c> respByUser = new Map<Id, Responsable_c__c>();
    List<Responsable_c__c> linkedResponsibles = Database.queryWithBinds(
      'SELECT Id, OwnerId, User__c ' +
      'FROM Responsable_c__c WHERE User__c IN :scannedUserIds',
      new Map<String, Object>{ 'scannedUserIds' => scannedUserIds },
      AccessLevel.SYSTEM_MODE
    );
    for (Responsable_c__c r : linkedResponsibles) {
      respByUser.put(r.User__c, r);
    }

    // Repair OwnerId mismatches first (non-setup DML)
    if (repair == true) {
      List<Etudiant__c> fixEtu = new List<Etudiant__c>();
      for (Etudiant__c e : etuByUser.values()) {
        if (e.OwnerId != e.Utilisateur_Salesforce__c) {
          e.OwnerId = e.Utilisateur_Salesforce__c;
          fixEtu.add(e);
        }
      }
      if (!fixEtu.isEmpty())
        update fixEtu;

      List<Enseignant__c> fixEns = new List<Enseignant__c>();
      for (Enseignant__c t : ensByUser.values()) {
        if (t.OwnerId != t.Utilisateur_Salesforce__c) {
          t.OwnerId = t.Utilisateur_Salesforce__c;
          fixEns.add(t);
        }
      }
      if (!fixEns.isEmpty())
        update fixEns;
    }

    // Repair PSG assignments (setup DML — only if no non-setup DML happened in this call;
    // if non-setup DML occurred, enqueue ProvisioningQueueable; otherwise run synchronously!)
    Set<Id> psgUsersToRepair = new Set<Id>();
    Set<String> psgDeveloperNames = new Set<String>{
      PortalProvisioningService.PSG_STUDENT,
      PortalProvisioningService.PSG_TEACHER,
      PortalProvisioningService.PSG_RESPONSABLE
    };
    if (repair == true) {
      if (Limits.getDmlStatements() == 0) {
        PortalProvisioningService.reconcileUsers(userIds);
      } else {
        PortalProvisioningService.enqueueReconcile(userIds);
      }
    }

    Map<Id, List<String>> psgsByUser = new Map<Id, List<String>>();
    List<PermissionSetAssignment> assignments = Database.queryWithBinds(
      'SELECT AssigneeId, PermissionSetGroup.DeveloperName, PermissionSetGroup.Status ' +
        'FROM PermissionSetAssignment ' +
        'WHERE AssigneeId IN :userIds AND PermissionSetGroup.DeveloperName IN :psgDeveloperNames',
      new Map<String, Object>{
        'userIds' => userIds,
        'psgDeveloperNames' => psgDeveloperNames
      },
      AccessLevel.SYSTEM_MODE
    );
    for (PermissionSetAssignment psa : assignments) {
      if (!psgsByUser.containsKey(psa.AssigneeId)) {
        psgsByUser.put(psa.AssigneeId, new List<String>());
      }
      psgsByUser.get(psa.AssigneeId)
        .add(
          psa.PermissionSetGroup.DeveloperName +
            ' (' +
            psa.PermissionSetGroup.Status +
            ')'
        );
    }

    Id siteId = null;
    List<Network> nets = [
      SELECT Id
      FROM Network
      WHERE Name = 'Plateforme PFE'
      LIMIT 1
    ];
    if (!nets.isEmpty())
      siteId = nets[0].Id;

    Set<Id> siteMemberUserIds = new Set<Id>();
    if (siteId != null) {
      List<NetworkMember> members = Database.queryWithBinds(
        'SELECT MemberId FROM NetworkMember WHERE NetworkId = :siteId AND MemberId IN :userIds',
        new Map<String, Object>{ 'siteId' => siteId, 'userIds' => userIds },
        AccessLevel.SYSTEM_MODE
      );
      for (NetworkMember nm : members) {
        siteMemberUserIds.add(nm.MemberId);
      }
    }

    for (User u : extUsers) {
      summary.totalScanned++;
      UserAuditRow row = new UserAuditRow();
      row.userId = u.Id;
      row.name = u.Name;
      row.profileName = u.Profile.Name;
      row.licenseName = u.Profile.UserLicense.Name;
      row.isActive = u.IsActive;

      if (isInternalAdmin(u)) {
        row.expectedRole = 'internal, no portal record required';
        row.ownerOk = true;
        row.assignedPsg = 'N/A';
        row.psgOk = true;
        row.siteMemberOk = true;
        summary.healthyCount++;
        summary.rows.add(row);
        continue;
      }

      Boolean hasEtu = etuByUser.containsKey(u.Id);
      Boolean hasEns = ensByUser.containsKey(u.Id);
      Boolean hasResp = respByUser.containsKey(u.Id);

      if (hasResp) {
        row.expectedRole = PortalProvisioningService.PSG_RESPONSABLE;
        row.linkedRecordId = respByUser.get(u.Id).Id;
        row.ownerOk = !hasEns || ensByUser.get(u.Id).OwnerId == u.Id;
        if (!hasEns)
          row.issues.add('Missing Enseignant__c record for Responsable');
      } else if (hasEns) {
        row.expectedRole = PortalProvisioningService.PSG_TEACHER;
        row.linkedRecordId = ensByUser.get(u.Id).Id;
        row.ownerOk = ensByUser.get(u.Id).OwnerId == u.Id;
      } else if (hasEtu) {
        row.expectedRole = PortalProvisioningService.PSG_STUDENT;
        row.linkedRecordId = etuByUser.get(u.Id).Id;
        row.ownerOk = etuByUser.get(u.Id).OwnerId == u.Id;
      } else {
        row.expectedRole = 'NONE';
        row.ownerOk = false;
        row.issues.add('Missing Etudiant__c / Enseignant__c record');
      }

      if (row.ownerOk == false && (hasEtu || hasEns)) {
        row.issues.add('OwnerId mismatch on linked record');
      }

      List<String> assigned = psgsByUser.get(u.Id);
      row.assignedPsg = assigned != null ? String.join(assigned, ', ') : 'NONE';
      row.psgOk =
        row.expectedRole != 'NONE' &&
        assigned != null &&
        assigned.size() == 1 &&
        assigned[0].startsWith(row.expectedRole + ' (Updated)');
      if (!row.psgOk && row.expectedRole != 'NONE') {
        row.issues.add(
          'PSG mismatch (expected ' +
            row.expectedRole +
            ', found ' +
            row.assignedPsg +
            ')'
        );
      }

      row.siteMemberOk = siteMemberUserIds.contains(u.Id);
      if (!row.siteMemberOk) {
        row.issues.add('Not a NetworkMember of Plateforme PFE');
      }

      if (row.issues.isEmpty()) {
        summary.healthyCount++;
      } else {
        summary.issueUserCount++;
        PortalProvisioningService.notifyAdminsOfFailure(
          'Portal Audit Issue: ' + u.Name,
          String.join(row.issues, '; '),
          u.Id
        );
      }
      summary.rows.add(row);
    }

    System.debug(
      'AUDIT SUMMARY: scanned=' +
        summary.totalScanned +
        ', healthy=' +
        summary.healthyCount +
        ', issues=' +
        summary.issueUserCount
    );
    for (UserAuditRow r : summary.rows) {
      System.debug(
        'AUDIT USER: ' +
          r.name +
          ' (' +
          r.profileName +
          ') | role=' +
          r.expectedRole +
          ' | ownerOk=' +
          r.ownerOk +
          ' | psg=' +
          r.assignedPsg +
          ' | siteMember=' +
          r.siteMemberOk +
          ' | issues=' +
          r.issues
      );
    }
    return summary;
  }

  private static Boolean isInternalAdmin(User u) {
    return u != null &&
      u.UserType == 'Standard' &&
      u.Profile.PermissionsModifyAllData == true;
  }
}
