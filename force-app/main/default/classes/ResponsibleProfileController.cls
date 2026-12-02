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

    private static void loadResponsibleInfo(Id currentUserId, ResponsibleProfileDTO dto) {
        if (!Schema.sObjectType.Responsable_c__c.isAccessible()) {
            dto.warnings.add('You do not have access to Responsible records.');
            return;
        }

        List<Responsable_c__c> responsables = [
            SELECT Id, Name, Academic_Year__c, Academic_Year__r.Name
            FROM Responsable_c__c
            WHERE User__c = :currentUserId
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 2
        ];

        if (responsables.isEmpty()) {
            dto.isResponsible = false;
            dto.userRole = null;
            dto.warnings.add(
                'No Responsible record is linked to your user account. Please contact the administration.'
            );
            return;
        }

        dto.isResponsible = true;
        dto.userRole = 'Responsible';

        if (responsables.size() > 1) {
            dto.hasMultipleResponsibleRecords = true;
            dto.warnings.add(
                'Multiple Responsible records are linked to your account. Displaying the most recent assignment.'
            );
        }

        Responsable_c__c resp = responsables[0];
        if (resp.Academic_Year__r != null) {
            dto.academicYear = resp.Academic_Year__r.Name;
        }
    }

    private static void loadTeacherAndDepartments(Id currentUserId, ResponsibleProfileDTO dto) {
        if (!Schema.sObjectType.Enseignant__c.isAccessible()) {
            dto.warnings.add('You do not have access to Teacher records.');
            return;
        }

        List<Enseignant__c> teachers = [
            SELECT Id, Grade__c, Date_Recrutement__c
            FROM Enseignant__c
            WHERE Utilisateur_Salesforce__c = :currentUserId
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 2
        ];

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
        dto.grade = teacher.Grade__c;
        dto.recruitmentDate = teacher.Date_Recrutement__c;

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

        List<Teacher_Department__c> teacherDepts = [
            SELECT Id, Department__c, Department__r.Name
            FROM Teacher_Department__c
            WHERE Enseignant__c = :teacherId AND Department__c != null
            WITH USER_MODE
            ORDER BY Department__r.Name ASC
        ];

        Set<String> uniqueDepartments = new Set<String>();
        for (Teacher_Department__c td : teacherDepts) {
            if (td.Department__r != null && String.isNotBlank(td.Department__r.Name)) {
                uniqueDepartments.add(td.Department__r.Name);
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
