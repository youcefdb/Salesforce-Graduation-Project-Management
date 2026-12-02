@IsTest
private class StudentProfileControllerTest {
    private static User createUser(String suffix, Id profileId) {
        String token = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Lina',
            LastName = 'Student' + suffix,
            Email = 'student.' + token + '@university.edu',
            Username = 'student.' + token + '@university.edu.test',
            Alias = ('stu' + suffix).left(8),
            TimeZoneSidKey = 'Europe/Paris',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = profileId
        );
        insert u;
        return u;
    }

    @IsTest
    static void testGetStudentProfile_MasterStudent() {
        Id adminProfileId = UserInfo.getProfileId();
        User studentUser = createUser('M1', adminProfileId);

        Database.insert(
            new Etudiant__c(
                Prenom__c = 'Lina',
                Nom__c = 'Haddad',
                Email__c = 'lina.haddad@university.edu',
                Matricule__c = 'ETU-8001',
                Type_Etudiant__c = 'Master',
                Specialite__c = 'Artificial Intelligence',
                Moyenne_M1__c = 15.75,
                Utilisateur_Salesforce__c = studentUser.Id
            ),
            AccessLevel.SYSTEM_MODE
        );

        Test.startTest();
        StudentProfileController.StudentProfileDTO dto;
        System.runAs(studentUser) {
            dto = StudentProfileController.getStudentProfile();
        }
        Test.stopTest();

        System.assertEquals(true, dto.hasStudentRecord);
        System.assertEquals('Lina Haddad', dto.fullName);
        System.assertEquals('ETU-8001', dto.matricule);
        System.assertEquals('Master', dto.studentType);
        System.assertEquals('Artificial Intelligence', dto.specialty);
        System.assertEquals(15.75, dto.moyenneM1);
    }

    @IsTest
    static void testGetStudentProfile_MissingStudentRecord() {
        Profile stdProfile = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        User plainUser = createUser('M2', stdProfile.Id);

        Test.startTest();
        StudentProfileController.StudentProfileDTO dto;
        System.runAs(plainUser) {
            dto = StudentProfileController.getStudentProfile();
        }
        Test.stopTest();

        System.assertEquals(false, dto.hasStudentRecord);
        System.assert(dto.warnings.size() >= 1);
    }
}
