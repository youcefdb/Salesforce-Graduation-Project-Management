@IsTest
private class PortalContextControllerTest {
    private static User createUser(String suffix) {
        Profile standardProfile = [
            SELECT Id
            FROM Profile
            WHERE UserType = 'Standard'
            LIMIT 1
        ];
        String token = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Karim',
            LastName = 'Teacher' + suffix,
            Email = 'teacher.' + token + '@university.edu',
            Username = 'teacher.' + token + '@university.edu.test',
            Alias = ('tch' + suffix).left(8),
            TimeZoneSidKey = 'Europe/Paris',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = standardProfile.Id
        );
        insert u;
        return u;
    }

    @IsTest
    static void testGetPortalUserContext_WithTeacherRecord() {
        User teacherUser = createUser('1');
        insert new Enseignant__c(
            Nom__c = 'Benali',
            Prenom__c = 'Karim',
            Matricule__c = 'TCH-9001',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-4),
            Utilisateur_Salesforce__c = teacherUser.Id
        );

        Test.startTest();
        PortalContextController.PortalUserContextDTO ctx;
        System.runAs(teacherUser) {
            ctx = PortalContextController.getPortalUserContext();
        }
        Test.stopTest();

        System.assertEquals(true, ctx.hasTeacherRecord);
        System.assertEquals('Karim Benali', ctx.displayName);
        System.assertEquals('Professeur', ctx.academicGrade);
        System.assertEquals('teacher', ctx.role);
        System.assertEquals('Teacher', ctx.roleLabel);
    }

    @IsTest
    static void testGetPortalUserContext_WithoutTeacherRecord() {
        User plainUser = createUser('2');

        Test.startTest();
        PortalContextController.PortalUserContextDTO ctx;
        System.runAs(plainUser) {
            ctx = PortalContextController.getPortalUserContext();
        }
        Test.stopTest();

        System.assertEquals(false, ctx.hasTeacherRecord);
        System.assertEquals(null, ctx.displayName);
        System.assertEquals('teacher', ctx.role);
    }
}
