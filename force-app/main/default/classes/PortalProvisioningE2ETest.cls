@IsTest
private class PortalProvisioningE2ETest {
    private static User createMinimalUser(String profileName, String prefix) {
        Profile p = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        String uniq = prefix + String.valueOf(Datetime.now().getTime()) + String.valueOf(Math.abs(Crypto.getRandomInteger())).left(4);
        User u = new User(
            FirstName = prefix,
            LastName = 'E2E',
            Alias = prefix.left(4) + '1',
            Email = uniq + '@university.edu',
            Username = uniq + '@university.edu.pfe',
            TimeZoneSidKey = 'Europe/Paris',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = p.Id
        );
        insert u;
        return u;
    }

    private static void ensurePsgCalculated(String devName) {
        PermissionSetGroup psg = [
            SELECT Id, Status
            FROM PermissionSetGroup
            WHERE DeveloperName = :devName
            LIMIT 1
        ];
        if (psg.Status != 'Updated') {
            Test.calculatePermissionSetGroup(psg.Id);
        }
    }

    @IsTest
    static void testEndToEnd_NewStudentUser() {
        ensurePsgCalculated(PortalProvisioningService.PSG_STUDENT);
        User studentUser;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            studentUser = createMinimalUser('responsablePFE', 'stu');
        }

        Test.startTest();
        Etudiant__c etu = new Etudiant__c(
            Prenom__c = 'Sara',
            Nom__c = 'Bennani',
            Email__c = 'sara.bennani@university.edu',
            Matricule__c = 'ETU-E2E-01',
            Type_Etudiant__c = 'Master',
            Moyenne_M1__c = 15.2,
            Utilisateur_Salesforce__c = studentUser.Id
        );
        insert etu;
        Test.stopTest();

        Etudiant__c savedEtu = [SELECT Id, OwnerId FROM Etudiant__c WHERE Id = :etu.Id];
        System.assertEquals(studentUser.Id, savedEtu.OwnerId, 'Student trigger must set OwnerId.');

        Integer psgCount = [
            SELECT COUNT()
            FROM PermissionSetAssignment
            WHERE AssigneeId = :studentUser.Id
              AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_STUDENT
        ];
        System.assertEquals(1, psgCount, 'PFE_Student PSG must be auto-assigned.');

        System.runAs(studentUser) {
            PortalContextController.PortalUserContextDTO ctx = PortalContextController.getPortalUserContext();
            System.assertEquals('student', ctx.role);
            System.assertEquals(true, ctx.isStudent);

            StudentProfileController.StudentProfileDTO prof = StudentProfileController.getStudentProfile();
            System.assertEquals(true, prof.hasStudentRecord);

            StudentPortalController.StudentDashboardDTO dash = StudentPortalController.getStudentDashboardData();
            System.assertNotEquals(null, dash);

            StudentPortalController.StudentPfeDTO pfe = StudentPortalController.getStudentPfeData();
            System.assertNotEquals(null, pfe);

            PortalNotificationController.NotificationsResultDTO notifs = PortalNotificationController.getMyNotifications();
            System.assertNotEquals(null, notifs);
            PortalNotificationController.markAllAsRead();
        }
    }

    @IsTest
    static void testEndToEnd_NewTeacherUser() {
        ensurePsgCalculated(PortalProvisioningService.PSG_TEACHER);
        User teacherUser;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            teacherUser = createMinimalUser('responsablePFE', 'tch');
        }

        Test.startTest();
        Enseignant__c ens = new Enseignant__c(
            Nom__c = 'Alami',
            Prenom__c = 'Karim',
            Matricule__c = 'TCH-E2E-01',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-4),
            Utilisateur_Salesforce__c = teacherUser.Id
        );
        insert ens;
        Test.stopTest();

        Enseignant__c savedEns = [SELECT Id, OwnerId FROM Enseignant__c WHERE Id = :ens.Id];
        System.assertEquals(teacherUser.Id, savedEns.OwnerId, 'Teacher trigger must set OwnerId.');

        Integer psgCount = [
            SELECT COUNT()
            FROM PermissionSetAssignment
            WHERE AssigneeId = :teacherUser.Id
              AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_TEACHER
        ];
        System.assertEquals(1, psgCount, 'PFE_Teacher PSG must be auto-assigned.');

        System.runAs(teacherUser) {
            PortalContextController.PortalUserContextDTO ctx = PortalContextController.getPortalUserContext();
            System.assertEquals('teacher', ctx.role);
            System.assertEquals(true, ctx.hasTeacherRecord);

            ResponsibleProfileController.ResponsibleProfileDTO prof = ResponsibleProfileController.getResponsibleProfile();
            System.assertEquals(true, prof.hasTeacherRecord);

            TeacherDashboardController.TeacherDashboardDTO dash = TeacherDashboardController.getTeacherDashboardData();
            System.assertNotEquals(null, dash);

            TeacherPortalController.MyProposalsDTO props = TeacherPortalController.getMyProposals();
            System.assertNotEquals(null, props);

            TeacherPortalController.SupervisedProjectsDTO projs = TeacherPortalController.getSupervisedProjects();
            System.assertNotEquals(null, projs);

            PortalNotificationController.NotificationsResultDTO notifs = PortalNotificationController.getMyNotifications();
            System.assertNotEquals(null, notifs);

            Sujet_PFE__c s = new Sujet_PFE__c(
                Name = 'Teacher E2E Subject',
                Description__c = 'Desc',
                Objectifs_du_sujet__c = 'Obj',
                Specialite__c = 'GL',
                Technologies_utilisees__c = 'Apex',
                Date_de_proposition__c = Date.today(),
                Statut__c = 'Disponible',
                Type_de_proposition__c = 'Enseignant',
                Encadrant__c = ens.Id
            );
            Database.insert(s, AccessLevel.USER_MODE);
            Flow.Interview flowInterview = Flow.Interview.createInterview(
                'Proposition_Sujet_PFE_Enseignant',
                new Map<String, Object>()
            );
            System.assertNotEquals(null, flowInterview);
        }
    }

    @IsTest
    static void testEndToEnd_NewResponsableUser() {
        ensurePsgCalculated(PortalProvisioningService.PSG_RESPONSABLE);
        User respUser;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            respUser = createMinimalUser('responsablePFE', 'rsp');
        }

        Academic_Year__c ay = new Academic_Year__c(
            Name = '2026/2027',
            Start_Date__c = Date.newInstance(2026, 9, 1),
            End_Date__c = Date.newInstance(2027, 6, 30),
            Status__c = 'Active'
        );
        insert ay;
        Sp_cialit__c spec = new Sp_cialit__c(Name = 'GL');
        insert spec;
        Etudiant__c etu = new Etudiant__c(
            Prenom__c = 'Yassine',
            Nom__c = 'Idrissi',
            Email__c = 'yassine.idrissi@university.edu',
            Matricule__c = 'ETU-E2E-02',
            Type_Etudiant__c = 'Master',
            Moyenne_M1__c = 14.0
        );
        insert etu;

        Test.startTest();
        Enseignant__c ens = new Enseignant__c(
            Nom__c = 'Mansouri',
            Prenom__c = 'Nadia',
            Matricule__c = 'TCH-E2E-02',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-6),
            Utilisateur_Salesforce__c = respUser.Id
        );
        insert ens;

        Responsable_c__c resp = new Responsable_c__c(
            Name = 'Resp Nadia',
            User__c = respUser.Id,
            Academic_Year__c = ay.Id,
            Type_responsable__c = 'INGENIEUR'
        );
        insert resp;
        Test.stopTest();

        Integer psgCount = [
            SELECT COUNT()
            FROM PermissionSetAssignment
            WHERE AssigneeId = :respUser.Id
              AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_RESPONSABLE
        ];
        System.assertEquals(1, psgCount, 'PFE_Responsable PSG must be auto-assigned.');

        proposition_sujet__c prop = new proposition_sujet__c(
            Name = 'E2E Student Proposal',
            Description__c = 'Desc',
            Technologies__c = 'LWC',
            Specialite__c = spec.Id,
            Enseignant__c = ens.Id,
            Etudiant_Propose__c = etu.Id,
            Encadrant_Souhaite__c = ens.Id,
            Decision_Enseignant__c = 'En attente',
            Type_Sujets__c = 'classique',
            Type_Sujet__c = 'En attente',
            Decision_Responsable__c = 'En attente',
            Nombre_Max_Etudiants__c = 2,
            Date_Proposition__c = Date.today()
        );
        insert prop;

        System.runAs(respUser) {
            PortalContextController.PortalUserContextDTO ctx = PortalContextController.getPortalUserContext();
            System.assertEquals('responsible', ctx.role);
            System.assertEquals(true, ctx.isResponsible);
            System.assertEquals(true, ctx.hasTeacherRecord);

            ResponsibleProfileController.ResponsibleProfileDTO prof = ResponsibleProfileController.getResponsibleProfile();
            System.assertEquals(true, prof.isResponsible);
            System.assertEquals(true, prof.hasTeacherRecord);

            TeacherDashboardController.TeacherDashboardDTO tDash = TeacherDashboardController.getTeacherDashboardData();
            System.assertNotEquals(null, tDash);

            TeacherPortalController.MyProposalsDTO myProps = TeacherPortalController.getMyProposals();
            System.assertNotEquals(null, myProps);

            TeacherPortalController.SupervisedProjectsDTO projs = TeacherPortalController.getSupervisedProjects();
            System.assertNotEquals(null, projs);

            ResponsiblePortalController.ResponsibleDashboardDTO rDash = ResponsiblePortalController.getResponsibleDashboardData();
            System.assertNotEquals(null, rDash);

            ResponsiblePortalController.ProposalsPageDTO cat = ResponsiblePortalController.getProposalsAndCatalogue();
            System.assertEquals(1, cat.proposals.size());

            ResponsiblePortalController.submitProposalDecision(prop.Id, 'Acceptée', 'Approved in E2E');

            PortalNotificationController.NotificationsResultDTO notifs = PortalNotificationController.getMyNotifications();
            System.assertNotEquals(null, notifs);

            Sujet_PFE__c s = new Sujet_PFE__c(
                Name = 'Responsable E2E Subject',
                Description__c = 'Desc',
                Objectifs_du_sujet__c = 'Obj',
                Specialite__c = 'GL',
                Technologies_utilisees__c = 'Apex',
                Date_de_proposition__c = Date.today(),
                Statut__c = 'Disponible',
                Type_de_proposition__c = 'Enseignant',
                Encadrant__c = ens.Id
            );
            Database.insert(s, AccessLevel.USER_MODE);
            Flow.Interview flowInterview = Flow.Interview.createInterview(
                'Proposition_Sujet_PFE_Enseignant',
                new Map<String, Object>()
            );
            System.assertNotEquals(null, flowInterview);
        }
    }
}
