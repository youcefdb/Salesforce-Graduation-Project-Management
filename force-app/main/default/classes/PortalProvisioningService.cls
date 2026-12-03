/**
 * Automates record ownership and role-based Permission Set Group assignment
 * across all creation orders, with Queueable Mixed-DML isolation and visible
 * admin error notifications via Notification__c.
 */
public with sharing class PortalProvisioningService {
    public static final String PSG_STUDENT = 'PFE_Student';
    public static final String PSG_TEACHER = 'PFE_Teacher';
    public static final String PSG_RESPONSABLE = 'PFE_Responsable';

    public static void syncStudentOwnership(List<Etudiant__c> records, Map<Id, Etudiant__c> oldMap) {
        if (records == null) {
            return;
        }
        for (Etudiant__c rec : records) {
            if (rec.Utilisateur_Salesforce__c != null && rec.OwnerId != rec.Utilisateur_Salesforce__c) {
                rec.OwnerId = rec.Utilisateur_Salesforce__c;
            }
        }
    }

    public static void syncTeacherOwnership(List<Enseignant__c> records, Map<Id, Enseignant__c> oldMap) {
        if (records == null) {
            return;
        }
        for (Enseignant__c rec : records) {
            if (rec.Utilisateur_Salesforce__c != null && rec.OwnerId != rec.Utilisateur_Salesforce__c) {
                rec.OwnerId = rec.Utilisateur_Salesforce__c;
            }
        }
    }

    public static void handleStudentAfterSave(List<Etudiant__c> records, Map<Id, Etudiant__c> oldMap) {
        Set<Id> userIds = new Set<Id>();
        for (Etudiant__c rec : records) {
            if (rec.Utilisateur_Salesforce__c != null) {
                userIds.add(rec.Utilisateur_Salesforce__c);
            }
        }
        enqueueReconcile(userIds);
    }

    public static void handleTeacherAfterSave(List<Enseignant__c> records, Map<Id, Enseignant__c> oldMap) {
        Set<Id> userIds = new Set<Id>();
        for (Enseignant__c rec : records) {
            if (rec.Utilisateur_Salesforce__c != null) {
                userIds.add(rec.Utilisateur_Salesforce__c);
            }
        }
        enqueueReconcile(userIds);
    }

    public static void handleResponsibleAfterSave(List<Responsable_c__c> records, Map<Id, Responsable_c__c> oldMap) {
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
        Set<Id> userIds = new Set<Id>();
        for (User u : users) {
            if (u.IsActive == true) {
                userIds.add(u.Id);
            }
        }
        if (userIds.isEmpty()) {
            return;
        }
        if (!System.isQueueable() && Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
            System.enqueueJob(new UserLinkQueueable(userIds));
        }
    }

    public static void enqueueReconcile(Set<Id> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return;
        }
        if (Test.isRunningTest()) {
            if (!System.isFuture() && !System.isBatch() && !System.isQueueable()) {
                System.enqueueJob(new ProvisioningQueueable(userIds));
            } else {
                reconcileUsers(userIds);
            }
            return;
        }
        if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
            System.enqueueJob(new ProvisioningQueueable(userIds));
        } else {
            notifyAdminsOfFailure(
                'Portal Provisioning Queue Limit',
                'Queueable limit reached while provisioning users: ' + String.join(new List<Id>(userIds), ', '),
                null
            );
        }
    }

    @future
    public static void assignRoleGroupsFuture(Set<Id> studentUserIds, Set<Id> teacherUserIds, Set<Id> respUserIds) {
        assignRoleGroups(studentUserIds, teacherUserIds, respUserIds);
    }

    public static void assignRoleGroups(Set<Id> studentUserIds, Set<Id> teacherUserIds, Set<Id> respUserIds) {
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
                Map<Id, User> usersById = new Map<Id, User>([
                    SELECT Id, Email, IsActive
                    FROM User
                    WHERE Id IN :userIds AND IsActive = true
                ]);
                if (usersById.isEmpty()) {
                    return;
                }

                Map<String, Id> userIdByEmail = new Map<String, Id>();
                for (User u : usersById.values()) {
                    if (String.isNotBlank(u.Email)) {
                        userIdByEmail.put(u.Email.trim().toLowerCase(), u.Id);
                    }
                }

                List<Etudiant__c> etuToUpdate = new List<Etudiant__c>();
                for (Etudiant__c e : [
                    SELECT Id, Email__c, Utilisateur_Salesforce__c, OwnerId
                    FROM Etudiant__c
                    WHERE Utilisateur_Salesforce__c IN :usersById.keySet()
                       OR (Utilisateur_Salesforce__c = null AND Email__c IN :userIdByEmail.keySet())
                ]) {
                    Id targetUid = e.Utilisateur_Salesforce__c != null
                        ? e.Utilisateur_Salesforce__c
                        : (String.isNotBlank(e.Email__c) ? userIdByEmail.get(e.Email__c.trim().toLowerCase()) : null);
                    if (targetUid != null && (e.Utilisateur_Salesforce__c != targetUid || e.OwnerId != targetUid)) {
                        e.Utilisateur_Salesforce__c = targetUid;
                        e.OwnerId = targetUid;
                        etuToUpdate.add(e);
                    }
                }

                List<Enseignant__c> ensToUpdate = new List<Enseignant__c>();
                for (Enseignant__c t : [
                    SELECT Id, Email__c, Utilisateur_Salesforce__c, OwnerId
                    FROM Enseignant__c
                    WHERE Utilisateur_Salesforce__c IN :usersById.keySet()
                       OR (Utilisateur_Salesforce__c = null AND Email__c IN :userIdByEmail.keySet())
                ]) {
                    Id targetUid = t.Utilisateur_Salesforce__c != null
                        ? t.Utilisateur_Salesforce__c
                        : (String.isNotBlank(t.Email__c) ? userIdByEmail.get(t.Email__c.trim().toLowerCase()) : null);
                    if (targetUid != null && (t.Utilisateur_Salesforce__c != targetUid || t.OwnerId != targetUid)) {
                        t.Utilisateur_Salesforce__c = targetUid;
                        t.OwnerId = targetUid;
                        ensToUpdate.add(t);
                    }
                }

                if (!etuToUpdate.isEmpty()) {
                    logSaveErrors(Database.update(etuToUpdate, false), 'Etudiant__c link/owner update');
                }
                if (!ensToUpdate.isEmpty()) {
                    logSaveErrors(Database.update(ensToUpdate, false), 'Enseignant__c link/owner update');
                }

                if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
                    System.enqueueJob(new ProvisioningQueueable(usersById.keySet()));
                }
            } catch (Exception ex) {
                notifyAdminsOfFailure('UserLinkQueueable Failed', ex.getMessage(), null);
            }
        }
    }

    /**
     * Step 2 (setup DML in its own transaction): assigns the exact Permission Set Group
     * for each user and removes any stale/wrong role Permission Set Group.
     */
    public class ProvisioningQueueable implements Queueable {
        private Set<Id> userIds;

        public ProvisioningQueueable(Set<Id> userIds) {
            this.userIds = userIds;
        }

        public void execute(QueueableContext qc) {
            reconcileUsers(userIds);
        }
    }

    public static void reconcileUsers(Set<Id> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return;
        }
        try {
            Set<Id> students = new Set<Id>();
            Set<Id> teachers = new Set<Id>();
            Set<Id> resps = new Set<Id>();

            for (Etudiant__c e : [
                SELECT Utilisateur_Salesforce__c
                FROM Etudiant__c
                WHERE Utilisateur_Salesforce__c IN :userIds
            ]) {
                students.add(e.Utilisateur_Salesforce__c);
            }
            for (Enseignant__c t : [
                SELECT Utilisateur_Salesforce__c
                FROM Enseignant__c
                WHERE Utilisateur_Salesforce__c IN :userIds
            ]) {
                teachers.add(t.Utilisateur_Salesforce__c);
            }
            for (Responsable_c__c r : [
                SELECT User__c
                FROM Responsable_c__c
                WHERE User__c IN :userIds
            ]) {
                resps.add(r.User__c);
            }

            // Responsable supersedes Teacher; Student does not mix with Teacher/Responsable
            teachers.removeAll(resps);
            students.removeAll(resps);
            students.removeAll(teachers);

            Map<String, PermissionSetGroup> psgByName = new Map<String, PermissionSetGroup>();
            for (PermissionSetGroup psg : [
                SELECT Id, DeveloperName, Status
                FROM PermissionSetGroup
                WHERE DeveloperName IN :new Set<String>{ PSG_STUDENT, PSG_TEACHER, PSG_RESPONSABLE }
            ]) {
                psgByName.put(psg.DeveloperName, psg);
                if (psg.Status != 'Updated' && !Test.isRunningTest()) {
                    notifyAdminsOfFailure(
                        'PermissionSetGroup Not Updated: ' + psg.DeveloperName,
                        'Status is currently "' + psg.Status + '". Assignment may be delayed.',
                        psg.Id
                    );
                }
            }

            Set<Id> allRolePsgIds = new Set<Id>();
            for (PermissionSetGroup psg : psgByName.values()) {
                allRolePsgIds.add(psg.Id);
            }

            Map<Id, Id> desiredPsgByUser = new Map<Id, Id>();
            Id studentPsgId = psgByName.containsKey(PSG_STUDENT) ? psgByName.get(PSG_STUDENT).Id : null;
            Id teacherPsgId = psgByName.containsKey(PSG_TEACHER) ? psgByName.get(PSG_TEACHER).Id : null;
            Id respPsgId = psgByName.containsKey(PSG_RESPONSABLE) ? psgByName.get(PSG_RESPONSABLE).Id : null;

            for (Id uid : students) {
                if (studentPsgId != null) desiredPsgByUser.put(uid, studentPsgId);
            }
            for (Id uid : teachers) {
                if (teacherPsgId != null) desiredPsgByUser.put(uid, teacherPsgId);
            }
            for (Id uid : resps) {
                if (respPsgId != null) desiredPsgByUser.put(uid, respPsgId);
            }

            Map<Id, List<PermissionSetAssignment>> existingByUser = new Map<Id, List<PermissionSetAssignment>>();
            for (PermissionSetAssignment psa : [
                SELECT Id, AssigneeId, PermissionSetGroupId
                FROM PermissionSetAssignment
                WHERE AssigneeId IN :userIds AND PermissionSetGroupId IN :allRolePsgIds
            ]) {
                if (!existingByUser.containsKey(psa.AssigneeId)) {
                    existingByUser.put(psa.AssigneeId, new List<PermissionSetAssignment>());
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
                        if (targetPsg != null && psa.PermissionSetGroupId == targetPsg && !hasTarget) {
                            hasTarget = true;
                        } else {
                            toDelete.add(psa);
                        }
                    }
                }
                if (targetPsg != null && !hasTarget) {
                    toInsert.add(new PermissionSetAssignment(AssigneeId = uid, PermissionSetGroupId = targetPsg));
                }
            }

            if (!toDelete.isEmpty()) {
                logDeleteErrors(Database.delete(toDelete, false), 'Remove stale role PSG assignment');
            }
            if (!toInsert.isEmpty()) {
                logSaveErrors(Database.insert(toInsert, false), 'Assign role PSG');
            }
        } catch (Exception ex) {
            notifyAdminsOfFailure('Portal Provisioning Exception', ex.getMessage() + '\n' + ex.getStackTraceString(), null);
        }
    }

    private static void logSaveErrors(List<Database.SaveResult> results, String context) {
        List<String> errs = new List<String>();
        for (Database.SaveResult sr : results) {
            if (!sr.isSuccess()) {
                for (Database.Error err : sr.getErrors()) {
                    errs.add(err.getStatusCode() + ': ' + err.getMessage());
                }
            }
        }
        if (!errs.isEmpty()) {
            notifyAdminsOfFailure('Portal Provisioning Error (' + context + ')', String.join(errs, ' | '), null);
        }
    }

    private static void logDeleteErrors(List<Database.DeleteResult> results, String context) {
        List<String> errs = new List<String>();
        for (Database.DeleteResult dr : results) {
            if (!dr.isSuccess()) {
                for (Database.Error err : dr.getErrors()) {
                    errs.add(err.getStatusCode() + ': ' + err.getMessage());
                }
            }
        }
        if (!errs.isEmpty()) {
            notifyAdminsOfFailure('Portal Provisioning Error (' + context + ')', String.join(errs, ' | '), null);
        }
    }

    public static void notifyAdminsOfFailure(String title, String message, Id linkedRecordId) {
        System.debug(LoggingLevel.ERROR, title + ' => ' + message);
        if (Test.isRunningTest()) {
            return;
        }
        try {
            List<User> admins = [
                SELECT Id
                FROM User
                WHERE IsActive = true AND Profile.Name = 'System Administrator'
                LIMIT 5
            ];
            List<Notification__c> alerts = new List<Notification__c>();
            for (User adm : admins) {
                alerts.add(new Notification__c(
                    Destinataire__c = adm.Id,
                    Titre__c = title != null ? title.left(255) : 'Portal Provisioning Error',
                    Message__c = message != null ? message.left(32000) : 'Unknown provisioning failure.',
                    Date_Notification__c = System.now(),
                    Lu__c = false,
                    Lien_Record__c = linkedRecordId != null ? String.valueOf(linkedRecordId) : null
                ));
            }
            if (!alerts.isEmpty()) {
                Database.insert(alerts, false);
            }
        } catch (Exception ignored) {
            System.debug(LoggingLevel.ERROR, 'Failed to insert admin Notification__c: ' + ignored.getMessage());
        }
    }
}
