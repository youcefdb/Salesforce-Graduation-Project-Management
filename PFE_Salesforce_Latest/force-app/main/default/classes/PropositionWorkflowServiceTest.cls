@IsTest
private class PropositionWorkflowServiceTest {
    private static User createUser(String suffix) {
        String token = String.valueOf(DateTime.now().getTime()) + suffix + String.valueOf(Math.abs(Crypto.getRandomInteger()));
        User u = new User(
            FirstName = 'Test',
            LastName = 'User' + suffix,
            Email = 'user.' + token.left(20) + '@university.edu',
            Username = 'user.' + token.left(20) + '@university.edu.test',
            Alias = ('u' + suffix).left(8),
            TimeZoneSidKey = 'Europe/Paris',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = UserInfo.getProfileId()
        );
        insert u;
        return u;
    }

    private static Phase_PFE__c createOpenPhase() {
        Phase_PFE__c phase = new Phase_PFE__c(
            Name = 'Phase Propositions 2026',
            Type_Phase__c = 'Proposition_des_sujets',
            Statut__c = 'Ouverte',
            Date_Debut__c = Date.today().addDays(-1),
            Date_Fin__c = Date.today().addDays(10)
        );
        insert phase;
        return phase;
    }

    private static Map<String, SObject> setupActors() {
        User studentUser = createUser('S1');
        User otherStudentUser = createUser('S2');
        User teacherUser1 = createUser('T1');
        User teacherUser2 = createUser('T2');
        User respLmdUser = createUser('RL');
        User respIngUser = createUser('RI');

        Academic_Year__c ay = new Academic_Year__c(
            Name = '2026-2027',
            Start_Date__c = Date.newInstance(2026, 9, 1),
            End_Date__c = Date.newInstance(2027, 6, 30),
            Status__c = 'Active'
        );
        insert ay;

        Etudiant__c masterStudent = new Etudiant__c(
            Prenom__c = 'Amine',
            Nom__c = 'Mansouri',
            Email__c = 'amine.mansouri@university.edu',
            Matricule__c = 'ETU-9101',
            Type_Etudiant__c = 'Master',
            Specialite__c = 'Software Engineering',
            Moyenne_M1__c = 15.0,
            Utilisateur_Salesforce__c = studentUser.Id
        );
        Etudiant__c ingStudent = new Etudiant__c(
            Prenom__c = 'Lina',
            Nom__c = 'Boudiaf',
            Email__c = 'lina.boudiaf@university.edu',
            Matricule__c = 'ETU-9102',
            Type_Etudiant__c = 'Ingenieur',
            Specialite__c = 'Networks',
            Moyenne_3eme_Annee__c = 15.0,
            Moyenne_4eme_Annee__c = 15.5,
            Utilisateur_Salesforce__c = otherStudentUser.Id
        );
        insert new List<Etudiant__c>{ masterStudent, ingStudent };

        Enseignant__c teacher1 = new Enseignant__c(
            Prenom__c = 'Karim',
            Nom__c = 'Ziani',
            Email__c = 'karim.ziani@university.edu',
            Matricule__c = 'TCH-9101',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-4),
            Utilisateur_Salesforce__c = teacherUser1.Id
        );
        Enseignant__c teacher2 = new Enseignant__c(
            Prenom__c = 'Nadia',
            Nom__c = 'Khelifi',
            Email__c = 'nadia.khelifi@university.edu',
            Matricule__c = 'TCH-9102',
            Grade__c = 'MCB',
            Date_Recrutement__c = Date.today().addYears(-2),
            Utilisateur_Salesforce__c = teacherUser2.Id
        );
        Enseignant__c respLmdTeacher = new Enseignant__c(
            Prenom__c = 'Meriem',
            Nom__c = 'Bey',
            Email__c = 'meriem.bey@university.edu',
            Matricule__c = 'TCH-9103',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-6),
            Utilisateur_Salesforce__c = respLmdUser.Id
        );
        Enseignant__c respIngTeacher = new Enseignant__c(
            Prenom__c = 'Sofiane',
            Nom__c = 'Haddad',
            Email__c = 'sofiane.haddad@university.edu',
            Matricule__c = 'TCH-9104',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-6),
            Utilisateur_Salesforce__c = respIngUser.Id
        );
        insert new List<Enseignant__c>{ teacher1, teacher2, respLmdTeacher, respIngTeacher };

        insert new List<Responsable_c__c>{
            new Responsable_c__c(
                Name = 'Resp LMD',
                User__c = respLmdUser.Id,
                Academic_Year__c = ay.Id,
                Type_responsable__c = 'LMD'
            ),
            new Responsable_c__c(
                Name = 'Resp ING',
                User__c = respIngUser.Id,
                Academic_Year__c = ay.Id,
                Type_responsable__c = 'INGENIEUR'
            )
        };

        Sp_cialit__c spec = new Sp_cialit__c(Name = 'Software Engineering');
        Sp_cialit__c netSpec = new Sp_cialit__c(Name = 'Networks');
        insert new List<Sp_cialit__c>{ spec, netSpec };

        return new Map<String, SObject>{
            'studentUser' => studentUser,
            'otherStudentUser' => otherStudentUser,
            'teacherUser1' => teacherUser1,
            'teacherUser2' => teacherUser2,
            'respLmdUser' => respLmdUser,
            'respIngUser' => respIngUser,
            'masterStudent' => masterStudent,
            'ingStudent' => ingStudent,
            'teacher1' => teacher1,
            'teacher2' => teacher2,
            'spec' => spec
        };
    }

    @IsTest
    static void testFailClosedPeriodValidation() {
        Map<String, SObject> actors = setupActors();
        User studentUser = (User) actors.get('studentUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Test.startTest();
        // 1. No Phase_PFE__c -> blocked
        System.runAs(studentUser) {
            Boolean threwNoPhase = false;
            try {
                StudentPortalController.createProposition(
                    'No Phase Subject', 'Description', 'Apex', spec.Id, teacher1.Id, 'classique', 1
                );
            } catch (AuraHandledException ex) {
                threwNoPhase = true;
            }
            System.assert(threwNoPhase, 'Submission must be blocked when no Phase_PFE__c exists.');
        }

        // 2. Closed Phase_PFE__c -> blocked
        Phase_PFE__c closedPhase = new Phase_PFE__c(
            Name = 'Closed Phase',
            Type_Phase__c = 'Proposition_des_sujets',
            Statut__c = 'Cloturee',
            Date_Debut__c = Date.today().addDays(-1),
            Date_Fin__c = Date.today().addDays(10)
        );
        insert closedPhase;

        System.runAs(studentUser) {
            Boolean threwClosed = false;
            try {
                StudentPortalController.createProposition(
                    'Closed Phase Subject', 'Description', 'Apex', spec.Id, teacher1.Id, 'classique', 1
                );
            } catch (AuraHandledException ex) {
                threwClosed = true;
            }
            System.assert(threwClosed, 'Submission must be blocked when phase is not Ouverte.');
        }

        // 3. Open phase with future Date_Debut__c -> blocked
        Phase_PFE__c futurePhase = new Phase_PFE__c(
            Name = 'Future Phase',
            Type_Phase__c = 'Proposition_des_sujets',
            Statut__c = 'Ouverte',
            Date_Debut__c = Date.today().addDays(2),
            Date_Fin__c = Date.today().addDays(10)
        );
        insert futurePhase;
        System.runAs(studentUser) {
            Boolean threwFuture = false;
            try {
                StudentPortalController.createProposition(
                    'Future Phase Subject', 'Description', 'Apex', spec.Id, teacher1.Id, 'classique', 1
                );
            } catch (AuraHandledException ex) {
                threwFuture = true;
            }
            System.assert(threwFuture, 'Submission must be blocked before Date_Debut__c.');
        }
        delete futurePhase;

        // 4. Open phase with expired Date_Fin__c -> blocked
        Phase_PFE__c expiredPhase = new Phase_PFE__c(
            Name = 'Expired Phase',
            Type_Phase__c = 'Proposition_des_sujets',
            Statut__c = 'Ouverte',
            Date_Debut__c = Date.today().addDays(-10),
            Date_Fin__c = Date.today().addDays(-1)
        );
        insert expiredPhase;
        System.runAs(studentUser) {
            Boolean threwExpired = false;
            try {
                StudentPortalController.createProposition(
                    'Expired Phase Subject', 'Description', 'Apex', spec.Id, teacher1.Id, 'classique', 1
                );
            } catch (AuraHandledException ex) {
                threwExpired = true;
            }
            System.assert(threwExpired, 'Submission must be blocked after Date_Fin__c.');
        }
        Test.stopTest();
    }

    @IsTest
    static void testMultiplePendingAndIndependentApprovalOrders() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User teacherUser2 = (User) actors.get('teacherUser2');
        User respLmdUser = (User) actors.get('respLmdUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Enseignant__c teacher2 = (Enseignant__c) actors.get('teacher2');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id prop1Id;
        Id prop2Id;

        Test.startTest();
        // Student submits 2 pending propositions simultaneously
        System.runAs(studentUser) {
            prop1Id = StudentPortalController.createProposition(
                'Order 1 Subject', 'Teacher first then Resp', 'LWC', spec.Id, teacher1.Id, 'classique', 1
            );
            prop2Id = StudentPortalController.createProposition(
                'Order 2 Subject', 'Resp first then Teacher', 'Python', spec.Id, teacher2.Id, 'startup', 2
            );
        }

        // Verify Encadrant_Souhaite__c is set and Enseignant__c is null initially
        proposition_sujet__c p1 = [
            SELECT Encadrant_Souhaite__c, Enseignant__c, Decision_Enseignant__c, Decision_Responsable__c
            FROM proposition_sujet__c WHERE Id = :prop1Id
        ];
        System.assertEquals(teacher1.Id, p1.Encadrant_Souhaite__c);
        System.assertEquals(null, p1.Enseignant__c);
        System.assertEquals('En attente', p1.Decision_Enseignant__c);

        // Order 1: Teacher 1 accepts first -> NO Sujet_PFE__c yet
        System.runAs(teacherUser1) {
            TeacherPortalController.IncomingRequestsDTO reqs = TeacherPortalController.getIncomingSupervisionRequests();
            System.assertEquals(1, reqs.totalCount);
            TeacherPortalController.submitSupervisionDecision(prop1Id, 'Acceptée', 'Happy to supervise');
        }
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :prop1Id]);

        // Order 2: Responsible LMD accepts prop2 BEFORE Teacher 2 -> NO Sujet_PFE__c yet
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(prop2Id, 'Acceptée', 'Good topic');
        }
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :prop2Id]);

        // Order 1 completion: Responsible LMD accepts prop1 -> creates exactly 1 Sujet_PFE__c
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(prop1Id, 'Acceptée', 'Approved');
            // Repeated approval call must not duplicate
            ResponsiblePortalController.submitProposalDecision(prop1Id, 'Acceptée', 'Approved');
        }
        List<Sujet_PFE__c> createdSubjects = [
            SELECT Id, Encadrant__c, Statut__c FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :prop1Id
        ];
        System.assertEquals(1, createdSubjects.size(), 'Exactly one Sujet_PFE__c must be created.');
        System.assertEquals(teacher1.Id, createdSubjects[0].Encadrant__c);
        System.assertEquals('Réservé', createdSubjects[0].Statut__c);

        // Concurrent/second approval for same student on prop2 must be blocked!
        System.runAs(teacherUser2) {
            Boolean blockedSecond = false;
            try {
                TeacherPortalController.submitSupervisionDecision(prop2Id, 'Acceptée', 'Accepting');
            } catch (AuraHandledException ex) {
                blockedSecond = true;
            }
            System.assert(blockedSecond, 'Student cannot obtain a second accepted PFE proposition.');
        }

        // Student cannot create a new proposition once one is fully accepted
        System.runAs(studentUser) {
            Boolean blockedNew = false;
            try {
                StudentPortalController.createProposition(
                    'Third Subject', 'Should fail', 'Java', spec.Id, teacher1.Id, 'classique', 1
                );
            } catch (AuraHandledException ex) {
                blockedNew = true;
            }
            System.assert(blockedNew, 'New proposition must be blocked after student has an accepted proposition.');
        }
        Test.stopTest();
    }

    @IsTest
    static void testResponsibleFirstThenTeacherCreatesSubjectOnce() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User respLmdUser = (User) actors.get('respLmdUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id propId;
        System.runAs(studentUser) {
            propId = StudentPortalController.createProposition(
                'Resp First Subject', 'Description', 'Go', spec.Id, teacher1.Id, 'classique', 1
            );
        }

        Test.startTest();
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propId, 'Acceptée', 'Looks good');
        }
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId]);

        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(propId, 'Acceptée', 'Confirmed');
        }
        Test.stopTest();

        System.assertEquals(1, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId]);
        List<Notification__c> createdNotifs = [
            SELECT Id, Lien_Record__c FROM Notification__c WHERE Lien_Record__c != null
        ];
        System.assert(!createdNotifs.isEmpty(), 'In-app notifications should be created with destination routes.');
        for (Notification__c n : createdNotifs) {
            System.assert(
                n.Lien_Record__c.startsWith('/plateformePfe/'),
                'Notification route must use canonical /plateformePfe/ prefix: ' + n.Lien_Record__c
            );
        }
    }

    @IsTest
    static void testModificationResubmitAndChangeTeacherRules() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        User otherStudentUser = (User) actors.get('otherStudentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User teacherUser2 = (User) actors.get('teacherUser2');
        User respLmdUser = (User) actors.get('respLmdUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Enseignant__c teacher2 = (Enseignant__c) actors.get('teacher2');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id propId;
        System.runAs(studentUser) {
            propId = StudentPortalController.createProposition(
                'Modifiable Subject', 'Initial desc', 'React', spec.Id, teacher1.Id, 'classique', 1
            );
        }

        Test.startTest();
        // Teacher 1 accepts, then Responsible requests modifications
        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(propId, 'Acceptée', 'Ok');
        }
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propId, 'Modification demandée', 'Need clearer scope');
        }

        // Other student cannot edit
        System.runAs(otherStudentUser) {
            Boolean deniedOther = false;
            try {
                StudentPortalController.updateAndResubmitProposition(
                    propId, 'Hack', 'Desc', 'Tech', spec.Id, null, null
                );
            } catch (AuraHandledException ex) {
                deniedOther = true;
            }
            System.assert(deniedOther, 'Another student must not edit someone else proposition.');
        }

        // Owner edits & resubmits -> resets BOTH decisions & clears Enseignant__c
        System.runAs(studentUser) {
            StudentPortalController.updateAndResubmitProposition(
                propId, 'Updated Subject', 'Updated clearer desc', 'React, Node', spec.Id, null, null
            );
        }
        proposition_sujet__c afterResubmit = [
            SELECT Decision_Enseignant__c, Decision_Responsable__c, Enseignant__c, Commentaire_Decision__c
            FROM proposition_sujet__c WHERE Id = :propId
        ];
        System.assertEquals('En attente', afterResubmit.Decision_Enseignant__c);
        System.assertEquals('En attente', afterResubmit.Decision_Responsable__c);
        System.assertEquals(null, afterResubmit.Enseignant__c);
        System.assertEquals(null, afterResubmit.Commentaire_Decision__c);

        // Responsible accepts, Teacher 1 refuses -> Student changes teacher to Teacher 2, preserving Responsible acceptance
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propId, 'Acceptée', 'Good now');
        }
        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(propId, 'Refusée', 'Overloaded');
        }
        proposition_sujet__c afterRefusal = [
            SELECT Enseignant__c, Decision_Enseignant__c FROM proposition_sujet__c WHERE Id = :propId
        ];
        System.assertEquals(null, afterRefusal.Enseignant__c);
        System.assertEquals('Refusée', afterRefusal.Decision_Enseignant__c);

        System.runAs(studentUser) {
            StudentPortalController.changeRequestedTeacher(propId, teacher2.Id);
        }
        proposition_sujet__c afterTeacherChange = [
            SELECT Encadrant_Souhaite__c, Enseignant__c, Decision_Enseignant__c, Decision_Responsable__c
            FROM proposition_sujet__c WHERE Id = :propId
        ];
        System.assertEquals(teacher2.Id, afterTeacherChange.Encadrant_Souhaite__c);
        System.assertEquals(null, afterTeacherChange.Enseignant__c);
        System.assertEquals('En attente', afterTeacherChange.Decision_Enseignant__c);
        System.assertEquals('Acceptée', afterTeacherChange.Decision_Responsable__c);

        // Teacher 1 can no longer decide on this proposition; Teacher 2 accepts and completes it
        System.runAs(teacherUser1) {
            Boolean deniedOldTeacher = false;
            try {
                TeacherPortalController.submitSupervisionDecision(propId, 'Acceptée', 'Wait');
            } catch (AuraHandledException ex) {
                deniedOldTeacher = true;
            }
            System.assert(deniedOldTeacher, 'Previous teacher must not decide after teacher change.');
        }
        Test.stopTest();
    }

    @IsTest
    static void testStudyPathIsolationAndResponsibleRejectionFinality() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser'); // Master
        User otherStudentUser = (User) actors.get('otherStudentUser'); // Ingenieur
        User teacherUser1 = (User) actors.get('teacherUser1');
        User respLmdUser = (User) actors.get('respLmdUser');
        User respIngUser = (User) actors.get('respIngUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id masterPropId;
        Id ingPropId;
        System.runAs(studentUser) {
            masterPropId = StudentPortalController.createProposition(
                'Master Only Prop', 'Desc', 'Python', spec.Id, teacher1.Id, 'classique', 1
            );
        }
        System.runAs(otherStudentUser) {
            ingPropId = StudentPortalController.createProposition(
                'Ing Only Prop', 'Desc', 'Java', spec.Id, teacher1.Id, 'classique', 1
            );
        }

        Test.startTest();
        // LMD Responsible sees only Master proposition, not Ingenieur
        System.runAs(respLmdUser) {
            ResponsiblePortalController.ProposalsPageDTO lmdPage = ResponsiblePortalController.getProposalsAndCatalogue();
            System.assertEquals(1, lmdPage.proposals.size());
            System.assertEquals(masterPropId, lmdPage.proposals[0].id);

            Boolean crossTrackDenied = false;
            try {
                ResponsiblePortalController.submitProposalDecision(ingPropId, 'Acceptée', 'Cross track');
            } catch (AuraHandledException ex) {
                crossTrackDenied = true;
            }
            System.assert(crossTrackDenied, 'LMD Responsible must not decide on Ingenieur proposition.');

            // Reject Master proposition (even if notification fails, business decision must persist)
            PortalNotificationService.simulateNotificationFailure = true;
            ResponsiblePortalController.submitProposalDecision(masterPropId, 'Refusée', 'Out of scope');
            PortalNotificationService.simulateNotificationFailure = false;
        }

        // ING Responsible sees only Ingenieur proposition
        System.runAs(respIngUser) {
            ResponsiblePortalController.ProposalsPageDTO ingPage = ResponsiblePortalController.getProposalsAndCatalogue();
            System.assertEquals(1, ingPage.proposals.size());
            System.assertEquals(ingPropId, ingPage.proposals[0].id);
        }

        // After Responsible rejection: Teacher cannot accept, Student cannot edit or change teacher
        System.runAs(teacherUser1) {
            Boolean teacherBlocked = false;
            try {
                TeacherPortalController.submitSupervisionDecision(masterPropId, 'Acceptée', 'Try accept');
            } catch (AuraHandledException ex) {
                teacherBlocked = true;
            }
            System.assert(teacherBlocked, 'Teacher must not accept a Responsible-rejected proposition.');
        }

        // Conflicting Responsible decision on already-rejected proposition must be blocked
        System.runAs(respLmdUser) {
            Boolean conflictingBlocked = false;
            try {
                ResponsiblePortalController.submitProposalDecision(masterPropId, 'Acceptée', 'Change mind');
            } catch (AuraHandledException ex) {
                conflictingBlocked = true;
            }
            System.assert(conflictingBlocked, 'Conflicting Responsible decision after final rejection must be blocked.');
        }

        System.runAs(studentUser) {
            Boolean editBlocked = false;
            try {
                StudentPortalController.updateAndResubmitProposition(masterPropId, 'Retry', 'Desc', 'Py', spec.Id, null, null);
            } catch (AuraHandledException ex) {
                editBlocked = true;
            }
            System.assert(editBlocked, 'Student cannot edit a Responsible-rejected proposition.');
        }

        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :masterPropId]);
        Test.stopTest();
    }

    @IsTest
    static void testStudentPortalControllerPfeDataAndDashboard() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        insert new Sujet_PFE__c(
            Name = 'Catalogue Subject',
            Description__c = 'Available subject',
            Objectifs_du_sujet__c = 'Build portal',
            Technologies_utilisees__c = 'LWC',
            Specialite__c = 'Software Engineering',
            Encadrant__c = teacher1.Id,
            Date_de_proposition__c = Date.today(),
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant'
        );

        System.runAs(studentUser) {
            StudentPortalController.createProposition(
                'Student Proposed Topic', 'Full description', 'Apex, LWC', spec.Id, teacher1.Id, 'classique', 1
            );
            Test.startTest();
            StudentPortalController.StudentDashboardDTO dash = StudentPortalController.getStudentDashboardData();
            StudentPortalController.StudentPfeDTO pfeDto = StudentPortalController.getStudentPfeData();
            Test.stopTest();

            System.assertEquals(1, dash.myProposalsCount);
            System.assertEquals(1, pfeDto.myProposals.size());
            System.assertEquals(true, pfeDto.isSubmissionPeriodOpen);
            System.assertEquals(true, pfeDto.canSubmitNewProposition);
            System.assertEquals('Software Engineering', pfeDto.myProposals[0].specialiteName);
            System.assertEquals('Software Engineering', pfeDto.studentSpecialtyName);
            System.assertEquals(spec.Id, pfeDto.studentSpecialtyId);
            System.assert(!pfeDto.specialties.isEmpty());
            System.assert(!pfeDto.teachers.isEmpty());
            System.assert(!pfeDto.availableSubjects.isEmpty());
        }
    }

    @IsTest
    static void testAutomaticSpecialtyResolutionAndTamperProtection() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser'); // Software Engineering
        User otherStudentUser = (User) actors.get('otherStudentUser'); // Networks
        Etudiant__c masterStudent = (Etudiant__c) actors.get('masterStudent');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c seSpec = (Sp_cialit__c) actors.get('spec');
        Sp_cialit__c netSpec = [SELECT Id FROM Sp_cialit__c WHERE Name = 'Networks' LIMIT 1];

        Test.startTest();
        // 1. Verify alphabetical A-Z teacher ordering
        List<PropositionWorkflowService.LookupOptionDTO> teachers = PropositionWorkflowService.getTeachers();
        for (Integer i = 1; i < teachers.size(); i++) {
            System.assert(
                teachers[i - 1].label.toLowerCase().compareTo(teachers[i].label.toLowerCase()) <= 0,
                'Teachers must be sorted alphabetically A-Z.'
            );
        }

        // 2. Client-side attempt to tamper with specialiteId is ignored; server enforces student's own speciality
        Id propMasterId;
        System.runAs(studentUser) {
            propMasterId = StudentPortalController.createProposition(
                'Tamper Attempt Subject', 'Desc', 'Apex', netSpec.Id, teacher1.Id, 'classique', 1
            );
        }
        proposition_sujet__c createdMaster = [
            SELECT Specialite__c, Specialite__r.Name FROM proposition_sujet__c WHERE Id = :propMasterId
        ];
        System.assertEquals(seSpec.Id, createdMaster.Specialite__c, 'Server must enforce Software Engineering.');

        // 3. Different student resolves their own speciality (Networks)
        Id propIngId;
        System.runAs(otherStudentUser) {
            propIngId = StudentPortalController.createProposition(
                'Networks Subject', 'Desc', 'Cisco', seSpec.Id, teacher1.Id, 'classique', 1
            );
        }
        proposition_sujet__c createdIng = [
            SELECT Specialite__c, Specialite__r.Name FROM proposition_sujet__c WHERE Id = :propIngId
        ];
        System.assertEquals(netSpec.Id, createdIng.Specialite__c, 'Server must enforce Networks.');

        // 4. Missing speciality blocks submission
        masterStudent.Specialite__c = null;
        update masterStudent;
        System.runAs(studentUser) {
            Boolean blockedMissingSpec = false;
            try {
                StudentPortalController.createProposition(
                    'No Spec Subject', 'Desc', 'Apex', seSpec.Id, teacher1.Id, 'classique', 1
                );
            } catch (AuraHandledException ex) {
                blockedMissingSpec = true;
            }
            System.assert(blockedMissingSpec, 'Missing student speciality must block submission.');
            StudentPortalController.StudentPfeDTO dto = StudentPortalController.getStudentPfeData();
            System.assertEquals(false, dto.canSubmitNewProposition);
            System.assert(String.isNotBlank(dto.studentSpecialtyError));
        }
        Test.stopTest();
    }

    @IsTest
    static void testResubmissionRouteAndAcceptedPropositionBlock() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User teacherUser2 = (User) actors.get('teacherUser2');
        User respLmdUser = (User) actors.get('respLmdUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Enseignant__c teacher2 = (Enseignant__c) actors.get('teacher2');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id propAId;
        Id propBId;
        System.runAs(studentUser) {
            propAId = StudentPortalController.createProposition(
                'Prop A Modifiable', 'Initial A', 'Apex', spec.Id, teacher1.Id, 'classique', 1
            );
            propBId = StudentPortalController.createProposition(
                'Prop B Accepted', 'Initial B', 'LWC', spec.Id, teacher2.Id, 'classique', 1
            );
        }

        Test.startTest();
        // Request modification on Prop A, then resubmit BEFORE Prop B is accepted -> check teacher notification URL
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propAId, 'Modification demandée', 'Clarify scope');
        }
        System.runAs(studentUser) {
            StudentPortalController.updateAndResubmitProposition(
                propAId, 'Prop A Resubmitted', 'Clarified A', 'Apex, LWC', spec.Id, null, null
            );
        }

        List<Notification__c> resubmitNotifs = [
            SELECT Lien_Record__c, Destinataire__c
            FROM Notification__c
            WHERE Titre__c = 'PFE Proposition Resubmitted'
        ];
        System.assert(!resubmitNotifs.isEmpty(), 'Resubmission notifications must be created.');
        for (Notification__c n : resubmitNotifs) {
            System.assert(
                n.Lien_Record__c.startsWith('/plateformePfe/'),
                'Resubmission notification must use canonical /plateformePfe/ route: ' + n.Lien_Record__c
            );
        }

        // Request modification again on Prop A, then fully accept Prop B
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propAId, 'Modification demandée', 'Still needs edits');
            ResponsiblePortalController.submitProposalDecision(propBId, 'Acceptée', 'Approved B');
        }
        System.runAs(teacherUser2) {
            TeacherPortalController.submitSupervisionDecision(propBId, 'Acceptée', 'Accepted B');
        }

        // Now resubmitting Prop A MUST be blocked because Prop B is already fully accepted
        System.runAs(studentUser) {
            Boolean blockedResubmit = false;
            try {
                StudentPortalController.updateAndResubmitProposition(
                    propAId, 'Prop A Blocked', 'Should fail', 'Apex', spec.Id, null, null
                );
            } catch (AuraHandledException ex) {
                blockedResubmit = true;
            }
            System.assert(blockedResubmit, 'Student with an accepted proposition must not resubmit another.');
        }

        // Verify Teacher 1 cannot accept Prop A either
        System.runAs(teacherUser1) {
            Boolean blockedTeacherAccept = false;
            try {
                TeacherPortalController.submitSupervisionDecision(propAId, 'Acceptée', 'Should fail');
            } catch (AuraHandledException ex) {
                blockedTeacherAccept = true;
            }
            System.assert(blockedTeacherAccept, 'Teacher cannot accept when student already has an accepted proposition.');
        }
        Test.stopTest();
    }

    @IsTest
    static void testDirectDecisionFieldModificationBlockedByTrigger() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id propId;
        System.runAs(studentUser) {
            propId = StudentPortalController.createProposition(
                'Guarded Proposition', 'Initial desc', 'Apex', spec.Id, teacher1.Id, 'classique', 1
            );
        }

        Test.startTest();
        // Direct update of Decision_Responsable__c must fail
        Boolean respFieldBlocked = false;
        try {
            update new proposition_sujet__c(
                Id = propId,
                Decision_Responsable__c = 'Acceptée'
            );
        } catch (DmlException ex) {
            respFieldBlocked = ex.getMessage().contains('cannot be modified directly');
        }
        System.assert(respFieldBlocked, 'Direct update of Decision_Responsable__c must be blocked by trigger.');

        // Direct update of Decision_Enseignant__c must fail
        Boolean teacherFieldBlocked = false;
        try {
            update new proposition_sujet__c(
                Id = propId,
                Decision_Enseignant__c = 'Acceptée'
            );
        } catch (DmlException ex) {
            teacherFieldBlocked = ex.getMessage().contains('cannot be modified directly');
        }
        System.assert(teacherFieldBlocked, 'Direct update of Decision_Enseignant__c must be blocked by trigger.');

        // Non-workflow field update must still succeed
        update new proposition_sujet__c(
            Id = propId,
            Description__c = 'Updated non-workflow description'
        );
        proposition_sujet__c refreshed = [
            SELECT Description__c, Decision_Responsable__c, Decision_Enseignant__c
            FROM proposition_sujet__c WHERE Id = :propId
        ];
        System.assertEquals('Updated non-workflow description', refreshed.Description__c);
        System.assertEquals('En attente', refreshed.Decision_Responsable__c);
        System.assertEquals('En attente', refreshed.Decision_Enseignant__c);
        Test.stopTest();
    }

    @IsTest
    static void testApprovalAndRejectionAllowedAfterPeriodCloses() {
        Map<String, SObject> actors = setupActors();
        Phase_PFE__c phase = createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User respLmdUser = (User) actors.get('respLmdUser');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id propApproveId;
        Id propRejectId;
        System.runAs(studentUser) {
            propApproveId = StudentPortalController.createProposition(
                'Post-Period Approval', 'Created while open', 'Apex', spec.Id, teacher1.Id, 'classique', 1
            );
            propRejectId = StudentPortalController.createProposition(
                'Post-Period Rejection', 'Created while open', 'LWC', spec.Id, teacher1.Id, 'classique', 1
            );
        }

        // Close the submission period
        phase.Statut__c = 'Cloturee';
        update phase;

        Test.startTest();
        // New submission MUST be blocked
        System.runAs(studentUser) {
            Boolean blockedNew = false;
            try {
                StudentPortalController.createProposition(
                    'Late Subject', 'After close', 'Apex', spec.Id, teacher1.Id, 'classique', 1
                );
            } catch (AuraHandledException ex) {
                blockedNew = true;
            }
            System.assert(blockedNew, 'New proposition must be blocked after period closes.');
        }

        // Approval & Rejection on existing proposals MUST still succeed
        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(propApproveId, 'Acceptée', 'Approved after close');
        }
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propApproveId, 'Acceptée', 'Approved after close');
            ResponsiblePortalController.submitProposalDecision(propRejectId, 'Refusée', 'Rejected after close');
        }
        Test.stopTest();

        System.assertEquals(1, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propApproveId]);
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propRejectId]);
    }

    @IsTest
    static void testLegacyOrphanAcceptedProposalDoesNotBlockEligibility() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        Etudiant__c masterStudent = (Etudiant__c) actors.get('masterStudent');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        // Insert a legacy orphan proposition (both decisions Acceptée, NO Sujet_PFE__c)
        insert new proposition_sujet__c(
            Name = 'Legacy Orphan Prop',
            Description__c = 'Legacy state without subject',
            Etudiant_Propose__c = masterStudent.Id,
            Specialite__c = spec.Id,
            Encadrant_Souhaite__c = teacher1.Id,
            Enseignant__c = teacher1.Id,
            Decision_Enseignant__c = 'Acceptée',
            Decision_Responsable__c = 'Acceptée',
            Type_Sujet__c = 'En cours de validation',
            Date_Proposition__c = Date.today()
        );

        Test.startTest();
        System.runAs(studentUser) {
            StudentPortalController.StudentPfeDTO dto = StudentPortalController.getStudentPfeData();
            System.assertEquals(false, dto.hasConfirmedSubject, 'No Sujet_PFE__c exists yet.');
            System.assertEquals(true, dto.canSubmitNewProposition, 'Legacy orphan proposal must not block submission.');
            Id newPropId = StudentPortalController.createProposition(
                'Valid New Prop', 'Should succeed', 'Apex', spec.Id, teacher1.Id, 'classique', 1
            );
            System.assertNotEquals(null, newPropId);
        }
        Test.stopTest();
    }

    @IsTest
    static void testFinalPfeLinkedToConfirmedSubjectAndUnconfirmedBlocked() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User studentUser = (User) actors.get('studentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User respLmdUser = (User) actors.get('respLmdUser');
        Etudiant__c masterStudent = (Etudiant__c) actors.get('masterStudent');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id propId;
        System.runAs(studentUser) {
            propId = StudentPortalController.createProposition(
                'Confirmed Final Subject', 'Full description', 'Apex, LWC', spec.Id, teacher1.Id, 'classique', 2
            );
        }

        Test.startTest();
        // 1. Linking a PFE__c directly to an UNCONFIRMED student proposition must be blocked
        Boolean unconfirmedBlocked = false;
        try {
            insert new PFE__c(
                Etudiant__c = masterStudent.Id,
                Encadrant__c = teacher1.Id,
                Sujet__c = propId,
                Statut__c = 'En cours'
            );
        } catch (DmlException ex) {
            unconfirmedBlocked = ex.getMessage().contains('cannot be linked directly to an unconfirmed student proposal');
        }
        System.assert(unconfirmedBlocked, 'PFE__c must not link directly to an unconfirmed student proposal.');

        // 2. Approve by both Teacher and Responsible -> creates confirmed Sujet_PFE__c
        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(propId, 'Acceptée', 'Accepted');
        }
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propId, 'Acceptée', 'Approved');
        }
        Sujet_PFE__c confirmedSubject = [
            SELECT Id, Name, Proposition_Sujet__c
            FROM Sujet_PFE__c
            WHERE Proposition_Sujet__c = :propId
            LIMIT 1
        ];

        // 3. Before PFE__c exists: hasConfirmedSubject = true, hasActivePfe = false
        System.runAs(studentUser) {
            StudentPortalController.StudentPfeDTO beforeDto = StudentPortalController.getStudentPfeData();
            System.assertEquals(false, beforeDto.hasActivePfe);
            System.assertEquals(true, beforeDto.hasConfirmedSubject);
            System.assertEquals('Confirmed Final Subject', beforeDto.confirmedSubjectTitle);
            System.assertEquals(false, beforeDto.canSubmitNewProposition);
        }

        // 4. Create Groupe_PFE__c + active Membre_Groupe__c + final PFE__c linked to confirmed Sujet_PFE__c
        Groupe_PFE__c grp = new Groupe_PFE__c(
            Name = 'Team Alpha',
            Chef_equipe__c = masterStudent.Id
        );
        insert grp;
        insert new Membre_Groupe__c(
            Groupe__c = grp.Id,
            Etudiant__c = masterStudent.Id,
            Statut__c = 'Actif'
        );
        PFE__c finalPfe = new PFE__c(
            Groupe__c = grp.Id,
            Encadrant__c = teacher1.Id,
            Sujet_PFE__c = confirmedSubject.Id,
            Statut__c = 'En cours'
        );
        insert finalPfe;

        // 5. Verify Student & Teacher portals both display the confirmed Sujet_PFE__c title
        System.runAs(studentUser) {
            StudentPortalController.StudentPfeDTO afterDto = StudentPortalController.getStudentPfeData();
            System.assertEquals(true, afterDto.hasActivePfe);
            System.assertEquals('Confirmed Final Subject', afterDto.pfeTitle);
        }
        System.runAs(teacherUser1) {
            TeacherPortalController.SupervisedProjectsDTO projDto = TeacherPortalController.getSupervisedProjects();
            System.assertEquals(1, projDto.totalCount);
            System.assertEquals('Confirmed Final Subject', projDto.projects[0].title);
        }

        // 6. Verify Teacher-created direct PFE__c (without student proposal) still works
        PFE__c teacherDirectPfe = new PFE__c(
            Encadrant__c = teacher1.Id,
            Statut__c = 'En cours'
        );
        insert teacherDirectPfe;
        System.assertNotEquals(null, teacherDirectPfe.Id);
        Test.stopTest();
    }

    @IsTest
    static void testStudentProposalNeverAppearsInCatalogueAndTeacherSubjectDoes() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User student1User = (User) actors.get('studentUser');
        User student2User = (User) actors.get('otherStudentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User respLmdUser = (User) actors.get('respLmdUser');
        User respIngUser = (User) actors.get('respIngUser');
        Etudiant__c masterStudent = (Etudiant__c) actors.get('masterStudent');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        // 1. Teacher creates and publishes a public subject
        Sujet_PFE__c teacherSubject = new Sujet_PFE__c(
            Name = 'Public Teacher Subject',
            Description__c = 'Open to all students',
            Type_de_proposition__c = 'Enseignant',
            Encadrant__c = teacher1.Id,
            Date_de_proposition__c = Date.today(),
            Statut__c = 'Disponible'
        );
        insert teacherSubject;

        // 2. Student 1 submits a proposal; Student 2 submits one that will be rejected
        Id s1PropId;
        Id s2PropId;
        System.runAs(student1User) {
            s1PropId = StudentPortalController.createProposition(
                'Private Student Proposal', 'Only for S1', 'Python', spec.Id, teacher1.Id, 'classique', 1
            );
        }
        System.runAs(student2User) {
            s2PropId = StudentPortalController.createProposition(
                'Rejected Student Proposal', 'Should stay hidden', 'Java', spec.Id, teacher1.Id, 'classique', 1
            );
        }

        Test.startTest();
        // 3. Before any approval: catalogue shows only teacher subject
        System.runAs(student2User) {
            StudentPortalController.StudentPfeDTO s2Before = StudentPortalController.getStudentPfeData();
            System.assertEquals(1, s2Before.availableSubjects.size());
            System.assertEquals('Public Teacher Subject', s2Before.availableSubjects[0].title);
        }

        // 4. Teacher approves S1 only -> still private, no Sujet_PFE__c yet
        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(s1PropId, 'Acceptée', 'Good');
        }
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :s1PropId]);

        // 5. Responsible approves S1 and rejects S2
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(s1PropId, 'Acceptée', 'Confirmed for S1');
        }
        System.runAs(respIngUser) {
            ResponsiblePortalController.submitProposalDecision(s2PropId, 'Refusée', 'Not aligned');
        }

        // Confirmed subject created exclusively for Student 1 with Statut__c = 'Réservé'
        Sujet_PFE__c confirmed = [
            SELECT Id, Name, Statut__c, Etudiant_proposant__c, Proposition_Sujet__c
            FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :s1PropId LIMIT 1
        ];
        System.assertEquals('Réservé', confirmed.Statut__c);
        System.assertEquals(masterStudent.Id, confirmed.Etudiant_proposant__c);

        // 6. Student 1 sees confirmed subject in My PFE, NOT in Catalogue
        System.runAs(student1User) {
            StudentPortalController.StudentPfeDTO s1After = StudentPortalController.getStudentPfeData();
            System.assertEquals(true, s1After.hasConfirmedSubject);
            System.assertEquals('Private Student Proposal', s1After.confirmedSubjectTitle);
            System.assertEquals(1, s1After.availableSubjects.size());
            System.assertEquals('Public Teacher Subject', s1After.availableSubjects[0].title);
        }

        // 7. Student 2 CANNOT see Student 1's subject or rejected proposal in Catalogue
        System.runAs(student2User) {
            StudentPortalController.StudentPfeDTO s2After = StudentPortalController.getStudentPfeData();
            System.assertEquals(false, s2After.hasConfirmedSubject);
            System.assertEquals(1, s2After.availableSubjects.size());
            System.assertEquals('Public Teacher Subject', s2After.availableSubjects[0].title);
        }

        // 8. Responsible Approved Catalogue tab also shows ONLY Teacher-created subject
        System.runAs(respLmdUser) {
            ResponsiblePortalController.ProposalsPageDTO respPage = ResponsiblePortalController.getProposalsAndCatalogue();
            System.assertEquals(1, respPage.catalogueSubjects.size());
            System.assertEquals('Public Teacher Subject', respPage.catalogueSubjects[0].title);
        }
        Test.stopTest();
    }

    @IsTest
    static void testGroupMemberEditingDuringModificationResubmission() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User student1User = (User) actors.get('studentUser');
        User student2User = (User) actors.get('otherStudentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User respLmdUser = (User) actors.get('respLmdUser');
        Etudiant__c masterStudent = (Etudiant__c) actors.get('masterStudent');
        Etudiant__c ingStudent = (Etudiant__c) actors.get('ingStudent');
        Etudiant__c masterMate = new Etudiant__c(
            Prenom__c = 'Yasmine',
            Nom__c = 'Bensalem',
            Email__c = 'yasmine.bensalem@university.edu',
            Matricule__c = 'ETU-9199',
            Type_Etudiant__c = 'Master',
            Specialite__c = 'Software Engineering',
            Moyenne_M1__c = 14.0
        );
        insert masterMate;
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id propId;
        System.runAs(student1User) {
            propId = StudentPortalController.createProposition(
                'Team Proposal', 'Initial scope', 'Apex', spec.Id, teacher1.Id, 'classique', 1
            );
        }

        Test.startTest();
        // 1. Group edits rejected when proposal is NOT in Modification demandée state
        System.runAs(student1User) {
            Boolean blockedState = false;
            try {
                StudentPortalController.updateAndResubmitProposition(
                    propId, 'Team Proposal', 'Scope', 'Apex', spec.Id, 2, new List<Id>{ ingStudent.Id }
                );
            } catch (AuraHandledException ex) {
                blockedState = true;
            }
            System.assert(blockedState, 'Group edits must be rejected outside Modification demandée state.');
        }

        // Teacher accepts, then Responsible requests modification
        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(propId, 'Acceptée', 'Ok');
        }
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propId, 'Modification demandée', 'Update team');
        }

        // 2. Unauthorized student cannot modify group
        System.runAs(student2User) {
            Boolean blockedOther = false;
            try {
                StudentPortalController.updateAndResubmitProposition(
                    propId, 'Hijack', 'Desc', 'Apex', spec.Id, 2, new List<Id>{ ingStudent.Id }
                );
            } catch (AuraHandledException ex) {
                blockedOther = true;
            }
            System.assert(blockedOther, 'Another student cannot modify this proposal group.');
        }

        // 3. Invalid group composition (adding teammate while maxStudents = 1) rejected
        System.runAs(student1User) {
            Boolean blockedTooMany = false;
            try {
                StudentPortalController.updateAndResubmitProposition(
                    propId, 'Team Proposal', 'Scope', 'Apex', spec.Id, 1, new List<Id>{ ingStudent.Id }
                );
            } catch (AuraHandledException ex) {
                blockedTooMany = true;
            }
            System.assert(blockedTooMany, 'Teammate count exceeding maxStudents must be rejected.');
        }

        // 3b. Cross-cycle teammate (Ingenieur added to Master group) rejected
        System.runAs(student1User) {
            Boolean blockedCrossCycle = false;
            try {
                StudentPortalController.updateAndResubmitProposition(
                    propId, 'Team Proposal', 'Scope', 'Apex', spec.Id, 2, new List<Id>{ ingStudent.Id }
                );
            } catch (AuraHandledException ex) {
                blockedCrossCycle = true;
            }
            System.assert(blockedCrossCycle, 'Cross-cycle group member must be rejected.');
        }

        // 4. Valid upgrade to Binôme (2) and adding same-cycle masterMate -> resets both decisions
        System.runAs(student1User) {
            StudentPortalController.updateAndResubmitProposition(
                propId, 'Team Proposal v2', 'Updated scope', 'Apex', spec.Id, 2, new List<Id>{ masterMate.Id }
            );
        }
        proposition_sujet__c afterAdd = [
            SELECT Nombre_Max_Etudiants__c, Decision_Enseignant__c, Decision_Responsable__c
            FROM proposition_sujet__c WHERE Id = :propId
        ];
        System.assertEquals(2, afterAdd.Nombre_Max_Etudiants__c);
        System.assertEquals('En attente', afterAdd.Decision_Enseignant__c);
        System.assertEquals('En attente', afterAdd.Decision_Responsable__c);

        List<Membre_Groupe__c> activeAfterAdd = [
            SELECT Etudiant__c, Statut__c FROM Membre_Groupe__c
            WHERE Groupe__r.Sujet__c = :propId AND Statut__c = 'Actif'
        ];
        System.assertEquals(2, activeAfterAdd.size(), 'Owner and added teammate should both be active.');

        // 5. Request modification again, resubmit WITHOUT changing group -> preserves members
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propId, 'Modification demandée', 'Polish desc');
        }
        System.runAs(student1User) {
            StudentPortalController.updateAndResubmitProposition(
                propId, 'Team Proposal v3', 'Polished scope', 'Apex', spec.Id, null, null
            );
        }
        System.assertEquals(
            2,
            [SELECT COUNT() FROM Membre_Groupe__c WHERE Groupe__r.Sujet__c = :propId AND Statut__c = 'Actif'],
            'Preserving group when memberStudentIds is null.'
        );

        // 6. Request modification again, remove teammate & switch back to Monôme (1)
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propId, 'Modification demandée', 'Switch to solo');
        }
        System.runAs(student1User) {
            StudentPortalController.updateAndResubmitProposition(
                propId, 'Team Proposal Solo', 'Solo scope', 'Apex', spec.Id, 1, new List<Id>()
            );
        }
        System.assertEquals(
            1,
            [SELECT COUNT() FROM Membre_Groupe__c WHERE Groupe__r.Sujet__c = :propId AND Statut__c = 'Actif']
        );
        System.assertEquals(
            1,
            [SELECT COUNT() FROM Membre_Groupe__c WHERE Groupe__r.Sujet__c = :propId AND Statut__c = 'Sorti' AND Etudiant__c = :masterMate.Id]
        );
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId]);
        Test.stopTest();
    }

    @IsTest
    static void testSupervisedProjectsLifecycleDetailsAndTeamMembers() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User student1User = (User) actors.get('studentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User teacherUser2 = (User) actors.get('teacherUser2');
        User respLmdUser = (User) actors.get('respLmdUser');
        Etudiant__c masterStudent = (Etudiant__c) actors.get('masterStudent');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Etudiant__c activeMate = new Etudiant__c(
            Prenom__c = 'Nour',
            Nom__c = 'Kacem',
            Email__c = 'nour.kacem@university.edu',
            Matricule__c = 'ETU-9201',
            Type_Etudiant__c = 'Master',
            Specialite__c = 'Software Engineering',
            Moyenne_M1__c = 14.5
        );
        Etudiant__c formerMate = new Etudiant__c(
            Prenom__c = 'Rami',
            Nom__c = 'Belhadj',
            Email__c = 'rami.belhadj@university.edu',
            Matricule__c = 'ETU-9202',
            Type_Etudiant__c = 'Master',
            Specialite__c = 'Software Engineering',
            Moyenne_M1__c = 13.0
        );
        insert new List<Etudiant__c>{ activeMate, formerMate };

        Id propId;
        System.runAs(student1User) {
            propId = StudentPortalController.createProposition(
                'Lifecycle Subject', 'Full lifecycle description', 'Apex, LWC', spec.Id, teacher1.Id, 'startup', 2
            );
        }
        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(propId, 'Acceptée', 'Great topic');
        }
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(propId, 'Acceptée', 'Approved');
        }
        Sujet_PFE__c confirmedSubject = [
            SELECT Id FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId LIMIT 1
        ];

        Test.startTest();
        // Case A: Confirmed subject, no group/PFE yet
        System.runAs(teacherUser1) {
            TeacherPortalController.SupervisedProjectsDTO beforePfe = TeacherPortalController.getSupervisedProjects();
            System.assertEquals(1, beforePfe.totalCount);
            TeacherPortalController.ProjectRow r = beforePfe.projects[0];
            System.assertEquals('Confirmed Subject', r.itemType);
            System.assertEquals('Awaiting Group Selection', r.groupSelectionStatus);
            System.assertEquals('Full lifecycle description', r.description);
            System.assertEquals('Apex, LWC', r.technologies);
            System.assertEquals('Software Engineering', r.specialty);
            System.assertEquals('startup', r.subjectType);
            System.assertEquals(2, r.requestedGroupSize);
            System.assertEquals('Amine Mansouri', r.studentName);
            System.assertEquals('ETU-9101', r.studentMatricule);
            System.assertEquals('Master', r.studentTrack);
            System.assertEquals(0, r.members.size());
        }

        // Case A isolation: Teacher 2 sees nothing
        System.runAs(teacherUser2) {
            System.assertEquals(0, TeacherPortalController.getSupervisedProjects().totalCount);
        }

        // Case B: Group with 2 active members (1 leader) + 1 former (Sorti) member + final PFE__c
        Groupe_PFE__c grp = new Groupe_PFE__c(Name = 'Lifecycle Team', Chef_equipe__c = masterStudent.Id);
        insert grp;
        insert new List<Membre_Groupe__c>{
            new Membre_Groupe__c(Groupe__c = grp.Id, Etudiant__c = masterStudent.Id, Statut__c = 'Actif', Est_Chef__c = true),
            new Membre_Groupe__c(Groupe__c = grp.Id, Etudiant__c = activeMate.Id, Statut__c = 'Actif', Est_Chef__c = false),
            new Membre_Groupe__c(Groupe__c = grp.Id, Etudiant__c = formerMate.Id, Statut__c = 'Sorti', Est_Chef__c = false)
        };
        insert new PFE__c(
            Groupe__c = grp.Id,
            Encadrant__c = teacher1.Id,
            Sujet_PFE__c = confirmedSubject.Id,
            Statut__c = 'En cours'
        );

        System.runAs(teacherUser1) {
            TeacherPortalController.SupervisedProjectsDTO afterPfe = TeacherPortalController.getSupervisedProjects();
            System.assertEquals(1, afterPfe.totalCount, 'No duplicate card for same subject.');
            TeacherPortalController.ProjectRow r = afterPfe.projects[0];
            System.assertEquals('PFE', r.itemType);
            System.assertEquals(null, r.groupSelectionStatus);
            System.assertEquals(2, r.activeMembersCount, 'Only active members should be counted.');
            System.assertEquals(2, r.members.size());
            System.assertEquals(true, r.members[0].isLeader);
            System.assertEquals('Amine Mansouri', r.members[0].fullName);
            System.assertEquals('Nour Kacem', r.members[1].fullName);
            System.assertEquals(false, r.members[1].isLeader);
        }
        Test.stopTest();
    }

    @IsTest
    static void testMonomeAutoCreatesGroupMemberAndFinalPfeOnce() {
        Map<String, SObject> actors = setupActors();
        createOpenPhase();

        User student1User = (User) actors.get('studentUser');
        User student2User = (User) actors.get('otherStudentUser');
        User teacherUser1 = (User) actors.get('teacherUser1');
        User respLmdUser = (User) actors.get('respLmdUser');
        User respIngUser = (User) actors.get('respIngUser');
        Etudiant__c masterStudent = (Etudiant__c) actors.get('masterStudent');
        Enseignant__c teacher1 = (Enseignant__c) actors.get('teacher1');
        Sp_cialit__c spec = (Sp_cialit__c) actors.get('spec');

        Id monomePropId;
        Id binomePropId;
        System.runAs(student1User) {
            monomePropId = StudentPortalController.createProposition(
                'Monome Auto PFE', 'Solo project', 'Apex', spec.Id, teacher1.Id, 'classique', 1
            );
        }
        System.runAs(student2User) {
            binomePropId = StudentPortalController.createProposition(
                'Binome Manual PFE', 'Pair project', 'LWC', spec.Id, teacher1.Id, 'classique', 2
            );
        }

        Test.startTest();
        // Teacher approves both first -> nothing created yet
        System.runAs(teacherUser1) {
            TeacherPortalController.submitSupervisionDecision(monomePropId, 'Acceptée', 'Ok');
            TeacherPortalController.submitSupervisionDecision(binomePropId, 'Acceptée', 'Ok');
        }
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c]);

        // Responsible approves both -> Monôme auto-creates Group + Member + PFE__c; Binôme waits!
        System.runAs(respLmdUser) {
            ResponsiblePortalController.submitProposalDecision(monomePropId, 'Acceptée', 'Approved');
            // Repeated approval call must not duplicate
            ResponsiblePortalController.submitProposalDecision(monomePropId, 'Acceptée', 'Approved');
        }
        System.runAs(respIngUser) {
            ResponsiblePortalController.submitProposalDecision(binomePropId, 'Acceptée', 'Approved');
        }
        Test.stopTest();

        // Verify Monôme created exactly 1 Sujet_PFE__c, 1 Groupe_PFE__c, 1 Membre_Groupe__c (Est_Chef__c = true), 1 PFE__c
        Sujet_PFE__c monomeSubj = [
            SELECT Id FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :monomePropId LIMIT 1
        ];
        List<Groupe_PFE__c> monomeGroups = [
            SELECT Id, Chef_equipe__c FROM Groupe_PFE__c WHERE Sujet__c = :monomePropId
        ];
        System.assertEquals(1, monomeGroups.size(), 'Exactly 1 Groupe_PFE__c must be created for Monôme.');
        System.assertEquals(masterStudent.Id, monomeGroups[0].Chef_equipe__c);

        List<Membre_Groupe__c> monomeMembers = [
            SELECT Etudiant__c, Statut__c, Est_Chef__c FROM Membre_Groupe__c WHERE Groupe__c = :monomeGroups[0].Id
        ];
        System.assertEquals(1, monomeMembers.size(), 'Exactly 1 Membre_Groupe__c must be created for Monôme.');
        System.assertEquals(masterStudent.Id, monomeMembers[0].Etudiant__c);
        System.assertEquals('Actif', monomeMembers[0].Statut__c);
        System.assertEquals(true, monomeMembers[0].Est_Chef__c);

        List<PFE__c> monomePfes = [
            SELECT Id, Sujet_PFE__c, Groupe__c, Encadrant__c, Etudiant__c, Statut__c
            FROM PFE__c WHERE Sujet_PFE__c = :monomeSubj.Id
        ];
        System.assertEquals(1, monomePfes.size(), 'Exactly 1 final PFE__c must be created for Monôme.');
        System.assertEquals(monomeGroups[0].Id, monomePfes[0].Groupe__c);
        System.assertEquals(teacher1.Id, monomePfes[0].Encadrant__c);
        System.assertEquals(masterStudent.Id, monomePfes[0].Etudiant__c);
        System.assertEquals('Affecté', monomePfes[0].Statut__c);

        // Verify Binôme created 1 Sujet_PFE__c but 0 Groupe_PFE__c and 0 PFE__c
        Sujet_PFE__c binomeSubj = [
            SELECT Id FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :binomePropId LIMIT 1
        ];
        System.assertEquals(0, [SELECT COUNT() FROM Groupe_PFE__c WHERE Sujet__c = :binomePropId]);
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :binomeSubj.Id]);
    }
}