public with sharing class ResponsibleProfileController {
    /**
     * Data Transfer Object representing the authenticated Responsible user's profile.
     * Structured so future role controllers (Student, Teacher) can follow the same pattern.
     */
    public class ResponsibleProfileDTO {
        @AuraEnabled public Id userId;
        @AuraEnabled public String firstName;
        @AuraEnabled public String lastName;
        @AuraEnabled public String fullName;
        @AuraEnabled public String email;
        @AuraEnabled public String phone;
        @AuraEnabled public String photoUrl;
        @AuraEnabled public Boolean hasCustomPhoto;

        @AuraEnabled public String userRole;
        @AuraEnabled public Boolean isResponsible;
        @AuraEnabled public Boolean hasMultipleResponsibleRecords;
        @AuraEnabled public String academicYear;

        @AuraEnabled public Boolean hasTeacherRecord;
        @AuraEnabled public Boolean hasMultipleTeacherRecords;
        @AuraEnabled public String grade;
        @AuraEnabled public Date recruitmentDate;

        @AuraEnabled public List<String> departments;
        @AuraEnabled public Boolean hasDepartments;
        @AuraEnabled public List<String> warnings;

        public ResponsibleProfileDTO() {
            this.hasCustomPhoto = false;
            this.isResponsible = false;
            this.hasMultipleResponsibleRecords = false;
            this.hasTeacherRecord = false;
            this.hasMultipleTeacherRecords = false;
            this.departments = new List<String>();
            this.hasDepartments = false;
            this.warnings = new List<String>();
        }
    }

    /**
     * Retrieves the profile information for the currently authenticated Responsible user.
     * Strictly uses UserInfo.getUserId() and never accepts a userId from the client.
     */
    @AuraEnabled(cacheable=true)
    public static ResponsibleProfileDTO getResponsibleProfile() {
        Id currentUserId = UserInfo.getUserId();
        ResponsibleProfileDTO dto = new ResponsibleProfileDTO();
        dto.userId = currentUserId;

        try {
            loadUserInfo(currentUserId, dto);
            loadResponsibleInfo(currentUserId, dto);
            loadTeacherAndDepartments(currentUserId, dto);
        } catch (System.QueryException qe) {
            throw new AuraHandledException(
                'You do not have sufficient permissions to view one or more profile fields.'
            );
        } catch (Exception ex) {
            throw new AuraHandledException(
                'Unable to load profile information at this time. Please try again later.'
            );
        }

        return dto;
    }

    private static void loadUserInfo(Id currentUserId, ResponsibleProfileDTO dto) {
        if (!Schema.sObjectType.User.isAccessible()) {
            throw new AuraHandledException('Insufficient permissions to access User information.');
        }

        List<User> users = [
            SELECT
                Id,
                FirstName,
                LastName,
                Name,
                Email,
                Phone,
                FullPhotoUrl,
                SmallPhotoUrl,
                IsProfilePhotoActive
            FROM User
            WHERE Id = :currentUserId
            WITH USER_MODE
            LIMIT 1
        ];

        if (users.isEmpty()) {
            dto.warnings.add('User account record could not be found.');
            return;
        }

        User currentUser = users[0];
        dto.firstName = currentUser.FirstName;
        dto.lastName = currentUser.LastName;
        dto.fullName = currentUser.Name;
        dto.email = currentUser.Email;
        dto.phone = currentUser.Phone;
        dto.hasCustomPhoto = currentUser.IsProfilePhotoActive == true;
        dto.photoUrl = String.isNotBlank(currentUser.FullPhotoUrl)
            ? currentUser.FullPhotoUrl
            : currentUser.SmallPhotoUrl;
    }

    private without sharing class SelfProfileReader {
        public List<Responsable_c__c> findResponsablesByUserId(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Name, Academic_Year__c, Academic_Year__r.Name, Department__c, Department__r.Name, Type_responsable__c ' +
                'FROM Responsable_c__c ' +
                'WHERE User__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 2',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Enseignant__c> findTeachersByUserId(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Prenom__c, Nom__c, Email__c, Grade__c, Date_Recrutement__c ' +
                'FROM Enseignant__c ' +
                'WHERE Utilisateur_Salesforce__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 2',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Teacher_Department__c> findTeacherDepartments(Id teacherId) {
            return Database.queryWithBinds(
                'SELECT Id, Department__c, Department__r.Name ' +
                'FROM Teacher_Department__c ' +
                'WHERE Enseignant__c = :teacherId AND Department__c != null ' +
                'ORDER BY Department__r.Name ASC',
                new Map<String, Object>{ 'teacherId' => teacherId },
                AccessLevel.SYSTEM_MODE
            );
        }
    }

    private static void loadResponsibleInfo(Id currentUserId, ResponsibleProfileDTO dto) {
        if (
            !Schema.sObjectType.Responsable_c__c.isAccessible() ||
            !Schema.sObjectType.Responsable_c__c.fields.User__c.isAccessible()
        ) {
            dto.isResponsible = false;
            dto.userRole = 'Teacher';
            return;
        }

        List<Responsable_c__c> raw = new SelfProfileReader().findResponsablesByUserId(currentUserId);
        SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, raw);
        List<Responsable_c__c> responsables = (List<Responsable_c__c>) decision.getRecords();

        if (responsables.isEmpty()) {
            dto.isResponsible = false;
            dto.userRole = 'Teacher';
            return;
        }

        dto.isResponsible = true;
        dto.userRole = 'Teacher · Responsible';

        if (responsables.size() > 1) {
            dto.hasMultipleResponsibleRecords = true;
            dto.warnings.add(
                'Multiple Responsible records are linked to your account. Displaying the most recent assignment.'
            );
        }

        Responsable_c__c resp = responsables[0];
        Academic_Year__c ay = (Academic_Year__c) resp.getSObject('Academic_Year__r');
        if (ay != null && ay.isSet('Name')) {
            dto.academicYear = ay.Name;
        }
        Department__c respDept = (Department__c) resp.getSObject('Department__r');
        if (respDept != null && respDept.isSet('Name') && String.isNotBlank(respDept.Name)) {
            dto.departments.add(respDept.Name);
            dto.hasDepartments = true;
        }
    }

    private static void loadTeacherAndDepartments(Id currentUserId, ResponsibleProfileDTO dto) {
        if (
            !Schema.sObjectType.Enseignant__c.isAccessible() ||
            !Schema.sObjectType.Enseignant__c.fields.Utilisateur_Salesforce__c.isAccessible()
        ) {
            dto.warnings.add('You do not have access to Teacher records.');
            return;
        }

        List<Enseignant__c> raw = new SelfProfileReader().findTeachersByUserId(currentUserId);
        SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, raw);
        List<Enseignant__c> teachers = (List<Enseignant__c>) decision.getRecords();

        if (teachers.isEmpty()) {
            dto.hasTeacherRecord = false;
            dto.warnings.add(
                'No Teacher record is linked to your user account. Professional details are unavailable.'
            );
            return;
        }

        dto.hasTeacherRecord = true;

        if (teachers.size() > 1) {
            dto.hasMultipleTeacherRecords = true;
            dto.warnings.add(
                'Multiple Teacher records are linked to your account. Displaying the most recent record.'
            );
        }

        Enseignant__c teacher = teachers[0];
        dto.grade = teacher.isSet('Grade__c') ? teacher.Grade__c : null;
        dto.recruitmentDate = teacher.isSet('Date_Recrutement__c') ? teacher.Date_Recrutement__c : null;

        if (String.isBlank(dto.firstName) && teacher.isSet('Prenom__c') && String.isNotBlank(teacher.Prenom__c)) {
            dto.firstName = teacher.Prenom__c;
        }
        if (String.isBlank(dto.lastName) && teacher.isSet('Nom__c') && String.isNotBlank(teacher.Nom__c)) {
            dto.lastName = teacher.Nom__c;
        }
        if (String.isBlank(dto.fullName) && (String.isNotBlank(dto.firstName) || String.isNotBlank(dto.lastName))) {
            dto.fullName = ((dto.firstName != null ? dto.firstName : '') +
                ' ' +
                (dto.lastName != null ? dto.lastName : ''))
                .trim();
        }
        if (String.isBlank(dto.email) && teacher.isSet('Email__c') && String.isNotBlank(teacher.Email__c)) {
            dto.email = teacher.Email__c;
        }

        loadDepartments(teacher.Id, dto);
    }

    private static void loadDepartments(Id teacherId, ResponsibleProfileDTO dto) {
        if (
            !Schema.sObjectType.Teacher_Department__c.isAccessible() ||
            !Schema.sObjectType.Department__c.isAccessible()
        ) {
            dto.warnings.add('You do not have access to Department records.');
            return;
        }

        List<Teacher_Department__c> rawDepts = new SelfProfileReader().findTeacherDepartments(teacherId);
        SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, rawDepts);
        List<Teacher_Department__c> teacherDepts = (List<Teacher_Department__c>) decision.getRecords();

        Set<String> uniqueDepartments = new Set<String>(dto.departments);
        for (Teacher_Department__c td : teacherDepts) {
            Department__c dept = (Department__c) td.getSObject('Department__r');
            if (dept != null && dept.isSet('Name') && String.isNotBlank(dept.Name)) {
                uniqueDepartments.add(dept.Name);
            }
        }

        dto.departments = new List<String>(uniqueDepartments);
        dto.departments.sort();
        dto.hasDepartments = !dto.departments.isEmpty();

        if (!dto.hasDepartments) {
            dto.warnings.add('No department is currently assigned to your Teacher profile.');
        }
    }
}