@IsTest
private class TeamFormationServiceTest {
    private static User createUser(String suffix) {
        String token = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Team',
            LastName = 'Test' + suffix,
            Email = 'team.' + token + '@university.edu',
            Username = 'team.' + token + '@university.edu.test',
            Alias = ('tm' + suffix).left(8),
            TimeZoneSidKey = 'Europe/Paris',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = UserInfo.getProfileId()
        );
        insert u;
        return u;
    }

    private static Map<String, SObject> setupBaseData() {
        User leaderUser = createUser('LDR');
        User mateUser = createUser('MTE');
        User otherMasterUser = createUser('OTH');
        User ingUser = createUser('ING');
        User teacherUser = createUser('TCH');
        User respUser = createUser('RSP');

        Academic_Year__c ay = new Academic_Year__c(
            Name = '2026-2027',
            Start_Date__c = Date.newInstance(2026, 9, 1),
            End_Date__c = Date.newInstance(2027, 6, 30),
            Status__c = 'Active'
        );
        insert ay;

        Sp_cialit__c spec = new Sp_cialit__c(Name = 'Software Engineering');
        insert spec;

        insert new Phase_PFE__c(
            Name = 'Prop Phase',
            Type_Phase__c = PropositionWorkflowService.PHASE_TYPE_PROPOSITION,
            Statut__c = PropositionWorkflowService.PHASE_STATUS_OPEN,
            Date_Debut__c = Date.today().addDays(-2),
            Date_Fin__c = Date.today().addDays(10)
        );

        Enseignant__c teacher = new Enseignant__c(
            Nom__c = 'Prof',
            Prenom__c = 'Karim',
            Matricule__c = 'TCH-TF1',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-3),
            Utilisateur_Salesforce__c = teacherUser.Id
        );
        Enseignant__c respTeacher = new Enseignant__c(
            Nom__c = 'Resp',
            Prenom__c = 'Lina',
            Matricule__c = 'TCH-TF2',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-6),
            Utilisateur_Salesforce__c = respUser.Id
        );
        insert new List<Enseignant__c>{ teacher, respTeacher };

        insert new Responsable_c__c(
            Name = 'Resp LMD TF',
            User__c = respUser.Id,
            Academic_Year__c = ay.Id,
            Type_responsable__c = 'LMD'
        );

        Etudiant__c leader = new Etudiant__c(
            Prenom__c = 'Amine',
            Nom__c = 'Leader',
            Email__c = 'amine.leader@university.edu',
            Matricule__c = 'M-1001',
            Type_Etudiant__c = 'Master',
            Moyenne_M1__c = 15.0,
            Specialite__c = 'Software Engineering',
            Utilisateur_Salesforce__c = leaderUser.Id
        );
        Etudiant__c mate = new Etudiant__c(
            Prenom__c = 'Nadia',
            Nom__c = 'Mate',
            Email__c = 'nadia.mate@university.edu',
            Matricule__c = 'M-1002',
            Type_Etudiant__c = 'Master',
            Moyenne_M1__c = 14.0,
            Specialite__c = 'Software Engineering',
            Utilisateur_Salesforce__c = mateUser.Id
        );
        Etudiant__c otherMaster = new Etudiant__c(
            Prenom__c = 'Sami',
            Nom__c = 'Other',
            Email__c = 'sami.other@university.edu',
            Matricule__c = 'M-1003',
            Type_Etudiant__c = 'Master',
            Moyenne_M1__c = 13.5,
            Specialite__c = 'Software Engineering',
            Utilisateur_Salesforce__c = otherMasterUser.Id
        );
        Etudiant__c ingStudent = new Etudiant__c(
            Prenom__c = 'Yacine',
            Nom__c = 'Ing',
            Email__c = 'yacine.ing@university.edu',
            Matricule__c = 'I-2001',
            Type_Etudiant__c = 'Ingenieur',
            Moyenne_3eme_Annee__c = 14.0,
            Moyenne_4eme_Annee__c = 14.5,
            Specialite__c = 'Software Engineering',
            Utilisateur_Salesforce__c = ingUser.Id
        );
        insert new List<Etudiant__c>{ leader, mate, otherMaster, ingStudent };

        return new Map<String, SObject>{
            'leaderUser' => leaderUser,
            'mateUser' => mateUser,
            'otherMasterUser' => otherMasterUser,
            'ingUser' => ingUser,
            'teacherUser' => teacherUser,
            'respUser' => respUser,
            'teacher' => teacher,
            'spec' => spec,
            'leader' => leader,
            'mate' => mate,
            'otherMaster' => otherMaster,
            'ingStudent' => ingStudent
        };
    }

    private static Sujet_PFE__c approveBinomeProposal(Map<String, SObject> ctx) {
        User leaderUser = (User) ctx.get('leaderUser');
        User teacherUser = (User) ctx.get('teacherUser');
        User respUser = (User) ctx.get('respUser');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');
        Sp_cialit__c spec = (Sp_cialit__c) ctx.get('spec');

        Id propId;
        System.runAs(leaderUser) {
            propId = StudentPortalController.createProposition(
                'Binome AI Subject',
                'Build collaborative AI tool',
                'Apex, LWC, Python',
                spec.Id,
                teacher.Id,
                'classique',
                2
            );
        }
        System.runAs(teacherUser) {
            TeacherPortalController.submitSupervisionDecision(
                propId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'OK'
            );
        }
        System.runAs(respUser) {
            ResponsiblePortalController.submitProposalDecision(
                propId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'Approved'
            );
        }
        return [
            SELECT Id, Name, Statut__c, Proposition_Sujet__c
            FROM Sujet_PFE__c
            WHERE Proposition_Sujet__c = :propId
            LIMIT 1
        ];
    }

    @IsTest
    static void testMonomeAutomaticPfeCreation() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User teacherUser = (User) ctx.get('teacherUser');
        User respUser = (User) ctx.get('respUser');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');
        Sp_cialit__c spec = (Sp_cialit__c) ctx.get('spec');
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');

        Test.startTest();
        Id propId;
        System.runAs(leaderUser) {
            propId = StudentPortalController.createProposition(
                'Monome Cloud Subject',
                'Monome project description',
                'Apex, React',
                spec.Id,
                teacher.Id,
                'classique',
                1
            );
        }
        System.runAs(teacherUser) {
            TeacherPortalController.submitSupervisionDecision(propId, PropositionWorkflowService.DECISION_ACCEPTED, '');
        }
        System.runAs(respUser) {
            ResponsiblePortalController.submitProposalDecision(propId, PropositionWorkflowService.DECISION_ACCEPTED, '');
        }
        Test.stopTest();

        Sujet_PFE__c subj = [SELECT Id, Statut__c, Description__c, Technologies_utilisees__c FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId];
        System.assertEquals('Réservé', subj.Statut__c);
        List<PFE__c> pfes = [SELECT Id, Sujet_PFE__c, Etudiant__c, Groupe__c, Statut__c FROM PFE__c WHERE Sujet_PFE__c = :subj.Id];
        System.assertEquals(1, pfes.size(), 'Monôme must auto-create exactly one PFE__c');
        System.assertEquals(leader.Id, pfes[0].Etudiant__c);
        System.assertEquals('Affecté', pfes[0].Statut__c);

        System.runAs(leaderUser) {
            StudentPortalController.StudentPfeDTO dto = StudentPortalController.getStudentPfeData();
            System.assertEquals(true, dto.hasActivePfe);
            System.assertEquals('Monome Cloud Subject', dto.pfeTitle);
            System.assertEquals('Monome project description', dto.pfeDescription);
            System.assertEquals('Apex, React', dto.pfeTechnologies);
            System.assertEquals(false, dto.canSelectTeamMembers);
        }
    }

    @IsTest
    static void testBinomeInvitationLifecycleAndFinalPfeCreation() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User mateUser = (User) ctx.get('mateUser');
        User otherMasterUser = (User) ctx.get('otherMasterUser');
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');
        Etudiant__c otherMaster = (Etudiant__c) ctx.get('otherMaster');
        Etudiant__c ingStudent = (Etudiant__c) ctx.get('ingStudent');

        Sujet_PFE__c subj = approveBinomeProposal(ctx);
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subj.Id], 'Binôme must NOT create PFE before team is complete');

        Test.startTest();
        System.runAs(leaderUser) {
            StudentPortalController.StudentPfeDTO beforeDto = StudentPortalController.getStudentPfeData();
            System.assertEquals(false, beforeDto.hasActivePfe);
            System.assertEquals(true, beforeDto.canSelectTeamMembers);
            System.assertEquals(subj.Id, beforeDto.confirmedSubjectId);
            System.assertEquals('Build collaborative AI tool', beforeDto.confirmedSubjectDescription);

            // Search excludes self and cross-track student
            List<TeamFormationService.EligibleStudentDTO> found =
                StudentPortalController.searchEligibleTeammates(subj.Id, '');
            Set<Id> foundIds = new Set<Id>();
            for (TeamFormationService.EligibleStudentDTO s : found) {
                foundIds.add(s.id);
            }
            System.assert(foundIds.contains(mate.Id));
            System.assert(!foundIds.contains(leader.Id), 'Leader must be excluded');
            System.assert(!foundIds.contains(ingStudent.Id), 'Cross-track student must be excluded');

            // Cross-track invite rejected
            Boolean crossTrackDenied = false;
            try { StudentPortalController.sendTeamInvitation(subj.Id, ingStudent.Id); }
            catch (AuraHandledException e) { crossTrackDenied = true; }
            System.assert(crossTrackDenied, 'Cross-track invitation must be blocked');

            // Self-invite rejected
            Boolean selfDenied = false;
            try { StudentPortalController.sendTeamInvitation(subj.Id, leader.Id); }
            catch (AuraHandledException e) { selfDenied = true; }
            System.assert(selfDenied, 'Self invitation must be blocked');

            // Send valid invitation to mate
            TeamFormationService.TeamStatusDTO afterInvite =
                StudentPortalController.sendTeamInvitation(subj.Id, mate.Id);
            System.assertEquals(1, afterInvite.activeCount);
            System.assertEquals(1, afterInvite.pendingCount);
            System.assertEquals(0, afterInvite.remainingSlots);

            // Duplicate / over-capacity invite rejected
            Boolean dupDenied = false;
            try { StudentPortalController.sendTeamInvitation(subj.Id, mate.Id); }
            catch (AuraHandledException e) { dupDenied = true; }
            System.assert(dupDenied, 'Duplicate invitation must be blocked');

            Boolean capDenied = false;
            try { StudentPortalController.sendTeamInvitation(subj.Id, otherMaster.Id); }
            catch (AuraHandledException e) { capDenied = true; }
            System.assert(capDenied, 'Exceeding team size must be blocked');
        }

        // Unauthorized user cannot accept or cancel
        Membre_Groupe__c pendingInv = [
            SELECT Id FROM Membre_Groupe__c
            WHERE Etudiant__c = :mate.Id AND Statut__c = 'En attente' LIMIT 1
        ];
        System.runAs(otherMasterUser) {
            Boolean unauthAccept = false;
            try { StudentPortalController.respondToTeamInvitation(pendingInv.Id, true); }
            catch (AuraHandledException e) { unauthAccept = true; }
            System.assert(unauthAccept, 'Unauthorized student cannot accept invitation');

            Boolean unauthCancel = false;
            try { StudentPortalController.cancelTeamInvitation(pendingInv.Id); }
            catch (AuraHandledException e) { unauthCancel = true; }
            System.assert(unauthCancel, 'Non-leader cannot cancel invitation');
        }

        // Still no PFE while invitation is pending
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subj.Id]);

        // Mate rejects -> slot frees up -> leader invites otherMaster -> otherMaster accepts -> PFE created!
        System.runAs(mateUser) {
            StudentPortalController.StudentPfeDTO mateDto = StudentPortalController.getStudentPfeData();
            System.assertEquals(1, mateDto.incomingInvitations.size());
            StudentPortalController.respondToTeamInvitation(pendingInv.Id, false);
        }
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subj.Id], 'Rejected invite must not create PFE');

        System.runAs(leaderUser) {
            StudentPortalController.sendTeamInvitation(subj.Id, otherMaster.Id);
        }
        Membre_Groupe__c secondInv = [
            SELECT Id FROM Membre_Groupe__c
            WHERE Etudiant__c = :otherMaster.Id AND Statut__c = 'En attente' LIMIT 1
        ];
        System.runAs(otherMasterUser) {
            StudentPortalController.respondToTeamInvitation(secondInv.Id, true);
        }
        Test.stopTest();

        List<PFE__c> pfes = [SELECT Id, Sujet_PFE__c, Groupe__c, Etudiant__c, Statut__c FROM PFE__c WHERE Sujet_PFE__c = :subj.Id];
        System.assertEquals(1, pfes.size(), 'Complete Binôme team must create exactly one PFE__c');
        System.assertEquals(leader.Id, pfes[0].Etudiant__c);
        System.assertEquals('Affecté', pfes[0].Statut__c);

        // Both leader and accepted teammate see the exact same authoritative PFE details
        System.runAs(otherMasterUser) {
            StudentPortalController.StudentPfeDTO matePfe = StudentPortalController.getStudentPfeData();
            System.assertEquals(true, matePfe.hasActivePfe);
            System.assertEquals('Binome AI Subject', matePfe.pfeTitle);
            System.assertEquals('Build collaborative AI tool', matePfe.pfeDescription);
            System.assertEquals('Apex, LWC, Python', matePfe.pfeTechnologies);
            System.assertEquals(2, matePfe.pfeMemberNames.size());
        }
    }

    @IsTest
    static void testCancelInvitationAndAlreadyAssignedStudentBlocked() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');
        Etudiant__c otherMaster = (Etudiant__c) ctx.get('otherMaster');

        // Assign mate to another active PFE
        insert new PFE__c(Etudiant__c = mate.Id, Statut__c = 'En cours');

        Sujet_PFE__c subj = approveBinomeProposal(ctx);

        Test.startTest();
        System.runAs(leaderUser) {
            Boolean assignedDenied = false;
            try { StudentPortalController.sendTeamInvitation(subj.Id, mate.Id); }
            catch (AuraHandledException e) { assignedDenied = true; }
            System.assert(assignedDenied, 'Student already assigned to active PFE cannot be invited');

            StudentPortalController.sendTeamInvitation(subj.Id, otherMaster.Id);
            Membre_Groupe__c pending = [
                SELECT Id FROM Membre_Groupe__c WHERE Etudiant__c = :otherMaster.Id AND Statut__c = 'En attente' LIMIT 1
            ];
            TeamFormationService.TeamStatusDTO afterCancel = StudentPortalController.cancelTeamInvitation(pending.Id);
            System.assertEquals(0, afterCancel.pendingCount);
            System.assertEquals(1, afterCancel.remainingSlots);
        }
        Test.stopTest();
    }

    @IsTest
    static void testTeamFormationBlockedBeforeDualApproval() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');

        Sujet_PFE__c unapproved = new Sujet_PFE__c(
            Name = 'Not Approved Yet',
            Description__c = 'Desc',
            Statut__c = 'En attente',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher.Id,
            Etudiant_proposant__c = leader.Id,
            Validation_Encadrant__c = 'En attente',
            D_cision_responsable__c = 'En attente'
        );
        insert unapproved;

        Test.startTest();
        System.runAs(leaderUser) {
            Boolean denied = false;
            try { StudentPortalController.sendTeamInvitation(unapproved.Id, mate.Id); }
            catch (AuraHandledException e) { denied = true; }
            System.assert(denied, 'Team formation must be blocked before dual approval');
        }
        Test.stopTest();
    }

    @IsTest
    static void testPreFormedBinomeGroupAutoCreatesSinglePfeOnDualApproval() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User teacherUser = (User) ctx.get('teacherUser');
        User respUser = (User) ctx.get('respUser');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');
        Sp_cialit__c spec = (Sp_cialit__c) ctx.get('spec');
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');

        Id propId;
        System.runAs(leaderUser) {
            propId = StudentPortalController.createProposition(
                'PreFormed Binome Subject',
                'Desc for preformed binome',
                'Apex, LWC',
                spec.Id,
                teacher.Id,
                'classique',
                2
            );
        }

        // Responsible requests modification so student adds teammate pre-approval via syncProposalGroup()
        System.runAs(respUser) {
            ResponsiblePortalController.submitProposalDecision(
                propId,
                PropositionWorkflowService.DECISION_MODIFICATION,
                'Add your teammate'
            );
        }
        System.runAs(leaderUser) {
            StudentPortalController.updateAndResubmitProposition(
                propId,
                'PreFormed Binome Subject',
                'Desc for preformed binome',
                'Apex, LWC',
                spec.Id,
                2,
                new List<Id>{ mate.Id }
            );
        }

        // Before dual approval, no subject or PFE must exist
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId]);
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c]);

        // First approval only -> still no PFE
        System.runAs(teacherUser) {
            TeacherPortalController.submitSupervisionDecision(
                propId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'OK'
            );
        }
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId]);
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c]);

        Test.startTest();
        System.runAs(respUser) {
            ResponsiblePortalController.submitProposalDecision(
                propId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'Approved'
            );
        }
        // Repeated PFE creation call must remain idempotent
        Sujet_PFE__c subj = [
            SELECT Id, Encadrant__c
            FROM Sujet_PFE__c
            WHERE Proposition_Sujet__c = :propId
            LIMIT 1
        ];
        Groupe_PFE__c grp = [
            SELECT Id, Chef_equipe__c, Nb_Max_Membres__c
            FROM Groupe_PFE__c
            WHERE Sujet__c = :propId
            LIMIT 1
        ];
        Boolean createdAgain = PropositionWorkflowService.createAssignedPfeOnce(
            subj.Id,
            grp.Id,
            subj.Encadrant__c,
            leader.Id
        );
        System.assertEquals(false, createdAgain, 'Idempotent PFE creator must not duplicate PFE');
        Test.stopTest();

        System.assertEquals(2, grp.Nb_Max_Membres__c);
        System.assertEquals(leader.Id, grp.Chef_equipe__c);
        List<Membre_Groupe__c> activeMembers = [
            SELECT Id, Etudiant__c, Est_Chef__c
            FROM Membre_Groupe__c
            WHERE Groupe__c = :grp.Id AND Statut__c = 'Actif'
        ];
        System.assertEquals(2, activeMembers.size(), 'Both leader and teammate must remain active');
        List<PFE__c> pfes = [SELECT Id, Groupe__c, Etudiant__c, Statut__c FROM PFE__c WHERE Sujet_PFE__c = :subj.Id];
        System.assertEquals(1, pfes.size(), 'Exactly one PFE must exist after dual approval');
        System.assertEquals(grp.Id, pfes[0].Groupe__c);
    }

    @IsTest
    static void testIncompletePreFormedGroupDoesNotCreatePfe() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User teacherUser = (User) ctx.get('teacherUser');
        User respUser = (User) ctx.get('respUser');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');
        Sp_cialit__c spec = (Sp_cialit__c) ctx.get('spec');
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');

        Id propId;
        System.runAs(leaderUser) {
            propId = StudentPortalController.createProposition(
                'Incomplete Group Binome',
                'Desc',
                'Apex',
                spec.Id,
                teacher.Id,
                'classique',
                2
            );
        }
        // Pre-create a group with only the leader active (1 of 2)
        Groupe_PFE__c grp = new Groupe_PFE__c(Sujet__c = propId, Chef_equipe__c = leader.Id, Nb_Max_Membres__c = 2);
        insert grp;
        insert new Membre_Groupe__c(
            Groupe__c = grp.Id,
            Etudiant__c = leader.Id,
            Statut__c = 'Actif',
            Est_Chef__c = true,
            Date_Adhesion__c = Date.today()
        );

        Test.startTest();
        System.runAs(teacherUser) {
            TeacherPortalController.submitSupervisionDecision(propId, PropositionWorkflowService.DECISION_ACCEPTED, '');
        }
        System.runAs(respUser) {
            ResponsiblePortalController.submitProposalDecision(propId, PropositionWorkflowService.DECISION_ACCEPTED, '');
        }
        Test.stopTest();

        Sujet_PFE__c subj = [SELECT Id FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId LIMIT 1];
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subj.Id], 'Incomplete Binôme group must not create PFE');
    }

    @IsTest
    static void testNotificationNotDispatchedOnRollbackAndSentOnSuccess() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User mateUser = (User) ctx.get('mateUser');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');

        Sujet_PFE__c subj = approveBinomeProposal(ctx);
        delete [SELECT Id FROM Notification__c];

        Test.startTest();
        // Simulate failure after DML inside sendInvitation -> must rollback and send 0 notifications/emails
        TeamFormationService.simulatePostDmlFailure = true;
        Boolean failedAsExpected = false;
        try {
            System.runAs(leaderUser) {
                StudentPortalController.sendTeamInvitation(subj.Id, mate.Id);
            }
        } catch (AuraHandledException e) {
            failedAsExpected = true;
        } finally {
            TeamFormationService.simulatePostDmlFailure = false;
        }
        System.assert(failedAsExpected);
        System.assertEquals(0, [SELECT COUNT() FROM Membre_Groupe__c WHERE Etudiant__c = :mate.Id]);
        System.assertEquals(0, [SELECT COUNT() FROM Notification__c], 'No notification must be created on rolled-back sendInvitation');
        System.assertEquals(0, Limits.getEmailInvocations(), 'No email must be sent on rolled-back operation');

        // Successful send + accept dispatches notifications
        System.runAs(leaderUser) {
            StudentPortalController.sendTeamInvitation(subj.Id, mate.Id);
        }
        System.assertEquals(1, [SELECT COUNT() FROM Notification__c WHERE Titre__c = 'PFE Team Invitation']);

        Membre_Groupe__c inv = [
            SELECT Id FROM Membre_Groupe__c WHERE Etudiant__c = :mate.Id AND Statut__c = 'En attente' LIMIT 1
        ];
        System.runAs(mateUser) {
            StudentPortalController.respondToTeamInvitation(inv.Id, true);
        }
        Test.stopTest();

        System.assertEquals(1, [SELECT COUNT() FROM Notification__c WHERE Titre__c = 'PFE Team Complete & Project Assigned']);
    }

    @IsTest
    static void testMissingLeaderStudyTrackBlocksInvitation() {
        Map<String, SObject> ctx = setupBaseData();
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');
        Sujet_PFE__c subj = approveBinomeProposal(ctx);

        // Clear leader track directly on DB record and pass caller Etudiant__c without track
        update new Etudiant__c(Id = leader.Id, Type_Etudiant__c = null);
        Etudiant__c leaderWithoutTrack = new Etudiant__c(Id = leader.Id, Type_Etudiant__c = null);

        Test.startTest();
        Boolean blocked = false;
        try {
            TeamFormationService.sendInvitation(leaderWithoutTrack, subj.Id, mate.Id);
        } catch (AuraHandledException e) {
            blocked = true;
        }
        Test.stopTest();

        System.assert(blocked, 'Missing leader academic track must block invitation sending');
        System.assertEquals(0, [SELECT COUNT() FROM Membre_Groupe__c WHERE Etudiant__c = :mate.Id]);
    }

    @IsTest
    static void testRepeatedDualApprovalCreatesExactlyOnePfe() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User teacherUser = (User) ctx.get('teacherUser');
        User respUser = (User) ctx.get('respUser');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');
        Sp_cialit__c spec = (Sp_cialit__c) ctx.get('spec');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');

        Id propId;
        System.runAs(leaderUser) {
            propId = StudentPortalController.createProposition(
                'Repeated Approval Binome',
                'Desc repeated approval',
                'Apex, LWC',
                spec.Id,
                teacher.Id,
                'classique',
                2
            );
        }
        System.runAs(respUser) {
            ResponsiblePortalController.submitProposalDecision(
                propId,
                PropositionWorkflowService.DECISION_MODIFICATION,
                'Add teammate'
            );
        }
        System.runAs(leaderUser) {
            StudentPortalController.updateAndResubmitProposition(
                propId,
                'Repeated Approval Binome',
                'Desc repeated approval',
                'Apex, LWC',
                spec.Id,
                2,
                new List<Id>{ mate.Id }
            );
        }

        Test.startTest();
        System.runAs(teacherUser) {
            TeacherPortalController.submitSupervisionDecision(
                propId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'OK'
            );
        }
        System.runAs(respUser) {
            ResponsiblePortalController.submitProposalDecision(
                propId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'Approved'
            );
        }

        // Repeat teacher approval (idempotent no-op) and repeat responsible approval (blocked)
        System.runAs(teacherUser) {
            TeacherPortalController.submitSupervisionDecision(
                propId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'OK again'
            );
        }
        Boolean secondRespBlocked = false;
        System.runAs(respUser) {
            try {
                ResponsiblePortalController.submitProposalDecision(
                    propId,
                    PropositionWorkflowService.DECISION_ACCEPTED,
                    'Approved again'
                );
            } catch (AuraHandledException e) {
                secondRespBlocked = true;
            }
        }
        System.assert(secondRespBlocked, 'Second Responsible decision must be rejected');
        Test.stopTest();

        List<Sujet_PFE__c> subjects = [SELECT Id FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId];
        System.assertEquals(1, subjects.size(), 'Exactly one Sujet_PFE__c must exist');
        List<PFE__c> pfes = [SELECT Id, Groupe__c FROM PFE__c WHERE Sujet_PFE__c = :subjects[0].Id];
        System.assertEquals(1, pfes.size(), 'Repeated dual approval must produce exactly one PFE__c');
        System.assertEquals(
            2,
            [SELECT COUNT() FROM Membre_Groupe__c WHERE Groupe__c = :pfes[0].Groupe__c AND Statut__c = 'Actif'],
            'Team memberships must not be duplicated'
        );
    }

    @IsTest
    static void testExistingActivePfeMemberBlocksInvitationFinalization() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User mateUser = (User) ctx.get('mateUser');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');

        Sujet_PFE__c subj = approveBinomeProposal(ctx);
        System.runAs(leaderUser) {
            StudentPortalController.sendTeamInvitation(subj.Id, mate.Id);
        }
        Membre_Groupe__c inv = [
            SELECT Id, Statut__c
            FROM Membre_Groupe__c
            WHERE Etudiant__c = :mate.Id AND Statut__c = 'En attente'
            LIMIT 1
        ];
        insert new PFE__c(Etudiant__c = mate.Id, Statut__c = 'En cours');

        Test.startTest();
        Boolean acceptBlocked = false;
        System.runAs(mateUser) {
            try {
                StudentPortalController.respondToTeamInvitation(inv.Id, true);
            } catch (AuraHandledException e) {
                acceptBlocked = true;
            }
        }
        Test.stopTest();

        System.assert(acceptBlocked, 'Accepting invitation with existing active PFE must fail');
        Membre_Groupe__c invAfter = [SELECT Statut__c FROM Membre_Groupe__c WHERE Id = :inv.Id];
        System.assertEquals('En attente', invAfter.Statut__c);
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subj.Id]);
    }

    @IsTest
    static void testExistingActivePfeMemberBlocksPreFormedFinalization() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User teacherUser = (User) ctx.get('teacherUser');
        User respUser = (User) ctx.get('respUser');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');
        Sp_cialit__c spec = (Sp_cialit__c) ctx.get('spec');
        Etudiant__c otherMaster = (Etudiant__c) ctx.get('otherMaster');

        Id preFormedPropId;
        System.runAs(leaderUser) {
            preFormedPropId = StudentPortalController.createProposition(
                'PreFormed Conflict Binome',
                'Desc conflict',
                'Apex',
                spec.Id,
                teacher.Id,
                'classique',
                2
            );
        }
        System.runAs(respUser) {
            ResponsiblePortalController.submitProposalDecision(
                preFormedPropId,
                PropositionWorkflowService.DECISION_MODIFICATION,
                'Add teammate'
            );
        }
        System.runAs(leaderUser) {
            StudentPortalController.updateAndResubmitProposition(
                preFormedPropId,
                'PreFormed Conflict Binome',
                'Desc conflict',
                'Apex',
                spec.Id,
                2,
                new List<Id>{ otherMaster.Id }
            );
        }
        insert new PFE__c(Etudiant__c = otherMaster.Id, Statut__c = 'En cours');

        Test.startTest();
        System.runAs(teacherUser) {
            TeacherPortalController.submitSupervisionDecision(
                preFormedPropId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'OK'
            );
        }
        Boolean finalizationBlocked = false;
        System.runAs(respUser) {
            try {
                ResponsiblePortalController.submitProposalDecision(
                    preFormedPropId,
                    PropositionWorkflowService.DECISION_ACCEPTED,
                    'Approve'
                );
            } catch (AuraHandledException e) {
                finalizationBlocked = true;
            }
        }
        Test.stopTest();

        System.assert(finalizationBlocked, 'Pre-formed Binôme finalization must fail when a member has an active PFE');
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :preFormedPropId]);
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__r.Proposition_Sujet__c = :preFormedPropId]);
    }

    @IsTest
    static void testOverfilledPreFormedGroupRollsBackApproval() {
        Map<String, SObject> ctx = setupBaseData();
        User leaderUser = (User) ctx.get('leaderUser');
        User teacherUser = (User) ctx.get('teacherUser');
        User respUser = (User) ctx.get('respUser');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');
        Sp_cialit__c spec = (Sp_cialit__c) ctx.get('spec');
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');
        Etudiant__c otherMaster = (Etudiant__c) ctx.get('otherMaster');

        Id propId;
        System.runAs(leaderUser) {
            propId = StudentPortalController.createProposition(
                'Overfilled Binome',
                'Desc overfilled',
                'Apex',
                spec.Id,
                teacher.Id,
                'classique',
                2
            );
        }

        // Pre-fill a group with 3 active members (> approved max 2)
        Groupe_PFE__c overfilledGrp = new Groupe_PFE__c(
            Sujet__c = propId,
            Chef_equipe__c = leader.Id,
            Nb_Max_Membres__c = 3
        );
        insert overfilledGrp;
        insert new List<Membre_Groupe__c>{
            new Membre_Groupe__c(Groupe__c = overfilledGrp.Id, Etudiant__c = leader.Id, Statut__c = 'Actif', Est_Chef__c = true, Date_Adhesion__c = Date.today()),
            new Membre_Groupe__c(Groupe__c = overfilledGrp.Id, Etudiant__c = mate.Id, Statut__c = 'Actif', Est_Chef__c = false, Date_Adhesion__c = Date.today()),
            new Membre_Groupe__c(Groupe__c = overfilledGrp.Id, Etudiant__c = otherMaster.Id, Statut__c = 'Actif', Est_Chef__c = false, Date_Adhesion__c = Date.today())
        };

        System.runAs(teacherUser) {
            TeacherPortalController.submitSupervisionDecision(
                propId,
                PropositionWorkflowService.DECISION_ACCEPTED,
                'OK'
            );
        }

        Test.startTest();
        Boolean overfilledBlocked = false;
        System.runAs(respUser) {
            try {
                ResponsiblePortalController.submitProposalDecision(
                    propId,
                    PropositionWorkflowService.DECISION_ACCEPTED,
                    'Approve'
                );
            } catch (AuraHandledException e) {
                overfilledBlocked = true;
            }
        }
        Test.stopTest();

        System.assert(overfilledBlocked, 'Overfilled pre-formed group must block dual-approval finalization');
        proposition_sujet__c propAfter = [
            SELECT Decision_Enseignant__c, Decision_Responsable__c, Type_Sujet__c
            FROM proposition_sujet__c
            WHERE Id = :propId
        ];
        System.assertEquals(PropositionWorkflowService.DECISION_ACCEPTED, propAfter.Decision_Enseignant__c);
        System.assertEquals(PropositionWorkflowService.DECISION_PENDING, propAfter.Decision_Responsable__c, 'Responsible decision must roll back on failure');
        System.assertEquals(PropositionWorkflowService.TYPE_SUJET_IN_REVIEW, propAfter.Type_Sujet__c);
        System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :propId], 'No Sujet_PFE__c must be left behind after rollback');
        System.assertEquals(0, [SELECT COUNT() FROM PFE__c], 'No PFE__c must be created for overfilled group');
    }

    @IsTest
    static void testCancelledPfePermitsReplacementWithoutDeletingHistory() {
        Map<String, SObject> ctx = setupBaseData();
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');
        Etudiant__c mate = (Etudiant__c) ctx.get('mate');
        User leaderUser = (User) ctx.get('leaderUser');
        User mateUser = (User) ctx.get('mateUser');

        Sujet_PFE__c subj = approveBinomeProposal(ctx);
        System.runAs(leaderUser) {
            StudentPortalController.sendTeamInvitation(subj.Id, mate.Id);
        }
        Groupe_PFE__c grp = [SELECT Id FROM Groupe_PFE__c WHERE Sujet__c = :subj.Proposition_Sujet__c LIMIT 1];

        // Historical cancelled PFE linked to the same subject
        PFE__c cancelled = new PFE__c(
            Sujet_PFE__c = subj.Id,
            Groupe__c = grp.Id,
            Etudiant__c = leader.Id,
            Statut__c = 'Annulé'
        );
        insert cancelled;

        Membre_Groupe__c inv = [
            SELECT Id FROM Membre_Groupe__c WHERE Etudiant__c = :mate.Id AND Statut__c = 'En attente' LIMIT 1
        ];

        Test.startTest();
        System.runAs(mateUser) {
            StudentPortalController.respondToTeamInvitation(inv.Id, true);
        }
        // Idempotency still blocks a second active PFE
        Boolean dupCreated = PropositionWorkflowService.createAssignedPfeOnce(
            subj.Id,
            grp.Id,
            null,
            leader.Id
        );
        System.assertEquals(false, dupCreated, 'Second active PFE must still be blocked');
        Test.stopTest();

        List<PFE__c> allForSubject = [SELECT Id, Statut__c FROM PFE__c WHERE Sujet_PFE__c = :subj.Id ORDER BY CreatedDate ASC];
        System.assertEquals(2, allForSubject.size(), 'Historical cancelled PFE must be preserved alongside replacement');
        System.assertEquals('Annulé', allForSubject[0].Statut__c);
        System.assertEquals('Affecté', allForSubject[1].Statut__c);
    }

    @IsTest
    static void testPfeIdempotencyRespectsNullCancelledAndActiveStatuses() {
        Map<String, SObject> ctx = setupBaseData();
        Etudiant__c leader = (Etudiant__c) ctx.get('leader');
        Enseignant__c teacher = (Enseignant__c) ctx.get('teacher');

        Sujet_PFE__c subjNull = new Sujet_PFE__c(
            Name = 'Null Status Subject',
            Description__c = 'Desc',
            Statut__c = 'Réservé',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher.Id,
            Etudiant_proposant__c = leader.Id,
            Validation_Encadrant__c = 'Approuvé',
            D_cision_responsable__c = 'Accepté'
        );
        Sujet_PFE__c subjCancelled = new Sujet_PFE__c(
            Name = 'Cancelled Status Subject',
            Description__c = 'Desc',
            Statut__c = 'Réservé',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher.Id
        );
        insert new List<Sujet_PFE__c>{ subjNull, subjCancelled };

        // 1. Null Statut__c PFE must block duplicate PFE creation
        PFE__c nullStatusPfe = new PFE__c(
            Sujet_PFE__c = subjNull.Id,
            Etudiant__c = leader.Id,
            Statut__c = null
        );
        insert nullStatusPfe;
        System.assertEquals(null, [SELECT Statut__c FROM PFE__c WHERE Id = :nullStatusPfe.Id].Statut__c);

        // 2. Cancelled ('Annulé') PFE must allow replacement, then non-cancelled must block duplicate
        PFE__c cancelledPfe = new PFE__c(
            Sujet_PFE__c = subjCancelled.Id,
            Etudiant__c = leader.Id,
            Statut__c = 'Annulé'
        );
        insert cancelledPfe;

        Test.startTest();
        Boolean createdOverNull = PropositionWorkflowService.createAssignedPfeOnce(
            subjNull.Id,
            null,
            teacher.Id,
            leader.Id
        );
        Boolean createdOverCancelled = PropositionWorkflowService.createAssignedPfeOnce(
            subjCancelled.Id,
            null,
            teacher.Id,
            leader.Id
        );
        Boolean createdOverActive = PropositionWorkflowService.createAssignedPfeOnce(
            subjCancelled.Id,
            null,
            teacher.Id,
            leader.Id
        );
        Test.stopTest();

        System.assertEquals(false, createdOverNull, 'PFE with null Statut__c must block duplicate PFE creation');
        System.assertEquals(1, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subjNull.Id]);

        System.assertEquals(true, createdOverCancelled, 'Cancelled PFE must not block replacement PFE creation');
        System.assertEquals(false, createdOverActive, 'Non-cancelled PFE must block duplicate PFE creation');
        System.assertEquals(2, [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subjCancelled.Id]);
    }
}
