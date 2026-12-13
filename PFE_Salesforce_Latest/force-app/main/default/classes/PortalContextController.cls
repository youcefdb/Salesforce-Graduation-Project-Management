public with sharing class PortalContextController {
    public static final String ROLE_STUDENT = 'student';
    public static final String ROLE_TEACHER = 'teacher';
    public static final String ROLE_RESPONSIBLE = 'responsible';
    public static final String ROLE_INTERNAL_ADMIN = 'internal_admin';
    public static final String ROLE_UNRESOLVED = 'unresolved';

    public class PortalUserContextDTO {
        @AuraEnabled public String userId;
        @AuraEnabled public String displayName;
        @AuraEnabled public String academicIdentity;
        @AuraEnabled public String portalType;
        @AuraEnabled public String role;
        @AuraEnabled public String roleLabel;
        @AuraEnabled public String academicGrade;
        @AuraEnabled public String responsibleType;
        @AuraEnabled public String studentType;
        @AuraEnabled public Boolean hasTeacherRecord;
        @AuraEnabled public Boolean isResponsible;
        @AuraEnabled public Boolean canSwitchWorkspace;
        @AuraEnabled public Boolean isStudent;
        @AuraEnabled public Boolean isInternalUser;
        @AuraEnabled public Boolean isRoleResolved;
        @AuraEnabled public Boolean hasRoleConflict;
        @AuraEnabled public String homePageName;
        @AuraEnabled public List<String> allowedPages;
        @AuraEnabled public String statusMessage;

        public PortalUserContextDTO() {
            this.academicIdentity = ROLE_UNRESOLVED;
            this.portalType = ROLE_UNRESOLVED;
            this.role = ROLE_UNRESOLVED;
            this.roleLabel = '';
            this.hasTeacherRecord = false;
            this.isResponsible = false;
            this.canSwitchWorkspace = false;
            this.isStudent = false;
            this.isInternalUser = false;
            this.isRoleResolved = false;
            this.hasRoleConflict = false;
            this.homePageName = '';
            this.allowedPages = new List<String>();
        }
    }

    /**
     * Strictly resolves the authenticated user's portal role from verified Salesforce relationships.
     * Never trusts client-supplied IDs or roles, and never defaults unresolved users to Teacher/Responsible.
     */
    @AuraEnabled(cacheable=true)
    public static PortalUserContextDTO getPortalUserContext() {
        Id currentUserId = UserInfo.getUserId();
        PortalUserContextDTO ctx = new PortalUserContextDTO();
        ctx.userId = currentUserId;

        String userType = loadUserType(currentUserId, ctx);
        ctx.isInternalUser = (userType == 'Standard');

        String studentName = checkStudentRole(currentUserId, ctx);
        String teacherName = checkTeacherRole(currentUserId, ctx);
        Boolean hasResponsible = checkResponsibleRole(currentUserId, ctx);

        // Detect invalid cross-role conflict (Student + Teacher/Responsible)
        if (ctx.isStudent && (hasResponsible || ctx.hasTeacherRecord)) {
            ctx.hasRoleConflict = true;
            ctx.isRoleResolved = false;
            ctx.academicIdentity = ROLE_UNRESOLVED;
            ctx.portalType = ROLE_UNRESOLVED;
            ctx.role = ROLE_UNRESOLVED;
            ctx.roleLabel = 'Role Conflict';
            ctx.statusMessage =
                'Your account is linked to conflicting academic roles. Please contact the platform administrator.';
            return ctx;
        }

        if (ctx.isStudent) {
            ctx.academicIdentity = ROLE_STUDENT;
            ctx.portalType = ROLE_STUDENT;
            ctx.role = ROLE_STUDENT;
            ctx.roleLabel = String.isNotBlank(ctx.studentType)
                ? 'Student · ' + ctx.studentType
                : 'Student';
            ctx.isRoleResolved = true;
            ctx.homePageName = 'Student_Dashboard__c';
            ctx.allowedPages = new List<String>{
                'Student_Dashboard__c',
                'Student_PFE__c',
                'PFE_Subjects_Catalogue__c',
                'Notifications__c',
                'Student_Profile__c'
            };
            if (String.isNotBlank(studentName)) {
                ctx.displayName = studentName;
            }
            return ctx;
        }

        // Responsible is a Teacher with additional administrative responsibilities:
        // Academic identity stays 'teacher', while portalType routes to the dedicated Responsible Portal
        // and retains Teacher capabilities.
        if (ctx.hasTeacherRecord) {
            ctx.academicIdentity = ROLE_TEACHER;
            ctx.isRoleResolved = true;
            if (hasResponsible) {
                ctx.canSwitchWorkspace = true;
                ctx.portalType = ROLE_RESPONSIBLE;
                ctx.role = ROLE_RESPONSIBLE;
                ctx.roleLabel = 'Teacher · Responsible';
                ctx.homePageName = 'Responsible_Dashboard__c';
                ctx.allowedPages = new List<String>{
                    'Responsible_Dashboard__c',
                    'Responsible_Proposals__c',
                    'Responsible_Subjects__c',
                    'Responsible_Archives__c',
                    'My_Supervised_Projects__c',
                    'My_PFE_Subjects__c',
                    'Teacher_Requests__c',
                    'Notifications__c',
                    'My_Profile__c'
                };
            } else {
                ctx.portalType = ROLE_TEACHER;
                ctx.role = ROLE_TEACHER;
                ctx.roleLabel = 'Teacher';
                ctx.homePageName = 'Home';
                ctx.allowedPages = new List<String>{
                    'Home',
                    'Teacher_Dashboard__c',
                    'My_Supervised_Projects__c',
                    'My_PFE_Subjects__c',
                    'Teacher_Archives__c',
                    'Teacher_Requests__c',
                    'Notifications__c',
                    'My_Profile__c'
                };
            }
            if (String.isNotBlank(teacherName)) {
                ctx.displayName = teacherName;
            }
            return ctx;
        }

        if (hasResponsible) {
            ctx.academicIdentity = ROLE_UNRESOLVED;
            ctx.portalType = ROLE_UNRESOLVED;
            ctx.role = ROLE_UNRESOLVED;
            ctx.roleLabel = 'Unassigned';
            ctx.isResponsible = false;
            ctx.isRoleResolved = false;
            ctx.statusMessage =
                'Your Responsible assignment requires a linked Teacher (Enseignant__c) record. Please contact the administrator.';
            return ctx;
        }

        if (ctx.isInternalUser) {
            ctx.academicIdentity = ROLE_INTERNAL_ADMIN;
            ctx.portalType = ROLE_INTERNAL_ADMIN;
            ctx.role = ROLE_INTERNAL_ADMIN;
            ctx.roleLabel = 'Internal Administrator';
            ctx.isRoleResolved = false;
            ctx.statusMessage =
                'Internal Salesforce users (Chef de département / Admin) should manage the platform from the internal Salesforce Lightning interface.';
            return ctx;
        }

        ctx.academicIdentity = ROLE_UNRESOLVED;
        ctx.portalType = ROLE_UNRESOLVED;
        ctx.role = ROLE_UNRESOLVED;
        ctx.roleLabel = 'Unassigned';
        ctx.isRoleResolved = false;
        ctx.statusMessage =
            'No Student or Teacher record is linked to your account. Please contact the administrator.';
        return ctx;
    }

    private static String loadUserType(Id currentUserId, PortalUserContextDTO ctx) {
        if (!Schema.sObjectType.User.isAccessible()) {
            return null;
        }
        try {
            List<User> users = [
                SELECT Id, Name, UserType
                FROM User
                WHERE Id = :currentUserId
                WITH USER_MODE
                LIMIT 1
            ];
            if (!users.isEmpty()) {
                ctx.displayName = users[0].Name;
                return users[0].UserType;
            }
        } catch (System.QueryException qe) {
            List<User> fallback = [
                SELECT Id, Name, UserType
                FROM User
                WHERE Id = :currentUserId
                LIMIT 1
            ];
            if (!fallback.isEmpty()) {
                ctx.displayName = fallback[0].Name;
                return fallback[0].UserType;
            }
        }
        return null;
    }

    /**
     * Queries only the record linked to UserInfo.getUserId() so external users (CspLitePortal)
     * can resolve their own role/profile when Admin-created records have Private external sharing.
     * Object-level CRUD and FLS are still strictly enforced by the caller.
     */
    private without sharing class SelfRecordReader {
        public List<Etudiant__c> findStudentByUserId(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Prenom__c, Nom__c, Type_Etudiant__c ' +
                'FROM Etudiant__c ' +
                'WHERE Utilisateur_Salesforce__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 1',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Responsable_c__c> findResponsibleByUserId(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Type_responsable__c ' +
                'FROM Responsable_c__c ' +
                'WHERE User__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 1',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Enseignant__c> findTeacherByUserId(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Prenom__c, Nom__c, Grade__c ' +
                'FROM Enseignant__c ' +
                'WHERE Utilisateur_Salesforce__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 1',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }
    }

    private static String checkStudentRole(Id currentUserId, PortalUserContextDTO ctx) {
        Boolean objAccess = Schema.sObjectType.Etudiant__c.isAccessible();
        Boolean fldAccess = Schema.sObjectType.Etudiant__c.fields.Utilisateur_Salesforce__c.isAccessible();
        System.debug(
            LoggingLevel.INFO,
            'PortalContextController.checkStudentRole: objAccess=' + objAccess + ', fldAccess=' + fldAccess
        );
        if (!objAccess || !fldAccess) {
            return null;
        }
        try {
            List<Etudiant__c> raw = new SelfRecordReader().findStudentByUserId(currentUserId);
            SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, raw);
            List<Etudiant__c> students = (List<Etudiant__c>) decision.getRecords();
            System.debug(
                LoggingLevel.INFO,
                'PortalContextController.checkStudentRole: rawSize=' + raw.size() + ', strippedSize=' + students.size()
            );
            if (!students.isEmpty()) {
                Etudiant__c s = students[0];
                ctx.isStudent = true;
                ctx.studentType = s.isSet('Type_Etudiant__c') ? s.Type_Etudiant__c : null;
                return buildFullName(
                    s.isSet('Prenom__c') ? s.Prenom__c : null,
                    s.isSet('Nom__c') ? s.Nom__c : null
                );
            }
        } catch (System.QueryException qe) {
            System.debug(LoggingLevel.ERROR, 'PortalContextController.checkStudentRole QueryException: ' + qe.getMessage());
            return null;
        }
        return null;
    }

    private static Boolean checkResponsibleRole(Id currentUserId, PortalUserContextDTO ctx) {
        if (
            !Schema.sObjectType.Responsable_c__c.isAccessible() ||
            !Schema.sObjectType.Responsable_c__c.fields.User__c.isAccessible()
        ) {
            return false;
        }
        try {
            List<Responsable_c__c> raw = new SelfRecordReader().findResponsibleByUserId(currentUserId);
            SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, raw);
            List<Responsable_c__c> responsables = (List<Responsable_c__c>) decision.getRecords();
            if (!responsables.isEmpty()) {
                Responsable_c__c r = responsables[0];
                ctx.isResponsible = true;
                ctx.responsibleType = r.isSet('Type_responsable__c') ? r.Type_responsable__c : null;
                return true;
            }
        } catch (System.QueryException qe) {
            return false;
        }
        return false;
    }

    private static String checkTeacherRole(Id currentUserId, PortalUserContextDTO ctx) {
        if (
            !Schema.sObjectType.Enseignant__c.isAccessible() ||
            !Schema.sObjectType.Enseignant__c.fields.Utilisateur_Salesforce__c.isAccessible()
        ) {
            return null;
        }
        try {
            List<Enseignant__c> raw = new SelfRecordReader().findTeacherByUserId(currentUserId);
            SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, raw);
            List<Enseignant__c> teachers = (List<Enseignant__c>) decision.getRecords();
            if (!teachers.isEmpty()) {
                Enseignant__c t = teachers[0];
                ctx.hasTeacherRecord = true;
                ctx.academicGrade = t.isSet('Grade__c') ? t.Grade__c : null;
                return buildFullName(
                    t.isSet('Prenom__c') ? t.Prenom__c : null,
                    t.isSet('Nom__c') ? t.Nom__c : null
                );
            }
        } catch (System.QueryException qe) {
            return null;
        }
        return null;
    }

    private static String buildFullName(String firstName, String lastName) {
        List<String> parts = new List<String>();
        if (String.isNotBlank(firstName)) {
            parts.add(firstName.trim());
        }
        if (String.isNotBlank(lastName)) {
            parts.add(lastName.trim());
        }
        return String.join(parts, ' ');
    }
}