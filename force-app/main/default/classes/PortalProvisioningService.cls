/**
 * Automates record ownership and role-based Permission Set Group assignment
 * whenever a Salesforce User is linked to Etudiant__c, Enseignant__c, or Responsable_c__c.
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
            Etudiant__c prev = oldMap != null ? oldMap.get(rec.Id) : null;
            Boolean linkChanged = prev == null || prev.Utilisateur_Salesforce__c != rec.Utilisateur_Salesforce__c;
            if (rec.Utilisateur_Salesforce__c != null && (linkChanged || rec.OwnerId != rec.Utilisateur_Salesforce__c)) {
                rec.OwnerId = rec.Utilisateur_Salesforce__c;
            }
        }
    }

    public static void syncTeacherOwnership(List<Enseignant__c> records, Map<Id, Enseignant__c> oldMap) {
        if (records == null) {
            return;
        }
        for (Enseignant__c rec : records) {
            Enseignant__c prev = oldMap != null ? oldMap.get(rec.Id) : null;
            Boolean linkChanged = prev == null || prev.Utilisateur_Salesforce__c != rec.Utilisateur_Salesforce__c;
            if (rec.Utilisateur_Salesforce__c != null && (linkChanged || rec.OwnerId != rec.Utilisateur_Salesforce__c)) {
                rec.OwnerId = rec.Utilisateur_Salesforce__c;
            }
        }
    }

    public static void handleStudentAfterSave(List<Etudiant__c> records, Map<Id, Etudiant__c> oldMap) {
        Set<Id> userIds = new Set<Id>();
        for (Etudiant__c rec : records) {
            Etudiant__c prev = oldMap != null ? oldMap.get(rec.Id) : null;
            if (rec.Utilisateur_Salesforce__c != null && (prev == null || prev.Utilisateur_Salesforce__c != rec.Utilisateur_Salesforce__c)) {
                userIds.add(rec.Utilisateur_Salesforce__c);
            }
        }
        enqueueIfNeeded(userIds, null, null);
    }

    public static void handleTeacherAfterSave(List<Enseignant__c> records, Map<Id, Enseignant__c> oldMap) {
        Set<Id> userIds = new Set<Id>();
        for (Enseignant__c rec : records) {
            Enseignant__c prev = oldMap != null ? oldMap.get(rec.Id) : null;
            if (rec.Utilisateur_Salesforce__c != null && (prev == null || prev.Utilisateur_Salesforce__c != rec.Utilisateur_Salesforce__c)) {
                userIds.add(rec.Utilisateur_Salesforce__c);
            }
        }
        enqueueIfNeeded(null, userIds, null);
    }

    public static void handleResponsibleAfterSave(List<Responsable_c__c> records, Map<Id, Responsable_c__c> oldMap) {
        Set<Id> userIds = new Set<Id>();
        for (Responsable_c__c rec : records) {
            Responsable_c__c prev = oldMap != null ? oldMap.get(rec.Id) : null;
            if (rec.User__c != null && (prev == null || prev.User__c != rec.User__c)) {
                userIds.add(rec.User__c);
            }
        }
        enqueueIfNeeded(null, null, userIds);
    }

    private static void enqueueIfNeeded(Set<Id> studentUserIds, Set<Id> teacherUserIds, Set<Id> respUserIds) {
        Boolean hasStudents = studentUserIds != null && !studentUserIds.isEmpty();
        Boolean hasTeachers = teacherUserIds != null && !teacherUserIds.isEmpty();
        Boolean hasResps = respUserIds != null && !respUserIds.isEmpty();
        if (!hasStudents && !hasTeachers && !hasResps) {
            return;
        }
        if (System.isFuture() || System.isBatch() || System.isQueueable()) {
            assignRoleGroups(studentUserIds, teacherUserIds, respUserIds);
        } else {
            assignRoleGroupsFuture(studentUserIds, teacherUserIds, respUserIds);
        }
    }

    @future
    public static void assignRoleGroupsFuture(Set<Id> studentUserIds, Set<Id> teacherUserIds, Set<Id> respUserIds) {
        assignRoleGroups(studentUserIds, teacherUserIds, respUserIds);
    }

    public static void assignRoleGroups(Set<Id> studentUserIds, Set<Id> teacherUserIds, Set<Id> respUserIds) {
        Set<Id> students = studentUserIds != null ? new Set<Id>(studentUserIds) : new Set<Id>();
        Set<Id> teachers = teacherUserIds != null ? new Set<Id>(teacherUserIds) : new Set<Id>();
        Set<Id> resps = respUserIds != null ? new Set<Id>(respUserIds) : new Set<Id>();

        // If a teacher user already has a Responsable_c__c record, promote to PFE_Responsable.
        if (!teachers.isEmpty()) {
            for (Responsable_c__c r : [
                SELECT User__c
                FROM Responsable_c__c
                WHERE User__c IN :teachers
            ]) {
                if (r.User__c != null) {
                    resps.add(r.User__c);
                    teachers.remove(r.User__c);
                }
            }
        }

        Set<Id> allUsers = new Set<Id>();
        allUsers.addAll(students);
        allUsers.addAll(teachers);
        allUsers.addAll(resps);
        if (allUsers.isEmpty()) {
            return;
        }

        Map<String, Id> psgByName = new Map<String, Id>();
        for (PermissionSetGroup psg : [
            SELECT Id, DeveloperName
            FROM PermissionSetGroup
            WHERE DeveloperName IN :new Set<String>{ PSG_STUDENT, PSG_TEACHER, PSG_RESPONSABLE }
        ]) {
            psgByName.put(psg.DeveloperName, psg.Id);
        }

        Set<Id> targetPsgIds = new Set<Id>(psgByName.values());
        Set<String> existingKeys = new Set<String>();
        for (PermissionSetAssignment psa : [
            SELECT AssigneeId, PermissionSetGroupId
            FROM PermissionSetAssignment
            WHERE AssigneeId IN :allUsers AND PermissionSetGroupId IN :targetPsgIds
        ]) {
            existingKeys.add(String.valueOf(psa.AssigneeId) + ':' + String.valueOf(psa.PermissionSetGroupId));
        }

        List<PermissionSetAssignment> toInsert = new List<PermissionSetAssignment>();
        addAssignments(students, psgByName.get(PSG_STUDENT), existingKeys, toInsert);
        addAssignments(teachers, psgByName.get(PSG_TEACHER), existingKeys, toInsert);
        addAssignments(resps, psgByName.get(PSG_RESPONSABLE), existingKeys, toInsert);

        if (!toInsert.isEmpty()) {
            Database.insert(toInsert, false);
        }
    }

    private static void addAssignments(
        Set<Id> userIds,
        Id psgId,
        Set<String> existingKeys,
        List<PermissionSetAssignment> toInsert
    ) {
        if (psgId == null || userIds == null || userIds.isEmpty()) {
            return;
        }
        for (Id uid : userIds) {
            String key = String.valueOf(uid) + ':' + String.valueOf(psgId);
            if (!existingKeys.contains(key)) {
                existingKeys.add(key);
                toInsert.add(new PermissionSetAssignment(AssigneeId = uid, PermissionSetGroupId = psgId));
            }
        }
    }
}
