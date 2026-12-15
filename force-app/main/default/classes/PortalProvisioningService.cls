/**
 * Automates record ownership and role-based Permission Set Group assignment
 * across all creation orders, with Queueable Mixed-DML isolation, intelligent
 * transient retry handling, and visible admin error notifications via Notification__c.
 */
public with sharing class PortalProvisioningService {
  public static final String PSG_STUDENT = 'PFE_Student';
  public static final String PSG_TEACHER = 'PFE_Teacher';
  public static final String PSG_RESPONSABLE = 'PFE_Responsable';
  public static final Integer MAX_RETRIES = 3;

  public enum ErrorCategory {
    RETRYABLE_TRANSIENT,
    PERMISSION_OR_CONFIG,
    PERMANENT_DATA
  }

  public interface QueueableDispatcher {
    Id enqueue(Queueable job);
  }

  private class SystemQueueableDispatcher implements QueueableDispatcher {
    public Id enqueue(Queueable job) {
      return System.enqueueJob(job);
    }
  }

  @TestVisible
  private static QueueableDispatcher dispatcher = new SystemQueueableDispatcher();

  @TestVisible
  private static List<String> simulatedInsertErrors = new List<String>();

  @TestVisible
  private static List<String> recordedAdminAlerts = new List<String>();

  /**
   * Narrow system-mode data access for provisioning so Private OWD on Etudiant__c /
   * Enseignant__c / Responsable_c__c never blocks automated linking or role resolution.
   */
  private without sharing class ProvisioningDataAccess {
    public List<Etudiant__c> findStudentsForLinking(
      Set<Id> userIds,
      Set<String> emails
    ) {
      return Database.queryWithBinds(
        'SELECT Id, Email__c, Utilisateur_Salesforce__c, OwnerId ' +
          'FROM Etudiant__c ' +
          'WHERE Utilisateur_Salesforce__c IN :userIds ' +
          '   OR (Utilisateur_Salesforce__c = null AND Email__c IN :emails)',
        new Map<String, Object>{ 'userIds' => userIds, 'emails' => emails },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Enseignant__c> findTeachersForLinking(
      Set<Id> userIds,
      Set<String> emails
    ) {
      return Database.queryWithBinds(
        'SELECT Id, Email__c, Utilisateur_Salesforce__c, OwnerId ' +
          'FROM Enseignant__c ' +
          'WHERE Utilisateur_Salesforce__c IN :userIds ' +
          '   OR (Utilisateur_Salesforce__c = null AND Email__c IN :emails)',
        new Map<String, Object>{ 'userIds' => userIds, 'emails' => emails },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Etudiant__c> findLinkedStudents(Set<Id> userIds) {
      return Database.queryWithBinds(
        'SELECT Utilisateur_Salesforce__c FROM Etudiant__c WHERE Utilisateur_Salesforce__c IN :userIds',
        new Map<String, Object>{ 'userIds' => userIds },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Enseignant__c> findLinkedTeachers(Set<Id> userIds) {
      return Database.queryWithBinds(
        'SELECT Utilisateur_Salesforce__c FROM Enseignant__c WHERE Utilisateur_Salesforce__c IN :userIds',
        new Map<String, Object>{ 'userIds' => userIds },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Responsable_c__c> findLinkedResponsibles(Set<Id> userIds) {
      return Database.queryWithBinds(
        'SELECT User__c FROM Responsable_c__c WHERE User__c IN :userIds',
        new Map<String, Object>{ 'userIds' => userIds },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Database.SaveResult> updateRecords(List<SObject> records) {
      return Database.update(records, false, AccessLevel.SYSTEM_MODE);
    }
  }

  public static void syncStudentOwnership(
    List<Etudiant__c> records,
    Map<Id, Etudiant__c> oldMap
  ) {
    if (records == null) {
      return;
    }
    for (Etudiant__c rec : records) {
      if (
        rec.Utilisateur_Salesforce__c != null &&
        rec.OwnerId != rec.Utilisateur_Salesforce__c
      ) {
        rec.OwnerId = rec.Utilisateur_Salesforce__c;
      }
    }
  }

  public static void syncTeacherOwnership(
    List<Enseignant__c> records,
    Map<Id, Enseignant__c> oldMap
  ) {
    if (records == null) {
      return;
    }
    for (Enseignant__c rec : records) {
      if (
        rec.Utilisateur_Salesforce__c != null &&
        rec.OwnerId != rec.Utilisateur_Salesforce__c
      ) {
        rec.OwnerId = rec.Utilisateur_Salesforce__c;
      }
    }
  }

  public static void handleStudentAfterSave(
    List<Etudiant__c> records,
    Map<Id, Etudiant__c> oldMap
  ) {
    Set<Id> userIds = new Set<Id>();
    if (records != null) {
      for (Etudiant__c rec : records) {
        if (rec.Utilisateur_Salesforce__c != null) {
          userIds.add(rec.Utilisateur_Salesforce__c);
        }
      }
    }
    if (oldMap != null) {
      for (Etudiant__c prev : oldMap.values()) {
        if (prev.Utilisateur_Salesforce__c != null) {
          userIds.add(prev.Utilisateur_Salesforce__c);
        }
      }
    }
    enqueueReconcile(userIds);
  }

  public static void handleTeacherAfterSave(
    List<Enseignant__c> records,
    Map<Id, Enseignant__c> oldMap
  ) {
    Set<Id> userIds = new Set<Id>();
    if (records != null) {
      for (Enseignant__c rec : records) {
        if (rec.Utilisateur_Salesforce__c != null) {
          userIds.add(rec.Utilisateur_Salesforce__c);
        }
      }
    }
    if (oldMap != null) {
      for (Enseignant__c prev : oldMap.values()) {
        if (prev.Utilisateur_Salesforce__c != null) {
          userIds.add(prev.Utilisateur_Salesforce__c);
        }
      }
    }
    enqueueReconcile(userIds);
  }

  public static void handleResponsibleAfterSave(
    List<Responsable_c__c> records,
    Map<Id, Responsable_c__c> oldMap
  ) {
    Set<Id> userIds = new Set<Id>();
    if (records != null) {
      for (Responsable_c__c rec : records) {
        if (rec.User__c != null) {
          userIds.add(rec.User__c);
        }
      }
    }
    if (oldMap != null) {
      for (Responsable_c__c prev : oldMap.values()) {
        if (prev.User__c != null) {
          userIds.add(prev.User__c);
        }
      }
    }
    enqueueReconcile(userIds);
  }

  public static void handleUserAfterSave(List<User> users) {
    handleUserAfterSave(users, null);
  }

  public static void handleUserAfterSave(
    List<User> users,
    Map<Id, User> oldMap
  ) {
    if (users == null || users.isEmpty()) {
      return;
    }
    Set<Id> linkUserIds = new Set<Id>();
    Set<Id> deactivatedUserIds = new Set<Id>();

    for (User u : users) {
      if (oldMap == null) {
        if (u.IsActive == true) {
          linkUserIds.add(u.Id);
        }
      } else {
        User prev = oldMap.get(u.Id);
        Boolean activeChanged = prev != null && u.IsActive != prev.IsActive;
        Boolean emailChanged = prev != null && u.Email != prev.Email;
        if (u.IsActive == true && (activeChanged || emailChanged)) {
          linkUserIds.add(u.Id);
        } else if (u.IsActive == false && activeChanged) {
          deactivatedUserIds.add(u.Id);
        }
      }
    }

    if (!linkUserIds.isEmpty()) {
      enqueueJobSafely(new UserLinkQueueable(linkUserIds), linkUserIds);
    }
    if (!deactivatedUserIds.isEmpty()) {
      enqueueReconcile(deactivatedUserIds);
    }
  }

  private static Set<Id> queuedReconcileUsers = new Set<Id>();

  public static void enqueueReconcile(Set<Id> userIds) {
    enqueueReconcile(userIds, 0);
  }

  private static void enqueueReconcile(Set<Id> userIds, Integer retryCount) {
    if (userIds == null || userIds.isEmpty()) {
      return;
    }
    Set<Id> targetIds = new Set<Id>(userIds);
    Boolean isInitial = retryCount == null || retryCount == 0;
    if (isInitial) {
      targetIds.removeAll(queuedReconcileUsers);
      if (targetIds.isEmpty()) {
        return;
      }
    }
    if (
      enqueueJobSafely(
        new ProvisioningQueueable(targetIds, retryCount),
        targetIds
      ) && isInitial
    ) {
      queuedReconcileUsers.addAll(targetIds);
    }
  }

  private static Boolean enqueueJobSafely(Queueable job, Set<Id> userIds) {
    if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
      try {
        dispatcher.enqueue(job);
        return true;
      } catch (Exception ex) {
        notifyAdminsOfFailure(
          'Portal Provisioning Enqueue Error',
          ex.getMessage() +
            ' | Users: ' +
            String.join(new List<Id>(userIds), ', '),
          null
        );
        return false;
      }
    } else {
      notifyAdminsOfFailure(
        'Portal Provisioning Queue Limit',
        'Queueable limit reached while provisioning users: ' +
        String.join(new List<Id>(userIds), ', '),
        null
      );
      return false;
    }
  }

  @future
  public static void assignRoleGroupsFuture(
    Set<Id> studentUserIds,
    Set<Id> teacherUserIds,
    Set<Id> respUserIds
  ) {
    assignRoleGroups(studentUserIds, teacherUserIds, respUserIds);
  }

  public static void assignRoleGroups(
    Set<Id> studentUserIds,
    Set<Id> teacherUserIds,
    Set<Id> respUserIds
  ) {
    Set<Id> allUsers = new Set<Id>();
    if (studentUserIds != null) {
      allUsers.addAll(studentUserIds);
    }
    if (teacherUserIds != null) {
      allUsers.addAll(teacherUserIds);
    }
    if (respUserIds != null) {
      allUsers.addAll(respUserIds);
    }
    if (!allUsers.isEmpty()) {
      reconcileUsers(allUsers);
    }
  }

  /**
   * Step 1 (non-setup DML in its own transaction): links unlinked Etudiant__c / Enseignant__c
   * records matching User.Email or already pointing to the User, ensuring OwnerId is set,
   * then chains ProvisioningQueueable for setup DML (PermissionSetAssignment).
   */
  public class UserLinkQueueable implements Queueable {
    private Set<Id> userIds;

    public UserLinkQueueable(Set<Id> userIds) {
      this.userIds = userIds;
    }

    public void execute(QueueableContext qc) {
      try {
        Map<Id, User> usersById = new Map<Id, User>(
          [
            SELECT Id, Email, IsActive
            FROM User
            WHERE Id IN :userIds AND IsActive = TRUE
          ]
        );
        if (usersById.isEmpty()) {
          return;
        }

        Map<String, Id> userIdByEmail = new Map<String, Id>();
        for (User u : usersById.values()) {
          if (String.isNotBlank(u.Email)) {
            userIdByEmail.put(u.Email.trim().toLowerCase(), u.Id);
          }
        }

        ProvisioningDataAccess dataAccess = new ProvisioningDataAccess();
        List<Etudiant__c> etuToUpdate = new List<Etudiant__c>();
        for (
          Etudiant__c e : dataAccess.findStudentsForLinking(
            usersById.keySet(),
            userIdByEmail.keySet()
          )
        ) {
          Id targetUid = e.Utilisateur_Salesforce__c != null
            ? e.Utilisateur_Salesforce__c
            : (String.isNotBlank(e.Email__c)
                ? userIdByEmail.get(e.Email__c.trim().toLowerCase())
                : null);
          if (
            targetUid != null &&
            (e.Utilisateur_Salesforce__c != targetUid ||
            e.OwnerId != targetUid)
          ) {
            e.Utilisateur_Salesforce__c = targetUid;
            e.OwnerId = targetUid;
            etuToUpdate.add(e);
          }
        }

        List<Enseignant__c> ensToUpdate = new List<Enseignant__c>();
        for (
          Enseignant__c t : dataAccess.findTeachersForLinking(
            usersById.keySet(),
            userIdByEmail.keySet()
          )
        ) {
          Id targetUid = t.Utilisateur_Salesforce__c != null
            ? t.Utilisateur_Salesforce__c
            : (String.isNotBlank(t.Email__c)
                ? userIdByEmail.get(t.Email__c.trim().toLowerCase())
                : null);
          if (
            targetUid != null &&
            (t.Utilisateur_Salesforce__c != targetUid ||
            t.OwnerId != targetUid)
          ) {
            t.Utilisateur_Salesforce__c = targetUid;
            t.OwnerId = targetUid;
            ensToUpdate.add(t);
          }
        }

        if (!etuToUpdate.isEmpty()) {
          reportDmlErrors(
            dataAccess.updateRecords(etuToUpdate),
            etuToUpdate,
            'Etudiant__c link/owner update'
          );
        }
        if (!ensToUpdate.isEmpty()) {
          reportDmlErrors(
            dataAccess.updateRecords(ensToUpdate),
            ensToUpdate,
            'Enseignant__c link/owner update'
          );
        }

        enqueueReconcile(usersById.keySet(), 0);
      } catch (Exception ex) {
        notifyAdminsOfFailure(
          'UserLinkQueueable Failed',
          ex.getMessage() + '\n' + ex.getStackTraceString(),
          null
        );
      }
    }
  }

  /**
   * Step 2 (setup DML in its own transaction): assigns the exact Permission Set Group
   * for each user, removes stale/wrong role Permission Set Groups, and retries transient failures.
   */
  public class ProvisioningQueueable implements Queueable {
    private Set<Id> userIds;
    private Integer retryCount;

    public ProvisioningQueueable(Set<Id> userIds) {
      this(userIds, 0);
    }

    public ProvisioningQueueable(Set<Id> userIds, Integer retryCount) {
      this.userIds = userIds;
      this.retryCount = retryCount == null ? 0 : retryCount;
    }

    public void execute(QueueableContext qc) {
      reconcileUsers(userIds, retryCount);
    }
  }

  public static void reconcileUsers(Set<Id> userIds) {
    reconcileUsers(userIds, 0);
  }

  public static void reconcileUsers(Set<Id> userIds, Integer retryCount) {
    if (userIds == null || userIds.isEmpty()) {
      return;
    }
    Integer currentAttempt = retryCount == null ? 0 : retryCount;
    try {
      Map<Id, User> activeUsers = new Map<Id, User>(
        [
          SELECT Id, IsActive
          FROM User
          WHERE Id IN :userIds AND IsActive = TRUE
        ]
      );

      Set<Id> students = new Set<Id>();
      Set<Id> teachers = new Set<Id>();
      Set<Id> resps = new Set<Id>();

      if (!activeUsers.isEmpty()) {
        ProvisioningDataAccess dataAccess = new ProvisioningDataAccess();
        for (
          Etudiant__c e : dataAccess.findLinkedStudents(activeUsers.keySet())
        ) {
          students.add(e.Utilisateur_Salesforce__c);
        }
        for (
          Enseignant__c t : dataAccess.findLinkedTeachers(activeUsers.keySet())
        ) {
          teachers.add(t.Utilisateur_Salesforce__c);
        }
        for (
          Responsable_c__c r : dataAccess.findLinkedResponsibles(
            activeUsers.keySet()
          )
        ) {
          resps.add(r.User__c);
        }
      }

      // Responsable supersedes Teacher; Student does not mix with Teacher/Responsable
      teachers.removeAll(resps);
      students.removeAll(resps);
      students.removeAll(teachers);

      Map<String, PermissionSetGroup> psgByName = new Map<String, PermissionSetGroup>();
      Set<String> pendingPsgs = new Set<String>();
      for (PermissionSetGroup psg : [
        SELECT Id, DeveloperName, Status
        FROM PermissionSetGroup
        WHERE
          DeveloperName IN :new Set<String>{
            PSG_STUDENT,
            PSG_TEACHER,
            PSG_RESPONSABLE
          }
      ]) {
        psgByName.put(psg.DeveloperName, psg);
        if (psg.Status != 'Updated') {
          pendingPsgs.add(psg.DeveloperName + ' (' + psg.Status + ')');
        }
      }

      if (!pendingPsgs.isEmpty()) {
        String msg =
          'PermissionSetGroup not yet Updated: ' +
          String.join(new List<String>(pendingPsgs), ', ');
        if (currentAttempt < MAX_RETRIES) {
          enqueueReconcile(userIds, currentAttempt + 1);
          return;
        }
        notifyAdminsOfFailure('PSG Calculation Timeout', msg, null);
        return;
      }

      Set<Id> allRolePsgIds = new Set<Id>();
      for (PermissionSetGroup psg : psgByName.values()) {
        allRolePsgIds.add(psg.Id);
      }

      Map<Id, Id> desiredPsgByUser = new Map<Id, Id>();
      Id studentPsgId = psgByName.containsKey(PSG_STUDENT)
        ? psgByName.get(PSG_STUDENT).Id
        : null;
      Id teacherPsgId = psgByName.containsKey(PSG_TEACHER)
        ? psgByName.get(PSG_TEACHER).Id
        : null;
      Id respPsgId = psgByName.containsKey(PSG_RESPONSABLE)
        ? psgByName.get(PSG_RESPONSABLE).Id
        : null;

      for (Id uid : students) {
        if (studentPsgId != null)
          desiredPsgByUser.put(uid, studentPsgId);
      }
      for (Id uid : teachers) {
        if (teacherPsgId != null)
          desiredPsgByUser.put(uid, teacherPsgId);
      }
      for (Id uid : resps) {
        if (respPsgId != null)
          desiredPsgByUser.put(uid, respPsgId);
      }

      Map<Id, List<PermissionSetAssignment>> existingByUser = new Map<Id, List<PermissionSetAssignment>>();
      for (PermissionSetAssignment psa : [
        SELECT Id, AssigneeId, PermissionSetGroupId
        FROM PermissionSetAssignment
        WHERE AssigneeId IN :userIds AND PermissionSetGroupId IN :allRolePsgIds
      ]) {
        if (!existingByUser.containsKey(psa.AssigneeId)) {
          existingByUser.put(
            psa.AssigneeId,
            new List<PermissionSetAssignment>()
          );
        }
        existingByUser.get(psa.AssigneeId).add(psa);
      }

      List<PermissionSetAssignment> toInsert = new List<PermissionSetAssignment>();
      List<PermissionSetAssignment> toDelete = new List<PermissionSetAssignment>();

      for (Id uid : userIds) {
        Id targetPsg = desiredPsgByUser.get(uid);
        Boolean hasTarget = false;
        List<PermissionSetAssignment> currentList = existingByUser.get(uid);
        if (currentList != null) {
          for (PermissionSetAssignment psa : currentList) {
            if (
              targetPsg != null &&
              psa.PermissionSetGroupId == targetPsg &&
              !hasTarget
            ) {
              hasTarget = true;
            } else {
              toDelete.add(psa);
            }
          }
        }
        if (targetPsg != null && !hasTarget) {
          toInsert.add(
            new PermissionSetAssignment(
              AssigneeId = uid,
              PermissionSetGroupId = targetPsg
            )
          );
        }
      }

      if (!toDelete.isEmpty()) {
        reportDeleteErrors(
          Database.delete(toDelete, false),
          toDelete,
          'Remove stale role PSG assignment'
        );
      }

      if (!toInsert.isEmpty()) {
        handleAssignmentInserts(toInsert, currentAttempt);
      }
    } catch (Exception ex) {
      notifyAdminsOfFailure(
        'Portal Provisioning Exception',
        ex.getMessage() + '\n' + ex.getStackTraceString(),
        null
      );
    }
  }

  private static void handleAssignmentInserts(
    List<PermissionSetAssignment> toInsert,
    Integer currentAttempt
  ) {
    Set<Id> retryUserIds = new Set<Id>();
    List<String> permanentErrors = new List<String>();

    if (!simulatedInsertErrors.isEmpty()) {
      for (PermissionSetAssignment psa : toInsert) {
        for (String simErr : simulatedInsertErrors) {
          if (
            simErr.contains('UNABLE_TO_LOCK_ROW') &&
            currentAttempt < MAX_RETRIES
          ) {
            retryUserIds.add(psa.AssigneeId);
          } else {
            permanentErrors.add('User=' + psa.AssigneeId + ' | ' + simErr);
          }
        }
      }
    } else {
      List<Database.SaveResult> results = Database.insert(toInsert, false);
      for (Integer i = 0; i < results.size(); i++) {
        Database.SaveResult sr = results[i];
        if (!sr.isSuccess()) {
          PermissionSetAssignment failed = toInsert[i];
          for (Database.Error err : sr.getErrors()) {
            ErrorCategory category = classifyError(
              err.getStatusCode(),
              err.getMessage()
            );
            String detail = formatErrorDetail(
              failed.AssigneeId,
              failed.PermissionSetGroupId,
              category,
              err
            );
            if (
              category == ErrorCategory.RETRYABLE_TRANSIENT &&
              currentAttempt < MAX_RETRIES
            ) {
              retryUserIds.add(failed.AssigneeId);
            } else {
              permanentErrors.add(detail);
            }
          }
        }
      }
    }

    if (!retryUserIds.isEmpty()) {
      enqueueReconcile(retryUserIds, currentAttempt + 1);
    }
    if (!permanentErrors.isEmpty()) {
      notifyAdminsOfFailure(
        'Portal Provisioning Error (Assign role PSG)',
        String.join(permanentErrors, ' || '),
        null
      );
    }
  }

  @TestVisible
  private static ErrorCategory classifyError(StatusCode code, String message) {
    if (
      code == StatusCode.UNABLE_TO_LOCK_ROW ||
      code == StatusCode.FAILED_ACTIVATION
    ) {
      return ErrorCategory.RETRYABLE_TRANSIENT;
    }
    if (
      String.isNotBlank(message) &&
      (message.containsIgnoreCase('updating') ||
      message.containsIgnoreCase('calculating'))
    ) {
      return ErrorCategory.RETRYABLE_TRANSIENT;
    }
    if (
      code == StatusCode.FIELD_INTEGRITY_EXCEPTION ||
      code == StatusCode.INSUFFICIENT_ACCESS_OR_READONLY ||
      code == StatusCode.INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY ||
      code == StatusCode.CANNOT_INSERT_UPDATE_ACTIVATE_ENTITY ||
      code == StatusCode.LICENSE_LIMIT_EXCEEDED
    ) {
      return ErrorCategory.PERMISSION_OR_CONFIG;
    }
    return ErrorCategory.PERMANENT_DATA;
  }

  private static String formatErrorDetail(
    Id userId,
    Id psgId,
    ErrorCategory category,
    Database.Error err
  ) {
    String fields = err.getFields() != null && !err.getFields().isEmpty()
      ? String.join(err.getFields(), ',')
      : 'none';
    return 'User=' +
      userId +
      ', PSG=' +
      psgId +
      ', Category=' +
      category +
      ', StatusCode=' +
      err.getStatusCode() +
      ', Fields=' +
      fields +
      ', Message=' +
      err.getMessage();
  }

  private static void reportDmlErrors(
    List<Database.SaveResult> results,
    List<SObject> records,
    String context
  ) {
    List<String> errs = new List<String>();
    for (Integer i = 0; i < results.size(); i++) {
      Database.SaveResult sr = results[i];
      if (!sr.isSuccess()) {
        Id recId = records[i].Id;
        for (Database.Error err : sr.getErrors()) {
          errs.add(
            'Record=' +
              recId +
              ' | ' +
              err.getStatusCode() +
              ': ' +
              err.getMessage()
          );
        }
      }
    }
    if (!errs.isEmpty()) {
      notifyAdminsOfFailure(
        'Portal Provisioning Error (' + context + ')',
        String.join(errs, ' | '),
        null
      );
    }
  }

  private static void reportDeleteErrors(
    List<Database.DeleteResult> results,
    List<SObject> records,
    String context
  ) {
    List<String> errs = new List<String>();
    for (Integer i = 0; i < results.size(); i++) {
      Database.DeleteResult dr = results[i];
      if (!dr.isSuccess()) {
        Id recId = records[i].Id;
        for (Database.Error err : dr.getErrors()) {
          errs.add(
            'Record=' +
              recId +
              ' | ' +
              err.getStatusCode() +
              ': ' +
              err.getMessage()
          );
        }
      }
    }
    if (!errs.isEmpty()) {
      notifyAdminsOfFailure(
        'Portal Provisioning Error (' + context + ')',
        String.join(errs, ' | '),
        null
      );
    }
  }

  public static void notifyAdminsOfFailure(
    String title,
    String message,
    Id linkedRecordId
  ) {
    String safeTitle = String.isNotBlank(title)
      ? title.left(100)
      : 'Portal Provisioning Error';
    String safeMessage = String.isNotBlank(message)
      ? message.left(32000)
      : 'Unknown provisioning failure.';
    System.debug(LoggingLevel.ERROR, safeTitle + ' => ' + safeMessage);
    recordedAdminAlerts.add(safeTitle + ': ' + safeMessage);

    try {
      List<User> admins = [
        SELECT Id
        FROM User
        WHERE IsActive = TRUE AND Profile.Name = 'System Administrator'
        LIMIT 5
      ];
      List<Notification__c> alerts = new List<Notification__c>();
      for (User adm : admins) {
        alerts.add(
          new Notification__c(
            Destinataire__c = adm.Id,
            Titre__c = safeTitle,
            Message__c = safeMessage,
            Date_Notification__c = System.now(),
            Lu__c = false,
            Type_Notification__c = 'Autre',
            Lien_Record__c = linkedRecordId != null
              ? String.valueOf(linkedRecordId)
              : null
          )
        );
      }
      if (!alerts.isEmpty()) {
        List<Database.SaveResult> alertResults = Database.insert(
          alerts,
          false,
          AccessLevel.SYSTEM_MODE
        );
        for (Database.SaveResult sr : alertResults) {
          if (!sr.isSuccess()) {
            for (Database.Error err : sr.getErrors()) {
              System.debug(
                LoggingLevel.ERROR,
                'Notification__c alert insert failed: ' +
                  err.getStatusCode() +
                  ' - ' +
                  err.getMessage()
              );
            }
          }
        }
      }
    } catch (Exception ex) {
      System.debug(
        LoggingLevel.ERROR,
        'Failed to insert admin Notification__c: ' + ex.getMessage()
      );
    }
  }
}
