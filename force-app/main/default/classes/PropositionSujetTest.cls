@IsTest
private class PropositionSujetTest {
  private static User createStandardUser(String aliasTag) {
    Profile stdProfile = [
      SELECT Id
      FROM Profile
      WHERE Name = 'Standard User'
      LIMIT 1
    ];
    String uniq =
      aliasTag + String.valueOf(Math.abs(Crypto.getRandomInteger())).left(6);
    User u = new User(
      Alias = uniq.left(8),
      Email = uniq + '@test.pfe.edu',
      EmailEncodingKey = 'UTF-8',
      LastName = 'User_' + aliasTag,
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = stdProfile.Id,
      TimeZoneSidKey = 'Europe/Paris',
      UserName = uniq + '@test.pfe.edu'
    );
    insert u;
    return u;
  }

  private class TestFixtures {
    public User studentUser;
    public User otherStudentUser;
    public User teacherUser;
    public User teacher2User;
    public User lmdRespUser;
    public User ingRespUser;
    public Etudiant__c student;
    public Etudiant__c otherStudent;
    public Enseignant__c teacher;
    public Enseignant__c teacher2;
  }

  private static TestFixtures setupFixtures() {
    TestFixtures fx = new TestFixtures();
    fx.studentUser = createStandardUser('STU1');
    fx.otherStudentUser = createStandardUser('STU2');
    fx.teacherUser = createStandardUser('TCH1');
    fx.teacher2User = createStandardUser('TCH2');
    fx.lmdRespUser = createStandardUser('RLMD');
    fx.ingRespUser = createStandardUser('RING');

    Sp_cialit__c specSe = new Sp_cialit__c(Name = 'Software Engineering');
    Sp_cialit__c specNet = new Sp_cialit__c(Name = 'Networks');
    insert new List<Sp_cialit__c>{ specSe, specNet };

    fx.student = new Etudiant__c(
      Prenom__c = 'Ali',
      Nom__c = 'Ben',
      Email__c = 'ali.ben@univ.edu',
      Matricule__c = 'MAT-IND-1',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14.5,
      Sp_cialit__c = specSe.Id,
      Specialite__c = 'Software Engineer',
      Utilisateur_Salesforce__c = fx.studentUser.Id
    );
    fx.otherStudent = new Etudiant__c(
      Prenom__c = 'Sara',
      Nom__c = 'Khelifi',
      Email__c = 'sara.k@univ.edu',
      Matricule__c = 'MAT-IND-2',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 14.0,
      Moyenne_4eme_Annee__c = 15.0,
      Sp_cialit__c = specNet.Id,
      Specialite__c = 'Networks',
      Utilisateur_Salesforce__c = fx.otherStudentUser.Id
    );
    insert new List<Etudiant__c>{ fx.student, fx.otherStudent };

    fx.teacher = new Enseignant__c(
      Prenom__c = 'Karim',
      Nom__c = 'Mansouri',
      Matricule__c = 'ENS-IND-1',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-5),
      Email__c = 'karim.m@univ.edu',
      Utilisateur_Salesforce__c = fx.teacherUser.Id
    );
    fx.teacher2 = new Enseignant__c(
      Prenom__c = 'Nadia',
      Nom__c = 'Ziane',
      Matricule__c = 'ENS-IND-2',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-8),
      Email__c = 'nadia.z@univ.edu',
      Utilisateur_Salesforce__c = fx.teacher2User.Id
    );
    Enseignant__c lmdEns = new Enseignant__c(
      Prenom__c = 'LMD',
      Nom__c = 'Resp',
      Matricule__c = 'ENS-RLMD',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-10),
      Utilisateur_Salesforce__c = fx.lmdRespUser.Id
    );
    Enseignant__c ingEns = new Enseignant__c(
      Prenom__c = 'ING',
      Nom__c = 'Resp',
      Matricule__c = 'ENS-RING',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-10),
      Utilisateur_Salesforce__c = fx.ingRespUser.Id
    );
    insert new List<Enseignant__c>{ fx.teacher, fx.teacher2, lmdEns, ingEns };

    Academic_Year__c ay = new Academic_Year__c(
      Name = '2025-2026',
      Start_Date__c = Date.newInstance(2025, 9, 1),
      End_Date__c = Date.newInstance(2026, 6, 30),
      Status__c = 'Active'
    );
    insert ay;

    insert new List<Responsable_c__c>{
      new Responsable_c__c(
        User__c = fx.lmdRespUser.Id,
        Type_responsable__c = 'LMD',
        Academic_Year__c = ay.Id
      ),
      new Responsable_c__c(
        User__c = fx.ingRespUser.Id,
        Type_responsable__c = 'INGENIEUR',
        Academic_Year__c = ay.Id
      )
    };

    System.runAs(new User(Id = UserInfo.getUserId())) {
      PermissionSet testPs = new PermissionSet(
        Name = 'Test_IndPfe_' +
          String.valueOf(Math.abs(Crypto.getRandomInteger())).left(6),
        Label = 'Test Ind PFE'
      );
      insert testPs;
      insert new List<ObjectPermissions>{
        new ObjectPermissions(
          ParentId = testPs.Id,
          SobjectType = 'Etudiant__c',
          PermissionsRead = true
        ),
        new ObjectPermissions(
          ParentId = testPs.Id,
          SobjectType = 'Enseignant__c',
          PermissionsRead = true
        ),
        new ObjectPermissions(
          ParentId = testPs.Id,
          SobjectType = 'Responsable_c__c',
          PermissionsRead = true
        ),
        new ObjectPermissions(
          ParentId = testPs.Id,
          SobjectType = 'Sujet_PFE__c',
          PermissionsRead = true,
          PermissionsCreate = true,
          PermissionsEdit = true
        )
      };
      insert new List<FieldPermissions>{
        new FieldPermissions(
          ParentId = testPs.Id,
          SobjectType = 'Sujet_PFE__c',
          Field = 'Sujet_PFE__c.Validation_Encadrant__c',
          PermissionsRead = true,
          PermissionsEdit = false
        ),
        new FieldPermissions(
          ParentId = testPs.Id,
          SobjectType = 'Sujet_PFE__c',
          Field = 'Sujet_PFE__c.D_cision_responsable__c',
          PermissionsRead = true,
          PermissionsEdit = false
        ),
        new FieldPermissions(
          ParentId = testPs.Id,
          SobjectType = 'Sujet_PFE__c',
          Field = 'Sujet_PFE__c.Commentaire_responsable__c',
          PermissionsRead = true,
          PermissionsEdit = false
        ),
        new FieldPermissions(
          ParentId = testPs.Id,
          SobjectType = 'Sujet_PFE__c',
          Field = 'Sujet_PFE__c.Probl_matique_du_sujet__c',
          PermissionsRead = true,
          PermissionsEdit = false
        )
      };
      insert new List<PermissionSetAssignment>{
        new PermissionSetAssignment(
          AssigneeId = fx.studentUser.Id,
          PermissionSetId = testPs.Id
        ),
        new PermissionSetAssignment(
          AssigneeId = fx.otherStudentUser.Id,
          PermissionSetId = testPs.Id
        ),
        new PermissionSetAssignment(
          AssigneeId = fx.teacherUser.Id,
          PermissionSetId = testPs.Id
        ),
        new PermissionSetAssignment(
          AssigneeId = fx.teacher2User.Id,
          PermissionSetId = testPs.Id
        ),
        new PermissionSetAssignment(
          AssigneeId = fx.lmdRespUser.Id,
          PermissionSetId = testPs.Id
        ),
        new PermissionSetAssignment(
          AssigneeId = fx.ingRespUser.Id,
          PermissionSetId = testPs.Id
        )
      };
    }
    return fx;
  }

  private static Id createStudentProposal(TestFixtures fx, String title) {
    Map<String, Object> res;
    System.runAs(fx.studentUser) {
      res = PropositionSujetController.creerProposition(
        title,
        'Detailed description for ' + title,
        'Objectives',
        'Problem statement',
        'Apex, LWC',
        'Software Engineer',
        fx.teacher.Id
      );
    }
    System.assertEquals(
      true,
      res.get('ok'),
      'Creation should succeed: ' + res.get('message')
    );
    return (Id) res.get('sujetId');
  }

  @IsTest
  static void testCreateProposalAndSingleActiveRestriction() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'AI Anomaly Detector');

    Sujet_PFE__c s = [
      SELECT
        Statut__c,
        Validation_Encadrant__c,
        D_cision_responsable__c,
        Type_de_proposition__c,
        Etudiant_proposant__c,
        Encadrant__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('En attente', s.Statut__c);
    System.assertEquals('En attente', s.Validation_Encadrant__c);
    System.assertEquals('En attente', s.D_cision_responsable__c);
    System.assertEquals('Étudiant', s.Type_de_proposition__c);
    System.assertEquals(fx.student.Id, s.Etudiant_proposant__c);
    System.assertEquals(fx.teacher.Id, s.Encadrant__c);

    // Second active proposal must be blocked
    System.runAs(fx.studentUser) {
      Map<String, Object> second = PropositionSujetController.creerProposition(
        'Second Proposal',
        'Desc',
        'Obj',
        'Prob',
        'Java',
        'Software Engineer',
        fx.teacher.Id
      );
      System.assertEquals(false, second.get('ok'));
      System.assertEquals(
        'Vous avez déjà une proposition active.',
        second.get('message')
      );
    }
  }

  @IsTest
  static void testTeacherFirstThenResponsibleApproval() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Teacher First Flow');

    // 1. Teacher approves while Responsible is still pending -> NOT Disponible, NO PFE__c
    System.runAs(fx.teacherUser) {
      Map<String, Object> tRes = PropositionSujetController.enseignantAccepte(
        sujetId
      );
      System.assertEquals(true, tRes.get('ok'));
    }

    Sujet_PFE__c afterTeacher = [
      SELECT Statut__c, Validation_Encadrant__c, D_cision_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('Approuvé', afterTeacher.Validation_Encadrant__c);
    System.assertEquals('En attente', afterTeacher.D_cision_responsable__c);
    System.assertEquals('En attente', afterTeacher.Statut__c);
    System.assertEquals(
      0,
      [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :sujetId]
    );

    // 2. Responsible approves second -> Statut__c = Disponible, NO PFE__c created
    System.runAs(fx.lmdRespUser) {
      Map<String, Object> rRes = PropositionSujetController.responsableAccepte(
        sujetId
      );
      System.assertEquals(true, rRes.get('ok'));
    }

    Sujet_PFE__c afterBoth = [
      SELECT Statut__c, Validation_Encadrant__c, D_cision_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('Disponible', afterBoth.Statut__c);
    System.assertEquals(
      0,
      [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :sujetId]
    );

    // 3. Repeated approvals still do NOT create PFE__c records
    System.runAs(fx.lmdRespUser) {
      PropositionSujetController.responsableAccepte(sujetId);
    }
    System.runAs(fx.teacherUser) {
      PropositionSujetController.enseignantAccepte(sujetId);
    }
    System.assertEquals(
      0,
      [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :sujetId]
    );
  }

  @IsTest
  static void testResponsibleFirstThenTeacherApproval() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Responsible First Flow');

    // 1. Responsible approves while Teacher is pending -> NOT Disponible, NO PFE__c
    System.runAs(fx.lmdRespUser) {
      Map<String, Object> rRes = PropositionSujetController.responsableAccepte(
        sujetId
      );
      System.assertEquals(true, rRes.get('ok'));
    }

    Sujet_PFE__c afterResp = [
      SELECT Statut__c, Validation_Encadrant__c, D_cision_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('En attente', afterResp.Validation_Encadrant__c);
    System.assertEquals('Accepté', afterResp.D_cision_responsable__c);
    System.assertEquals('En attente', afterResp.Statut__c);
    System.assertEquals(
      0,
      [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :sujetId]
    );

    // 2. Teacher approves second -> Statut__c = Disponible, NO PFE__c created
    System.runAs(fx.teacherUser) {
      Map<String, Object> tRes = PropositionSujetController.enseignantAccepte(
        sujetId
      );
      System.assertEquals(true, tRes.get('ok'));
    }

    Sujet_PFE__c afterBoth = [
      SELECT Statut__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('Disponible', afterBoth.Statut__c);
    System.assertEquals(
      0,
      [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :sujetId]
    );
  }

  @IsTest
  static void testRefusalsPreventFinalApprovalAndAllowSupervisorChange() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Supervisor Change Flow');

    // Responsible approves, then Teacher refuses -> Refusé, NO PFE__c
    System.runAs(fx.lmdRespUser) {
      PropositionSujetController.responsableAccepte(sujetId);
    }
    System.runAs(fx.teacherUser) {
      Map<String, Object> refRes = PropositionSujetController.enseignantRefuse(
        sujetId,
        'Indisponible'
      );
      System.assertEquals(true, refRes.get('ok'));
    }

    Sujet_PFE__c afterRefuse = [
      SELECT Statut__c, Validation_Encadrant__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('Refusé', afterRefuse.Statut__c);
    System.assertEquals('Refusé', afterRefuse.Validation_Encadrant__c);
    System.assertEquals(
      0,
      [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :sujetId]
    );

    // Student changes supervisor after teacher refusal -> resets to En attente
    System.runAs(fx.studentUser) {
      Map<String, Object> chgRes = PropositionSujetController.changerEnseignant(
        sujetId,
        fx.teacher2.Id
      );
      System.assertEquals(true, chgRes.get('ok'));
    }

    Sujet_PFE__c afterChange = [
      SELECT Encadrant__c, Validation_Encadrant__c, Statut__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals(fx.teacher2.Id, afterChange.Encadrant__c);
    System.assertEquals('En attente', afterChange.Validation_Encadrant__c);
    System.assertEquals('En attente', afterChange.Statut__c);

    // New supervisor approves -> now both approved -> Disponible, NO PFE__c
    System.runAs(fx.teacher2User) {
      PropositionSujetController.enseignantAccepte(sujetId);
    }
    System.assertEquals(
      'Disponible',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :sujetId].Statut__c
    );
    System.assertEquals(
      0,
      [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :sujetId]
    );
  }

  @IsTest
  static void testResponsibleRefusalBlocksPfeCreation() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Responsible Refusal');

    System.runAs(fx.teacherUser) {
      PropositionSujetController.enseignantAccepte(sujetId);
    }
    System.runAs(fx.lmdRespUser) {
      Map<String, Object> rRes = PropositionSujetController.responsableRefuse(
        sujetId,
        'Hors périmètre'
      );
      System.assertEquals(true, rRes.get('ok'));
    }

    Sujet_PFE__c s = [
      SELECT Statut__c, D_cision_responsable__c, Commentaire_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('Refusé', s.Statut__c);
    System.assertEquals('Refusé', s.D_cision_responsable__c);
    System.assertEquals('Hors périmètre', s.Commentaire_responsable__c);
    System.assertEquals(
      0,
      [SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :sujetId]
    );
  }

  @IsTest
  static void testModificationRequestAndStudentResubmission() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Initial Title');

    System.runAs(fx.lmdRespUser) {
      Map<String, Object> modRes = PropositionSujetController.responsableDemandeModification(
        sujetId,
        'Préciser les objectifs'
      );
      System.assertEquals(true, modRes.get('ok'));
    }

    Sujet_PFE__c afterModReq = [
      SELECT Statut__c, D_cision_responsable__c, Commentaire_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('Modification demandée', afterModReq.Statut__c);
    System.assertEquals(
      'Modification demandée',
      afterModReq.D_cision_responsable__c
    );

    System.runAs(fx.studentUser) {
      Map<String, Object> updRes = PropositionSujetController.modifierProposition(
        sujetId,
        'Updated Title',
        'Updated description',
        'Updated objectives',
        'Updated problem',
        'Apex, LWC, Jest'
      );
      System.assertEquals(true, updRes.get('ok'));
    }

    Sujet_PFE__c afterResubmit = [
      SELECT Name, Statut__c, D_cision_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
    ];
    System.assertEquals('Updated Title', afterResubmit.Name);
    System.assertEquals('En attente', afterResubmit.Statut__c);
    System.assertEquals('En attente', afterResubmit.D_cision_responsable__c);
  }

  @IsTest
  static void testAuthorizationAndTrackIsolation() {
    TestFixtures fx = setupFixtures();
    Id lmdSujetId = createStudentProposal(fx, 'LMD Proposal');

    // Other student cannot modify or change supervisor
    System.runAs(fx.otherStudentUser) {
      Map<String, Object> modFail = PropositionSujetController.modifierProposition(
        lmdSujetId,
        'Hack',
        'Hack',
        'Hack',
        'Hack',
        'Hack'
      );
      System.assertEquals(false, modFail.get('ok'));
    }

    // Wrong teacher cannot accept or refuse
    System.runAs(fx.teacher2User) {
      Map<String, Object> tFail = PropositionSujetController.enseignantAccepte(
        lmdSujetId
      );
      System.assertEquals(false, tFail.get('ok'));
    }

    // INGENIEUR responsible cannot see or approve LMD proposal
    System.runAs(fx.ingRespUser) {
      List<Sujet_PFE__c> ingList = PropositionSujetController.toutesPropositions(
        ''
      );
      System.assertEquals(0, ingList.size());
      Map<String, Object> ingFail = PropositionSujetController.responsableAccepte(
        lmdSujetId
      );
      System.assertEquals(false, ingFail.get('ok'));
    }

    // LMD responsible sees it
    System.runAs(fx.lmdRespUser) {
      List<Sujet_PFE__c> lmdList = PropositionSujetController.toutesPropositions(
        ''
      );
      System.assertEquals(1, lmdList.size());
    }
  }

  @IsTest
  static void testDashboardSupervisorsAndErrorPaths() {
    TestFixtures fx = setupFixtures();

    System.runAs(fx.studentUser) {
      List<Enseignant__c> supervisors = PropositionSujetController.listeEnseignants();
      System.assert(supervisors.size() >= 2);

      Map<String, Object> dashBefore = PropositionSujetController.etudiantDashboard();
      System.assertEquals(true, dashBefore.get('ok'));
      System.assertEquals(null, dashBefore.get('propositionActive'));

      // Missing supervisor error
      Map<String, Object> badCreate = PropositionSujetController.creerProposition(
        'No Supervisor',
        'Desc',
        'Obj',
        'Prob',
        'Apex',
        null,
        null
      );
      System.assertEquals(false, badCreate.get('ok'));
    }

    Id sujetId = createStudentProposal(fx, 'Dashboard Subject');

    System.runAs(fx.studentUser) {
      Map<String, Object> dashWithProp = PropositionSujetController.etudiantDashboard();
      System.assertEquals(true, dashWithProp.get('ok'));
      System.assertNotEquals(null, dashWithProp.get('propositionActive'));

      // Cannot change supervisor while pending
      Map<String, Object> badChange = PropositionSujetController.changerEnseignant(
        sujetId,
        fx.teacher2.Id
      );
      System.assertEquals(false, badChange.get('ok'));
    }

    System.runAs(fx.teacherUser) {
      List<Sujet_PFE__c> requests = PropositionSujetController.demandesEnseignant();
      System.assertEquals(1, requests.size());
      System.assertEquals(sujetId, requests[0].Id);
      PropositionSujetController.enseignantAccepte(sujetId);
    }

    System.runAs(fx.lmdRespUser) {
      PropositionSujetController.responsableAccepte(sujetId);
    }

    System.runAs(fx.studentUser) {
      Map<String, Object> dashAfter = PropositionSujetController.etudiantDashboard();
      System.assertEquals(true, dashAfter.get('ok'));
      Sujet_PFE__c prop = (Sujet_PFE__c) dashAfter.get('propositionActive');
      System.assertNotEquals(null, prop);
      System.assertEquals('Disponible', prop.Statut__c);
    }

    // Unlinked user hits error paths cleanly
    User plainUser = createStandardUser('PLN1');
    System.runAs(plainUser) {
      Map<String, Object> dashErr = PropositionSujetController.etudiantDashboard();
      System.assertEquals(false, dashErr.get('ok'));
      System.assertEquals(
        0,
        PropositionSujetController.demandesEnseignant().size()
      );
      System.assertEquals(
        false,
        PropositionSujetController.enseignantRefuse(sujetId, 'No').get('ok')
      );
      System.assertEquals(
        false,
        PropositionSujetController.responsableRefuse(sujetId, 'No').get('ok')
      );
      System.assertEquals(
        false,
        PropositionSujetController.responsableDemandeModification(sujetId, 'No')
          .get('ok')
      );
      Boolean threw = false;
      try {
        PropositionSujetController.toutesPropositions('');
      } catch (AuraHandledException ex) {
        threw = true;
      }
      System.assertEquals(true, threw);
    }
  }

  @IsTest
  static void testTeacherRefusalDashboardAndSupervisorChangeSequence() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Dashboard Refusal Flow');

    System.runAs(fx.teacherUser) {
      Map<String, Object> refRes = PropositionSujetController.enseignantRefuse(
        sujetId,
        'Planning complet'
      );
      System.assertEquals(true, refRes.get('ok'));
    }

    System.runAs(fx.studentUser) {
      Map<String, Object> dash = PropositionSujetController.etudiantDashboard();
      System.assertEquals(true, dash.get('ok'));
      Sujet_PFE__c activeProp = (Sujet_PFE__c) dash.get('propositionActive');
      System.assertNotEquals(
        null,
        activeProp,
        'Teacher-refused proposal must remain retrievable in etudiantDashboard.'
      );
      System.assertEquals(sujetId, activeProp.Id);
      System.assertEquals('Refusé', activeProp.Validation_Encadrant__c);
      System.assertNotEquals('Refusé', activeProp.D_cision_responsable__c);

      // Single-active-proposal restriction must block creating a second proposal
      Map<String, Object> dupCreate = PropositionSujetController.creerProposition(
        'Second Proposal Blocked',
        'Desc',
        'Obj',
        'Prob',
        'Apex',
        'Software Engineer',
        fx.teacher2.Id
      );
      System.assertEquals(false, dupCreate.get('ok'));

      // Student changes supervisor on the existing proposal
      Map<String, Object> chgRes = PropositionSujetController.changerEnseignant(
        sujetId,
        fx.teacher2.Id
      );
      System.assertEquals(true, chgRes.get('ok'));

      // Single-active-proposal restriction still blocks creating a second proposal
      Map<String, Object> dupAfterChange = PropositionSujetController.creerProposition(
        'Third Proposal Blocked',
        'Desc',
        'Obj',
        'Prob',
        'Apex',
        'Software Engineer',
        fx.teacher.Id
      );
      System.assertEquals(false, dupAfterChange.get('ok'));
    }

    List<Sujet_PFE__c> studentProps = [
      SELECT Id, Encadrant__c, Validation_Encadrant__c, Statut__c
      FROM Sujet_PFE__c
      WHERE Etudiant_proposant__c = :fx.student.Id
    ];
    System.assertEquals(
      1,
      studentProps.size(),
      'Existing proposal should be updated without creating a second proposal.'
    );
    System.assertEquals(fx.teacher2.Id, studentProps[0].Encadrant__c);
    System.assertEquals('En attente', studentProps[0].Validation_Encadrant__c);
    System.assertEquals('En attente', studentProps[0].Statut__c);
  }

  @IsTest
  static void testTeacherRefusalNotificationCommentAndResponsibleRejection() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Notification Comment Flow');

    // Non-blank teacher refusal comment reaches Notification__c.Message__c
    System.runAs(fx.teacherUser) {
      Map<String, Object> refRes = PropositionSujetController.enseignantRefuse(
        sujetId,
        'Sujet hors spécialité'
      );
      System.assertEquals(true, refRes.get('ok'));
    }

    List<Notification__c> afterCustom = [
      SELECT Titre__c, Message__c
      FROM Notification__c
      WHERE Destinataire__c = :fx.studentUser.Id
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];
    System.assertEquals(1, afterCustom.size());
    System.assertEquals('Sujet hors spécialité', afterCustom[0].Message__c);

    // Change supervisor, then blank refusal comment falls back to default message
    System.runAs(fx.studentUser) {
      System.assertEquals(
        true,
        PropositionSujetController.changerEnseignant(sujetId, fx.teacher2.Id)
          .get('ok')
      );
    }
    System.runAs(fx.teacher2User) {
      Map<String, Object> blankRef = PropositionSujetController.enseignantRefuse(
        sujetId,
        '   '
      );
      System.assertEquals(true, blankRef.get('ok'));
    }

    List<Notification__c> afterBlank = [
      SELECT Titre__c, Message__c
      FROM Notification__c
      WHERE Destinataire__c = :fx.studentUser.Id AND Id != :afterCustom[0].Id
      ORDER BY CreatedDate DESC, Id DESC
      LIMIT 1
    ];
    System.assertEquals(
      'L\'enseignant a refusé votre demande d\'encadrement.',
      afterBlank[0].Message__c
    );

    // Responsible rejection must NOT be treated as an active proposal
    System.runAs(fx.lmdRespUser) {
      System.assertEquals(
        true,
        PropositionSujetController.responsableRefuse(sujetId, 'Hors périmètre')
          .get('ok')
      );
    }
    System.runAs(fx.studentUser) {
      Map<String, Object> dash = PropositionSujetController.etudiantDashboard();
      System.assertEquals(true, dash.get('ok'));
      System.assertEquals(
        null,
        dash.get('propositionActive'),
        'Responsible-rejected proposal must not be returned as active.'
      );
    }
  }

  @IsTest
  static void testResponsibleNotificationSecurityAndIsolation() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Responsible Notif Isolation');

    // Cross-track ING Responsible cannot evaluate LMD student proposal or create notifications
    System.runAs(fx.ingRespUser) {
      Map<String, Object> denied = PropositionSujetController.responsableDemandeModification(
        sujetId,
        'Unauthorized cross-track comment'
      );
      System.assertEquals(false, denied.get('ok'));
    }
    System.assertEquals(
      0,
      [
        SELECT COUNT()
        FROM Notification__c
        WHERE Destinataire__c = :fx.studentUser.Id
      ],
      'Unauthorized Responsible must not create notifications.'
    );

    // Authorized LMD Responsible creates notification strictly for proposal student
    System.runAs(fx.lmdRespUser) {
      Map<String, Object> modRes = PropositionSujetController.responsableDemandeModification(
        sujetId,
        'Préciser la méthodologie.'
      );
      System.assertEquals(true, modRes.get('ok'));
    }

    List<Notification__c> notifs = [
      SELECT Destinataire__c, Titre__c, Message__c
      FROM Notification__c
      WHERE Destinataire__c = :fx.studentUser.Id
    ];
    System.assertEquals(1, notifs.size());
    System.assertEquals(fx.studentUser.Id, notifs[0].Destinataire__c);
    System.assertEquals('Préciser la méthodologie.', notifs[0].Message__c);
  }

  @IsTest
  static void testSubmissionNotifiesTeacherAndMatchingResponsible() {
    TestFixtures fx = setupFixtures();
    Id sujetId = createStudentProposal(fx, 'Notif Routing Subject');

    List<Notification__c> teacherNotifs = [
      SELECT Destinataire__c, Titre__c, Type_Notification__c, Lien_Record__c
      FROM Notification__c
      WHERE Destinataire__c = :fx.teacherUser.Id
    ];
    System.assertEquals(
      1,
      teacherNotifs.size(),
      'Selected teacher must receive a notification on student submission.'
    );
    System.assertEquals('Sujet', teacherNotifs[0].Type_Notification__c);
    System.assertEquals(
      '/plateformePfe/student-supervision-requests?recordId=' + sujetId,
      teacherNotifs[0].Lien_Record__c
    );

    List<Notification__c> lmdRespNotifs = [
      SELECT Destinataire__c, Titre__c, Type_Notification__c, Lien_Record__c
      FROM Notification__c
      WHERE Destinataire__c = :fx.lmdRespUser.Id
    ];
    System.assertEquals(
      1,
      lmdRespNotifs.size(),
      'Track-matching LMD responsible must receive a notification on student submission.'
    );
    System.assertEquals('Sujet', lmdRespNotifs[0].Type_Notification__c);
    System.assertEquals(
      '/plateformePfe/responsible-proposals?recordId=' + sujetId,
      lmdRespNotifs[0].Lien_Record__c
    );

    System.assertEquals(
      0,
      [
        SELECT COUNT()
        FROM Notification__c
        WHERE Destinataire__c = :fx.ingRespUser.Id
      ],
      'Other-track ING responsible must not receive a notification for an LMD proposal.'
    );

    System.runAs(fx.teacherUser) {
      Map<String, Object> tRes = PropositionSujetController.enseignantAccepte(
        sujetId
      );
      System.assertEquals(true, tRes.get('ok'));
    }
    List<Notification__c> studentNotifs = [
      SELECT Destinataire__c, Type_Notification__c, Lien_Record__c
      FROM Notification__c
      WHERE Destinataire__c = :fx.studentUser.Id
    ];
    System.assertEquals(
      1,
      studentNotifs.size(),
      'Student must be notified when teacher approves.'
    );
    System.assertEquals('Sujet', studentNotifs[0].Type_Notification__c);
    System.assertEquals(
      '/plateformePfe/student-proposals?recordId=' + sujetId,
      studentNotifs[0].Lien_Record__c
    );
  }

  @IsTest
  static void testStudentSpecialtyEnforcedFromLookupAndMissingBlocked() {
    TestFixtures fx = setupFixtures();

    // Case B: Lookup populated, legacy Text contains a different specialization
    fx.student.Specialite__c = 'Networks';
    update fx.student;

    Etudiant__c reloadedStudent = [
      SELECT Id, Sp_cialit__c, Sp_cialit__r.Name
      FROM Etudiant__c
      WHERE Id = :fx.student.Id
    ];
    System.assertEquals(
      'Software Engineering',
      reloadedStudent.Sp_cialit__r.Name,
      'Lookup must not be overwritten by conflicting Specialite__c.'
    );

    Map<String, Object> res;
    System.runAs(fx.studentUser) {
      res = PropositionSujetController.creerProposition(
        'Enforced Specialty Proposal',
        'Desc',
        'Obj',
        'Prob',
        'Apex',
        'Security',
        fx.teacher.Id
      );
    }
    System.assertEquals(
      true,
      res.get('ok'),
      'Proposal creation should succeed.'
    );
    Sujet_PFE__c created = [
      SELECT Specialite__c
      FROM Sujet_PFE__c
      WHERE Id = :(Id) res.get('sujetId')
    ];
    System.assertEquals(
      'Software Engineer',
      created.Specialite__c,
      'Server must derive specialty from Sp_cialit__r.Name and ignore client/legacy values.'
    );

    // Case C: Lookup null, legacy Text = 'Networks' -> trigger must NOT populate Lookup; proposal blocked
    fx.otherStudent.Sp_cialit__c = null;
    fx.otherStudent.Specialite__c = 'Networks';
    update fx.otherStudent;

    Etudiant__c reloadedOther = [
      SELECT Id, Sp_cialit__c, Specialite__c
      FROM Etudiant__c
      WHERE Id = :fx.otherStudent.Id
    ];
    System.assertEquals(
      null,
      reloadedOther.Sp_cialit__c,
      'Trigger must not populate Sp_cialit__c from Specialite__c = Networks.'
    );

    Map<String, Object> blockedRes;
    System.runAs(fx.otherStudentUser) {
      blockedRes = PropositionSujetController.creerProposition(
        'Blocked Missing Specialty',
        'Desc',
        'Obj',
        'Prob',
        'Apex',
        'Networks',
        fx.teacher.Id
      );
    }
    System.assertEquals(
      false,
      blockedRes.get('ok'),
      'Proposal creation must be blocked when Sp_cialit__c is null even if Specialite__c is Networks.'
    );

    // Case E: Updating an unrelated field while Lookup is null and Text is recognized keeps Lookup null
    fx.otherStudent.Nom__c = 'Khelifi-Updated';
    update fx.otherStudent;
    reloadedOther = [
      SELECT Id, Sp_cialit__c
      FROM Etudiant__c
      WHERE Id = :fx.otherStudent.Id
    ];
    System.assertEquals(
      null,
      reloadedOther.Sp_cialit__c,
      'Unrelated update must keep Sp_cialit__c null.'
    );

    // Case D: Lookup null, legacy Text = 'UnmappedLegacySpec' -> Lookup remains null; proposal blocked
    fx.otherStudent.Specialite__c = 'UnmappedLegacySpec';
    update fx.otherStudent;
    reloadedOther = [
      SELECT Id, Sp_cialit__c
      FROM Etudiant__c
      WHERE Id = :fx.otherStudent.Id
    ];
    System.assertEquals(null, reloadedOther.Sp_cialit__c);

    System.runAs(fx.otherStudentUser) {
      blockedRes = PropositionSujetController.creerProposition(
        'Blocked Unmapped Specialty',
        'Desc',
        'Obj',
        'Prob',
        'Apex',
        'Networks',
        fx.teacher.Id
      );
    }
    System.assertEquals(false, blockedRes.get('ok'));

    // Case A: Lookup populated, legacy Text blank -> Lookup remains authoritative
    fx.otherStudent.Sp_cialit__c = [
      SELECT Id
      FROM Sp_cialit__c
      WHERE Name = 'Networks'
      LIMIT 1
    ]
    .Id;
    fx.otherStudent.Specialite__c = null;
    update fx.otherStudent;

    Map<String, Object> netRes;
    System.runAs(fx.otherStudentUser) {
      netRes = PropositionSujetController.creerProposition(
        'Lookup With Blank Text',
        'Desc',
        'Obj',
        'Prob',
        'Apex',
        null,
        fx.teacher.Id
      );
    }
    System.assertEquals(true, netRes.get('ok'));
    Sujet_PFE__c netCreated = [
      SELECT Specialite__c
      FROM Sujet_PFE__c
      WHERE Id = :(Id) netRes.get('sujetId')
    ];
    System.assertEquals('Networks', netCreated.Specialite__c);
  }
}
