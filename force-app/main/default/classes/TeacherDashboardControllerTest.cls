@IsTest
private class TeacherDashboardControllerTest {
    private static User createUser(String suffix, Id profileId) {
        String token = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Yacine',
            LastName = 'Teacher' + suffix,
            Email = 'yacine.' + token + '@university.edu',
            Username = 'yacine.' + token + '@university.edu.test',
            Alias = ('ytch' + suffix).left(8),
            TimeZoneSidKey = 'Europe/Paris',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = profileId
        );
        insert u;
        return u;
    }

    private static void grantTestReadAccess(Id userId) {
        PermissionSet ps = new PermissionSet(
            Name = 'TD_Test_Access_' + String.valueOf(DateTime.now().getTime()),
            Label = 'Teacher Dashboard Test Access'
        );
        insert ps;

        List<ObjectPermissions> objPerms = new List<ObjectPermissions>{
            new ObjectPermissions(
                ParentId = ps.Id,
                SobjectType = 'Enseignant__c',
                PermissionsRead = true
            ),
            new ObjectPermissions(
                ParentId = ps.Id,
                SobjectType = 'PFE__c',
                PermissionsRead = true
            ),
            new ObjectPermissions(
                ParentId = ps.Id,
                SobjectType = 'proposition_sujet__c',
                PermissionsRead = true
            ),
            new ObjectPermissions(
                ParentId = ps.Id,
                SobjectType = 'Notification__c',
                PermissionsRead = true
            ),
            new ObjectPermissions(
                ParentId = ps.Id,
                SobjectType = 'Groupe_PFE__c',
                PermissionsRead = true
            ),
            new ObjectPermissions(
                ParentId = ps.Id,
                SobjectType = 'Etudiant__c',
                PermissionsRead = true
            )
        };
        insert objPerms;

        List<String> fieldNames = new List<String>{
            'Enseignant__c.Utilisateur_Salesforce__c',
            'PFE__c.Encadrant__c',
            'PFE__c.Groupe__c',
            'PFE__c.Statut__c',
            'PFE__c.Sujet__c',
            'PFE__c.Date_Debut__c',
            'PFE__c.Date_Fin_Prevue__c',
            'Groupe_PFE__c.Name__c',
            'Groupe_PFE__c.Chef_equipe__c',
            'proposition_sujet__c.Enseignant__c',
            'proposition_sujet__c.Description__c',
            'proposition_sujet__c.Date_Proposition__c',
            'proposition_sujet__c.Commentaire_Decision__c',
            'Notification__c.Destinataire__c',
            'Notification__c.Titre__c',
            'Notification__c.Message__c',
            'Notification__c.Date_Notification__c',
            'Notification__c.Lu__c',
            'Notification__c.Type_Notification__c'
        };

        List<FieldPermissions> fieldPerms = new List<FieldPermissions>();
        for (String fullField : fieldNames) {
            String objType = fullField.substringBefore('.');
            fieldPerms.add(
                new FieldPermissions(
                    ParentId = ps.Id,
                    SobjectType = objType,
                    Field = fullField,
                    PermissionsRead = true
                )
            );
        }
        Database.insert(fieldPerms, false);

        insert new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = ps.Id);
    }

    private static Enseignant__c createTeacher(Id userId, String suffix) {
        Enseignant__c t = new Enseignant__c(
            Prenom__c = 'Yacine',
            Nom__c = 'Mansouri' + suffix,
            Matricule__c = 'TD-' + suffix,
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-3),
            Utilisateur_Salesforce__c = userId
        );
        Database.insert(t, AccessLevel.SYSTEM_MODE);
        return t;
    }

    @IsTest
    static void testGetTeacherDashboardData_FullDataAndProposalDistinction() {
        Profile stdProfile = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        User teacherAUser = createUser('A', stdProfile.Id);
        User teacherBUser = createUser('B', stdProfile.Id);

        System.runAs(new User(Id = UserInfo.getUserId())) {
            grantTestReadAccess(teacherAUser.Id);
        }

        Enseignant__c teacherA = createTeacher(teacherAUser.Id, '101');
        Enseignant__c teacherB = createTeacher(teacherBUser.Id, '102');

        Etudiant__c leader = new Etudiant__c(
            Nom__c = 'Khelifi',
            Prenom__c = 'Sara',
            Email__c = 'sara.khelifi@university.edu',
            Matricule__c = 'ETU-5001'
        );
        Database.insert(leader, AccessLevel.SYSTEM_MODE);

        Groupe_PFE__c grp = new Groupe_PFE__c(
            Name = 'Groupe Alpha',
            Chef_equipe__c = leader.Id
        );
        Database.insert(grp, AccessLevel.SYSTEM_MODE);

        Sp_cialit__c spec = new Sp_cialit__c(Name = 'Génie Logiciel');
        Database.insert(spec, AccessLevel.SYSTEM_MODE);

        proposition_sujet__c propByA = new proposition_sujet__c(
            Name = 'AI Anomaly Detection',
            Description__c = 'Deep learning for network traffic.',
            Date_Proposition__c = Date.today().addDays(-5),
            Type_Sujet__c = 'Accepté',
            Type_Sujets__c = 'classique',
            Decision_Enseignant__c = 'Acceptée',
            Decision_Responsable__c = 'Acceptée',
            Commentaire_Decision__c = 'Approved for this academic year.',
            Etudiant_Propose__c = leader.Id,
            Specialite__c = spec.Id,
            Enseignant__c = teacherA.Id,
            Encadrant_Souhaite__c = teacherA.Id
        );
        proposition_sujet__c propByB = new proposition_sujet__c(
            Name = 'Blockchain Supply Chain',
            Description__c = 'Submitted by Teacher B.',
            Date_Proposition__c = Date.today().addDays(-2),
            Type_Sujet__c = 'En attente',
            Type_Sujets__c = 'classique',
            Decision_Enseignant__c = 'En attente',
            Decision_Responsable__c = 'En attente',
            Etudiant_Propose__c = leader.Id,
            Specialite__c = spec.Id,
            Enseignant__c = teacherB.Id,
            Encadrant_Souhaite__c = teacherA.Id
        );
        Database.insert(new List<proposition_sujet__c>{ propByA, propByB }, AccessLevel.SYSTEM_MODE);

        PFE__c pfeActive = new PFE__c(
            Encadrant__c = teacherA.Id,
            Groupe__c = grp.Id,
            Sujet__c = propByA.Id,
            Statut__c = 'En cours',
            Date_Debut__c = Date.today().addDays(-30)
        );
        PFE__c pfeDone = new PFE__c(
            Encadrant__c = teacherA.Id,
            Groupe__c = grp.Id,
            Sujet__c = propByA.Id,
            Statut__c = 'Terminé',
            Date_Debut__c = Date.today().addDays(-200)
        );
        PFE__c pfeOther = new PFE__c(
            Encadrant__c = teacherB.Id,
            Groupe__c = grp.Id,
            Sujet__c = propByB.Id,
            Statut__c = 'En cours'
        );
        Database.insert(new List<PFE__c>{ pfeActive, pfeDone, pfeOther }, AccessLevel.SYSTEM_MODE);

        Database.insert(
            new List<Notification__c>{
                new Notification__c(
                    Destinataire__c = teacherAUser.Id,
                    Titre__c = 'Subject Accepted',
                    Message__c = 'Your subject has been approved.',
                    Date_Notification__c = Datetime.now().addHours(-1),
                    Lu__c = false,
                    Type_Notification__c = 'Sujet'
                ),
                new Notification__c(
                    Destinataire__c = teacherAUser.Id,
                    Titre__c = 'New Group Assigned',
                    Message__c = 'Groupe Alpha was assigned to you.',
                    Date_Notification__c = Datetime.now().addDays(-1),
                    Lu__c = true,
                    Type_Notification__c = 'Encadrement'
                ),
                new Notification__c(
                    Destinataire__c = teacherBUser.Id,
                    Titre__c = 'Other User Notification',
                    Message__c = 'Should not appear for Teacher A.',
                    Date_Notification__c = Datetime.now(),
                    Lu__c = false,
                    Type_Notification__c = 'Autre'
                )
            },
            AccessLevel.SYSTEM_MODE
        );

        Test.startTest();
        TeacherDashboardController.TeacherDashboardDTO dto;
        System.runAs(teacherAUser) {
            dto = TeacherDashboardController.getTeacherDashboardData();
        }
        Test.stopTest();

        System.assertEquals(true, dto.hasTeacherRecord);
        System.assertEquals('Yacine Mansouri101', dto.teacherName);
        System.assertEquals('MCA', dto.academicGrade);

        System.assertEquals(2, dto.supervisedProjectsCount, 'Should count only Teacher A projects');
        System.assertEquals(1, dto.activeProjectsCount, 'Should count only En cours projects');
        System.assertEquals(
            1,
            dto.proposedSubjectsCount,
            'Should count only proposals where Enseignant__c = Teacher A'
        );
        System.assertEquals(
            1,
            dto.unreadNotificationsCount,
            'Should count only unread notifications for Teacher A'
        );

        System.assertEquals(2, dto.recentProjects.size());
        System.assertEquals('AI Anomaly Detection', dto.recentProjects[0].title);
        System.assertEquals('Sara Khelifi', dto.recentProjects[0].teamLeaderName);

        System.assertEquals(1, dto.recentProposals.size());
        System.assertEquals('AI Anomaly Detection', dto.recentProposals[0].title);
        System.assertEquals('Acceptée', dto.recentProposals[0].reviewStatus);

        System.assertEquals(2, dto.recentNotifications.size());
        System.assertEquals('Subject Accepted', dto.recentNotifications[0].title);
        System.assertEquals(false, dto.recentNotifications[0].isRead);
    }

    @IsTest
    static void testGetTeacherDashboardData_MissingTeacherHandledGracefully() {
        Profile stdProfile = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        User plainUser = createUser('C', stdProfile.Id);

        Test.startTest();
        TeacherDashboardController.TeacherDashboardDTO dto;
        System.runAs(plainUser) {
            dto = TeacherDashboardController.getTeacherDashboardData();
        }
        Test.stopTest();

        System.assertEquals(false, dto.hasTeacherRecord);
        System.assertEquals(0, dto.supervisedProjectsCount);
        System.assertEquals(0, dto.proposedSubjectsCount);
        System.assertEquals(0, dto.activeProjectsCount);
        System.assertEquals(0, dto.unreadNotificationsCount);
        System.assert(dto.warnings.size() >= 1);
    }
}
