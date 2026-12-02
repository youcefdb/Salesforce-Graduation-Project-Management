public with sharing class StudentProfileController {
    public class StudentProfileDTO {
        @AuraEnabled public Id userId;
        @AuraEnabled public String firstName;
        @AuraEnabled public String lastName;
        @AuraEnabled public String fullName;
        @AuraEnabled public String email;
        @AuraEnabled public String phone;
        @AuraEnabled public String photoUrl;
        @AuraEnabled public Boolean hasCustomPhoto;

        @AuraEnabled public Boolean hasStudentRecord;
        @AuraEnabled public String matricule;
        @AuraEnabled public String studentType;
        @AuraEnabled public String specialty;
        @AuraEnabled public Decimal moyenneGenerale;
        @AuraEnabled public Decimal moyenneM1;
        @AuraEnabled public Decimal moyenne3emeAnnee;
        @AuraEnabled public Decimal moyenne4emeAnnee;
        @AuraEnabled public List<String> warnings;

        public StudentProfileDTO() {
            this.hasCustomPhoto = false;
            this.hasStudentRecord = false;
            this.warnings = new List<String>();
        }
    }

    @AuraEnabled(cacheable=true)
    public static StudentProfileDTO getStudentProfile() {
        Id currentUserId = UserInfo.getUserId();
        StudentProfileDTO dto = new StudentProfileDTO();
        dto.userId = currentUserId;

        try {
            loadUserInfo(currentUserId, dto);
            loadStudentInfo(currentUserId, dto);
        } catch (Exception ex) {
            throw new AuraHandledException(
                'Unable to load student profile information at this time.'
            );
        }

        return dto;
    }

    private static void loadUserInfo(Id currentUserId, StudentProfileDTO dto) {
        if (!Schema.sObjectType.User.isAccessible()) {
            throw new AuraHandledException('Insufficient permissions to access User information.');
        }

        try {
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
            if (!users.isEmpty()) {
                User u = users[0];
                dto.firstName = u.FirstName;
                dto.lastName = u.LastName;
                dto.fullName = u.Name;
                dto.email = u.Email;
                dto.phone = u.Phone;
                dto.hasCustomPhoto = u.IsProfilePhotoActive == true;
                dto.photoUrl = String.isNotBlank(u.FullPhotoUrl)
                    ? u.FullPhotoUrl
                    : u.SmallPhotoUrl;
            }
        } catch (System.QueryException qe) {
            List<User> fallback = [
                SELECT Id, FirstName, LastName, Name, Email, SmallPhotoUrl
                FROM User
                WHERE Id = :currentUserId
                LIMIT 1
            ];
            if (!fallback.isEmpty()) {
                User u = fallback[0];
                dto.firstName = u.FirstName;
                dto.lastName = u.LastName;
                dto.fullName = u.Name;
                dto.email = u.Email;
                dto.photoUrl = u.SmallPhotoUrl;
            }
        }
    }

    private without sharing class SelfStudentReader {
        public List<Etudiant__c> findByUserId(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Prenom__c, Nom__c, Email__c, Matricule__c, ' +
                'Type_Etudiant__c, Specialite__c, Moyenne_Generale__c, ' +
                'Moyenne_M1__c, Moyenne_3eme_Annee__c, Moyenne_4eme_Annee__c ' +
                'FROM Etudiant__c ' +
                'WHERE Utilisateur_Salesforce__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 1',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }
    }

    private static void loadStudentInfo(Id currentUserId, StudentProfileDTO dto) {
        if (
            !Schema.sObjectType.Etudiant__c.isAccessible() ||
            !Schema.sObjectType.Etudiant__c.fields.Utilisateur_Salesforce__c.isAccessible()
        ) {
            dto.warnings.add('You do not have access to Student records.');
            return;
        }

        List<Etudiant__c> rawStudents = new SelfStudentReader().findByUserId(currentUserId);

        SObjectAccessDecision decision = Security.stripInaccessible(
            AccessType.READABLE,
            rawStudents
        );
        List<Etudiant__c> students = (List<Etudiant__c>) decision.getRecords();

        if (students.isEmpty()) {
            dto.hasStudentRecord = false;
            dto.warnings.add(
                'No Student record is linked to your user account. Please contact the administration.'
            );
            return;
        }

        Etudiant__c s = students[0];
        dto.hasStudentRecord = true;
        dto.matricule = s.isSet('Matricule__c') ? s.Matricule__c : null;
        dto.studentType = s.isSet('Type_Etudiant__c') ? s.Type_Etudiant__c : null;
        dto.specialty = s.isSet('Specialite__c') ? s.Specialite__c : null;
        dto.moyenneGenerale = s.isSet('Moyenne_Generale__c') ? s.Moyenne_Generale__c : null;
        dto.moyenneM1 = s.isSet('Moyenne_M1__c') ? s.Moyenne_M1__c : null;
        dto.moyenne3emeAnnee = s.isSet('Moyenne_3eme_Annee__c') ? s.Moyenne_3eme_Annee__c : null;
        dto.moyenne4emeAnnee = s.isSet('Moyenne_4eme_Annee__c') ? s.Moyenne_4eme_Annee__c : null;

        if (s.isSet('Prenom__c') && String.isNotBlank(s.Prenom__c)) {
            dto.firstName = s.Prenom__c;
        }
        if (s.isSet('Nom__c') && String.isNotBlank(s.Nom__c)) {
            dto.lastName = s.Nom__c;
        }
        if (String.isNotBlank(dto.firstName) || String.isNotBlank(dto.lastName)) {
            dto.fullName = ((dto.firstName != null ? dto.firstName : '') +
                ' ' +
                (dto.lastName != null ? dto.lastName : ''))
                .trim();
        }
        if (s.isSet('Email__c') && String.isNotBlank(s.Email__c)) {
            dto.email = s.Email__c;
        }
    }
}
