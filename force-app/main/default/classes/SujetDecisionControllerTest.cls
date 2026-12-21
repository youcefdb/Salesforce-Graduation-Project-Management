@IsTest
private class SujetDecisionControllerTest {
  private class TestContext {
    User lmdRespUser;
    User ingRespUser;
    User teacherUser;
    User studentUser;
    Enseignant__c teacher;
    Etudiant__c student;
    Id academicYearId;
  }

  private static User createStandardUser(String tag) {
    Profile stdProfile = [
      SELECT Id
      FROM Profile
      WHERE Name = 'Standard User'
      LIMIT 1
    ];
    String uniq =
      tag + String.valueOf(Math.abs(Crypto.getRandomInteger())).left(6);
    User u = new User(
      Alias = uniq.left(8),
      Email = uniq + '@test.pfe.edu',
      EmailEncodingKey = 'UTF-8',
      LastName = 'Test_' + tag,
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = stdProfile.Id,
      TimeZoneSidKey = 'Europe/Paris',
      UserName = uniq + '@test.pfe.edu'
    );
    insert u;
    return u;
  }

  private static TestContext setupContext() {
    TestContext ctx = new TestContext();
    ctx.lmdRespUser = createStandardUser('RLMD');
    ctx.ingRespUser = createStandardUser('RING');
    ctx.teacherUser = createStandardUser('TCH1');
    ctx.studentUser = createStandardUser('STU1');

    List<PermissionSet> respPermSets = [
      SELECT Id, Name
      FROM PermissionSet
      WHERE Name IN ('PFE_Responsable_Access', 'PFE_Responsable_Decision')
    ];
    List<PermissionSetAssignment> psas = new List<PermissionSetAssignment>();
    for (PermissionSet ps : respPermSets) {
      psas.add(
        new PermissionSetAssignment(
          AssigneeId = ctx.lmdRespUser.Id,
          PermissionSetId = ps.Id
        )
      );
      psas.add(
        new PermissionSetAssignment(
          AssigneeId = ctx.ingRespUser.Id,
          PermissionSetId = ps.Id
        )
      );
    }
    List<PermissionSet> stuPermSets = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'PFE_Student_Access'
      LIMIT 1
    ];
    if (!stuPermSets.isEmpty()) {
      psas.add(
        new PermissionSetAssignment(
          AssigneeId = ctx.studentUser.Id,
          PermissionSetId = stuPermSets[0].Id
        )
      );
    }
    if (!psas.isEmpty()) {
      insert psas;
    }

    System.runAs(new User(Id = UserInfo.getUserId())) {
      ctx.teacher = new Enseignant__c(
        Prenom__c = 'Karim',
        Nom__c = 'Mansouri',
        Matricule__c = 'ENS-SD-1',
        Grade__c = 'MCA',
        Date_Recrutement__c = Date.today().addYears(-3),
        Email__c = 'karim.sd@univ.edu',
        Utilisateur_Salesforce__c = ctx.teacherUser.Id
      );
      insert ctx.teacher;

      ctx.student = new Etudiant__c(
        Prenom__c = 'Ali',
        Nom__c = 'Ben',
        Email__c = 'ali.sd@univ.edu',
        Matricule__c = 'MAT-SD-1',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 14.5,
        Specialite__c = 'Software Engineer',
        Utilisateur_Salesforce__c = ctx.studentUser.Id
      );
      insert ctx.student;

      Academic_Year__c ay = new Academic_Year__c(
        Name = '2025-2026',
        Start_Date__c = Date.newInstance(2025, 9, 1),
        End_Date__c = Date.newInstance(2026, 6, 30),
        Status__c = 'Active'
      );
      insert ay;
      ctx.academicYearId = ay.Id;

      insert new List<Responsable_c__c>{
        new Responsable_c__c(
          Name = 'Resp LMD',
          Type_responsable__c = 'LMD',
          Academic_Year__c = ctx.academicYearId,
          User__c = ctx.lmdRespUser.Id
        ),
        new Responsable_c__c(
          Name = 'Resp INGENIEUR',
          Type_responsable__c = 'INGENIEUR',
          Academic_Year__c = ctx.academicYearId,
          User__c = ctx.ingRespUser.Id
        )
      };
    }
    return ctx;
  }

  private static Sujet_PFE__c createTeacherSubject(
    Id teacherId,
    String studyPath
  ) {
    Sujet_PFE__c s = new Sujet_PFE__c(
      Name = 'Sujet ' + studyPath,
      Description__c = 'Description detaillee du sujet',
      Objectifs_du_sujet__c = 'Objectifs du sujet',
      Type_de_proposition__c = 'Enseignant',
      Statut__c = 'En attente',
      Study_Path__c = studyPath,
      Encadrant__c = teacherId,
      Date_de_proposition__c = Date.today()
    );
    if (studyPath == 'LMD' || studyPath == 'BOTH') {
      s.Specialites_LMD__c = 'Software Engineering';
    }
    if (studyPath == 'INGENIEUR' || studyPath == 'BOTH') {
      s.Specialites_INGENIEUR__c = 'Networks';
    }
    insert s;
    return s;
  }

  private static Sujet_PFE__c fetchSubject(Id sujetId) {
    List<Sujet_PFE__c> rows = Database.queryWithBinds(
      'SELECT Id, Statut__c, D_cision_responsable__c, Decision_Responsable_2__c, ' +
        'Decision_prise_par__c, Date_d_cision__c, Commentaire_responsable__c ' +
        'FROM Sujet_PFE__c WHERE Id = :sujetId LIMIT 1',
      new Map<String, Object>{ 'sujetId' => sujetId },
      AccessLevel.SYSTEM_MODE
    );
    return rows[0];
  }

  @IsTest
  static void testLmdAcceptAndRefuse() {
    TestContext ctx = setupContext();
    Sujet_PFE__c sAccept = createTeacherSubject(ctx.teacher.Id, 'LMD');
    Sujet_PFE__c sRefuse = createTeacherSubject(ctx.teacher.Id, 'LMD');

    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(true, SujetDecisionController.peutDecider());
      Map<String, Object> resAcc = SujetDecisionController.accepterSujet(
        sAccept.Id,
        'Bon sujet LMD'
      );
      System.assertEquals(true, resAcc.get('ok'));

      Map<String, Object> resRef = SujetDecisionController.refuserSujet(
        sRefuse.Id,
        'Hors scope LMD'
      );
      System.assertEquals(true, resRef.get('ok'));
    }

    Sujet_PFE__c accAfter = fetchSubject(sAccept.Id);
    System.assertEquals('Disponible', accAfter.Statut__c);
    System.assertEquals('Accepté', accAfter.D_cision_responsable__c);
    System.assertEquals(ctx.lmdRespUser.Id, accAfter.Decision_prise_par__c);
    System.assertNotEquals(null, accAfter.Date_d_cision__c);
    System.assert(
      accAfter.Commentaire_responsable__c.contains('[Responsable LMD]')
    );

    Sujet_PFE__c refAfter = fetchSubject(sRefuse.Id);
    System.assertEquals('Refusé', refAfter.Statut__c);
    System.assertEquals('Refusé', refAfter.D_cision_responsable__c);
  }

  @IsTest
  static void testIngenieurAcceptAndRefuse() {
    TestContext ctx = setupContext();
    Sujet_PFE__c sAccept = createTeacherSubject(ctx.teacher.Id, 'INGENIEUR');
    Sujet_PFE__c sRefuse = createTeacherSubject(ctx.teacher.Id, 'INGENIEUR');

    System.runAs(ctx.ingRespUser) {
      Map<String, Object> resAcc = SujetDecisionController.accepterSujet(
        sAccept.Id,
        'Bon sujet ING'
      );
      System.assertEquals(true, resAcc.get('ok'));

      Map<String, Object> resRef = SujetDecisionController.refuserSujet(
        sRefuse.Id,
        'Hors scope ING'
      );
      System.assertEquals(true, resRef.get('ok'));
    }

    System.assertEquals(
      'Disponible',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :sAccept.Id].Statut__c
    );
    System.assertEquals(
      'Refusé',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :sRefuse.Id].Statut__c
    );
  }

  @IsTest
  static void testBoth_LmdThenIngenieur_BothAccept() {
    TestContext ctx = setupContext();
    Sujet_PFE__c sBoth = createTeacherSubject(ctx.teacher.Id, 'BOTH');

    System.runAs(ctx.lmdRespUser) {
      Map<String, Object> res1 = SujetDecisionController.accepterSujet(
        sBoth.Id,
        'OK cote LMD'
      );
      System.assertEquals(true, res1.get('ok'));
      List<Sujet_PFE__c> reviewedForLmd = SujetDecisionController.getSujetsTraites();
      System.assertEquals(1, reviewedForLmd.size());
      System.assertEquals(sBoth.Id, reviewedForLmd[0].Id);
    }

    Sujet_PFE__c mid = fetchSubject(sBoth.Id);
    System.assertEquals('En attente', mid.Statut__c);
    System.assertEquals('Accepté', mid.D_cision_responsable__c);
    System.assertEquals(null, mid.Decision_Responsable_2__c);
    System.assertEquals(ctx.lmdRespUser.Id, mid.Decision_prise_par__c);

    System.runAs(ctx.ingRespUser) {
      List<Sujet_PFE__c> pendingForIng = SujetDecisionController.getPropositionsEnAttente();
      System.assertEquals(1, pendingForIng.size());
      Map<String, Object> res2 = SujetDecisionController.accepterSujet(
        sBoth.Id,
        'OK cote ING'
      );
      System.assertEquals(true, res2.get('ok'));
    }

    Sujet_PFE__c finalRec = fetchSubject(sBoth.Id);
    System.assertEquals('Disponible', finalRec.Statut__c);
    System.assertEquals('Accepté', finalRec.D_cision_responsable__c);
    System.assertEquals('Accepté', finalRec.Decision_Responsable_2__c);
    System.assert(
      finalRec.Commentaire_responsable__c.contains('[Responsable LMD]')
    );
    System.assert(finalRec.Commentaire_responsable__c.contains('OK cote LMD'));
    System.assert(
      finalRec.Commentaire_responsable__c.contains('[Responsable INGENIEUR]')
    );
    System.assert(finalRec.Commentaire_responsable__c.contains('OK cote ING'));
  }

  @IsTest
  static void testBoth_IngenieurThenLmd_BothAccept() {
    TestContext ctx = setupContext();
    Sujet_PFE__c sBoth = createTeacherSubject(ctx.teacher.Id, 'BOTH');

    System.runAs(ctx.ingRespUser) {
      Map<String, Object> res1 = SujetDecisionController.accepterSujet(
        sBoth.Id,
        'ING d abord'
      );
      System.assertEquals(true, res1.get('ok'));
    }
    System.assertEquals(
      'En attente',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :sBoth.Id].Statut__c
    );

    System.runAs(ctx.lmdRespUser) {
      Map<String, Object> res2 = SujetDecisionController.accepterSujet(
        sBoth.Id,
        'LMD ensuite'
      );
      System.assertEquals(true, res2.get('ok'));
    }

    Sujet_PFE__c finalRec = fetchSubject(sBoth.Id);
    System.assertEquals('Disponible', finalRec.Statut__c);
    System.assertEquals('Accepté', finalRec.D_cision_responsable__c);
    System.assertEquals('Accepté', finalRec.Decision_Responsable_2__c);
  }

  @IsTest
  static void testBoth_RefusalScenarios() {
    TestContext ctx = setupContext();
    Sujet_PFE__c sFirstRefuse = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sSecondRefuse = createTeacherSubject(ctx.teacher.Id, 'BOTH');

    // 1. First rejects -> immediately Refusé, second cannot accept
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sFirstRefuse.Id, 'Refus LMD')
          .get('ok')
      );
    }
    System.assertEquals(
      'Refusé',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :sFirstRefuse.Id].Statut__c
    );
    System.runAs(ctx.ingRespUser) {
      Map<String, Object> blocked = SujetDecisionController.accepterSujet(
        sFirstRefuse.Id,
        'Tardif'
      );
      System.assertEquals(false, blocked.get('ok'));
    }
    System.assertEquals(
      'Refusé',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :sFirstRefuse.Id].Statut__c
    );

    // 2. First accepts, second rejects -> immediately Refusé
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sSecondRefuse.Id, 'OK ING')
          .get('ok')
      );
    }
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sSecondRefuse.Id, 'Refus LMD 2')
          .get('ok')
      );
    }
    Sujet_PFE__c afterSecondRef = fetchSubject(sSecondRefuse.Id);
    System.assertEquals('Refusé', afterSecondRef.Statut__c);
    System.assertEquals('Accepté', afterSecondRef.D_cision_responsable__c);
    System.assertEquals('Refusé', afterSecondRef.Decision_Responsable_2__c);
  }

  @IsTest
  static void testAuthorizationAndDuplicateGuards() {
    TestContext ctx = setupContext();
    Sujet_PFE__c sLmd = createTeacherSubject(ctx.teacher.Id, 'LMD');
    Sujet_PFE__c sIng = createTeacherSubject(ctx.teacher.Id, 'INGENIEUR');
    Sujet_PFE__c sBoth = createTeacherSubject(ctx.teacher.Id, 'BOTH');

    // Wrong track blocked
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        false,
        SujetDecisionController.accepterSujet(sLmd.Id, 'Wrong').get('ok')
      );
    }
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        false,
        SujetDecisionController.accepterSujet(sIng.Id, 'Wrong').get('ok')
      );
    }

    // Same responsible cannot take both decisions on BOTH
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBoth.Id, 'First').get('ok')
      );
      List<Sujet_PFE__c> remainingForLmd = SujetDecisionController.getPropositionsEnAttente();
      System.assertEquals(1, remainingForLmd.size());
      System.assertEquals(sLmd.Id, remainingForLmd[0].Id);
      System.assertEquals(
        false,
        SujetDecisionController.accepterSujet(sBoth.Id, 'Duplicate').get('ok')
      );
      System.assertEquals(
        false,
        SujetDecisionController.refuserSujet(sBoth.Id, 'Duplicate').get('ok')
      );
    }

    // Repeated decision after publication blocked
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sLmd.Id, 'Publish').get('ok')
      );
      System.assertEquals(
        false,
        SujetDecisionController.accepterSujet(sLmd.Id, 'Again').get('ok')
      );
    }
  }

  @IsTest
  static void testStudentWorkflowIsolated() {
    TestContext ctx = setupContext();
    Sujet_PFE__c studentProp = new Sujet_PFE__c(
      Name = 'Proposition Etudiant',
      Description__c = 'Desc etudiant',
      Objectifs_du_sujet__c = 'Obj etudiant',
      Type_de_proposition__c = 'Étudiant',
      Statut__c = 'En attente',
      Study_Path__c = 'LMD',
      Date_de_proposition__c = Date.today(),
      Etudiant_proposant__c = ctx.student.Id,
      Encadrant__c = ctx.teacher.Id,
      Validation_Encadrant__c = 'En attente',
      D_cision_responsable__c = 'En attente'
    );
    insert studentProp;

    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        0,
        SujetDecisionController.getPropositionsEnAttente().size()
      );
      System.assertEquals(
        false,
        SujetDecisionController.accepterSujet(studentProp.Id, 'Blocked')
          .get('ok')
      );
    }
  }

  @IsTest
  static void testUserWithoutResponsibleRecord() {
    TestContext ctx = setupContext();
    Sujet_PFE__c sLmd = createTeacherSubject(ctx.teacher.Id, 'LMD');

    System.runAs(ctx.teacherUser) {
      System.assertEquals(false, SujetDecisionController.peutDecider());

      Boolean threw = false;
      try {
        SujetDecisionController.getPropositionsEnAttente();
      } catch (SujetDecisionController.MetierException ex) {
        threw = true;
      }
      System.assertEquals(true, threw);

      System.assertEquals(
        false,
        SujetDecisionController.accepterSujet(sLmd.Id, 'Unauthorized').get('ok')
      );
      System.assertEquals(
        false,
        SujetDecisionController.refuserSujet(sLmd.Id, 'Unauthorized').get('ok')
      );
    }

    System.assertEquals(
      'En attente',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :sLmd.Id].Statut__c
    );
  }

  @IsTest
  static void testBlankAndNullComments() {
    TestContext ctx = setupContext();
    Sujet_PFE__c sBoth = createTeacherSubject(ctx.teacher.Id, 'BOTH');

    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBoth.Id, null).get('ok')
      );
    }
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBoth.Id, '   ').get('ok')
      );
    }

    Sujet_PFE__c afterRec = [
      SELECT Statut__c, Commentaire_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sBoth.Id
    ];
    System.assertEquals('Disponible', afterRec.Statut__c);
    System.assertEquals(null, afterRec.Commentaire_responsable__c);
  }

  @IsTest
  static void testResponsibleWithoutFieldPermissionsRejected() {
    TestContext ctx = setupContext();
    User bareRespUser = createStandardUser('BARE');
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert new Responsable_c__c(
        Name = 'Bare Resp',
        Type_responsable__c = 'LMD',
        Academic_Year__c = ctx.academicYearId,
        User__c = bareRespUser.Id
      );
    }
    Sujet_PFE__c sLmd = createTeacherSubject(ctx.teacher.Id, 'LMD');

    System.runAs(bareRespUser) {
      Map<String, Object> res = SujetDecisionController.accepterSujet(
        sLmd.Id,
        'No FLS'
      );
      System.assertEquals(false, res.get('ok'));
    }
    System.assertEquals(
      'En attente',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :sLmd.Id].Statut__c
    );
    System.assertEquals(0, [SELECT COUNT() FROM Notification__c]);
  }

  @IsTest
  static void testTeacherNotifications_SingleTrackBothAndReject() {
    TestContext ctx = setupContext();
    User otherTeacherUser = createStandardUser('TCH2');
    Enseignant__c teacherWithoutUser = new Enseignant__c(
      Prenom__c = 'NoUser',
      Nom__c = 'Teacher',
      Matricule__c = 'ENS-SD-NOUSER',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-2),
      Email__c = 'nouser@univ.edu'
    );
    insert teacherWithoutUser;

    Sujet_PFE__c sLmdAcc = createTeacherSubject(ctx.teacher.Id, 'LMD');
    Sujet_PFE__c sIngAcc = createTeacherSubject(ctx.teacher.Id, 'INGENIEUR');
    Sujet_PFE__c sBothAcc = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sBothIngFirst = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sLmdRef = createTeacherSubject(ctx.teacher.Id, 'LMD');
    Sujet_PFE__c sIngRef = createTeacherSubject(ctx.teacher.Id, 'INGENIEUR');
    Sujet_PFE__c sBothRef = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sNoUser = createTeacherSubject(teacherWithoutUser.Id, 'LMD');

    String routePrefix = '/plateformePfe/my-pfe-subjects?recordId=';

    // 1. LMD approval + LMD refusal
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sLmdAcc.Id, 'OK LMD').get('ok')
      );
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sLmdRef.Id, 'Manque details')
          .get('ok')
      );
      // Missing Utilisateur_Salesforce__c -> decision succeeds without notification
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sNoUser.Id, 'OK').get('ok')
      );
      // Repeated decision -> fails and creates no extra notification
      System.assertEquals(
        false,
        SujetDecisionController.accepterSujet(sLmdAcc.Id, 'Repeat').get('ok')
      );
    }

    List<Notification__c> lmdAccNotifs = [
      SELECT
        Destinataire__c,
        Titre__c,
        Message__c,
        Type_Notification__c,
        Lien_Record__c,
        Lu__c
      FROM Notification__c
      WHERE Lien_Record__c = :(routePrefix + sLmdAcc.Id)
    ];
    System.assertEquals(1, lmdAccNotifs.size());
    System.assertEquals(ctx.teacherUser.Id, lmdAccNotifs[0].Destinataire__c);
    System.assertEquals('Sujet', lmdAccNotifs[0].Type_Notification__c);
    System.assertEquals(false, lmdAccNotifs[0].Lu__c);
    System.assert(lmdAccNotifs[0].Message__c.contains('LMD'));
    System.assert(lmdAccNotifs[0].Message__c.contains('Disponible'));

    List<Notification__c> lmdRefNotifs = [
      SELECT Destinataire__c, Message__c
      FROM Notification__c
      WHERE Lien_Record__c = :(routePrefix + sLmdRef.Id)
    ];
    System.assertEquals(1, lmdRefNotifs.size());
    System.assertEquals(ctx.teacherUser.Id, lmdRefNotifs[0].Destinataire__c);
    System.assert(lmdRefNotifs[0].Message__c.contains('LMD'));
    System.assert(lmdRefNotifs[0].Message__c.contains('Manque details'));

    System.assertEquals(
      0,
      [
        SELECT COUNT()
        FROM Notification__c
        WHERE Lien_Record__c = :(routePrefix + sNoUser.Id)
      ]
    );
    System.assertEquals('Disponible', fetchSubject(sNoUser.Id).Statut__c);

    // 2. INGENIEUR approval + INGENIEUR refusal
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sIngAcc.Id, 'OK ING').get('ok')
      );
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sIngRef.Id, 'Hors scope').get('ok')
      );
    }
    List<Notification__c> ingAccNotifs = [
      SELECT Destinataire__c, Message__c
      FROM Notification__c
      WHERE Lien_Record__c = :(routePrefix + sIngAcc.Id)
    ];
    System.assertEquals(1, ingAccNotifs.size());
    System.assertEquals(ctx.teacherUser.Id, ingAccNotifs[0].Destinataire__c);
    System.assert(ingAccNotifs[0].Message__c.contains('INGENIEUR'));

    List<Notification__c> ingRefNotifs = [
      SELECT Destinataire__c, Message__c
      FROM Notification__c
      WHERE Lien_Record__c = :(routePrefix + sIngRef.Id)
    ];
    System.assertEquals(1, ingRefNotifs.size());
    System.assert(ingRefNotifs[0].Message__c.contains('INGENIEUR'));
    System.assert(ingRefNotifs[0].Message__c.contains('Hors scope'));

    // 3. BOTH 1st approval (LMD) -> En attente notification only, NOT final publication
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothAcc.Id, 'OK 1').get('ok')
      );
    }
    System.assertEquals('En attente', fetchSubject(sBothAcc.Id).Statut__c);
    List<Notification__c> bothStep1 = [
      SELECT Destinataire__c, Titre__c, Message__c, Type_Notification__c
      FROM Notification__c
      WHERE Lien_Record__c = :(routePrefix + sBothAcc.Id)
      ORDER BY CreatedDate ASC
    ];
    System.assertEquals(1, bothStep1.size());
    System.assertEquals(ctx.teacherUser.Id, bothStep1[0].Destinataire__c);
    System.assertEquals(
      'Première approbation enregistrée',
      bothStep1[0].Titre__c
    );
    System.assertEquals('Sujet', bothStep1[0].Type_Notification__c);
    System.assert(bothStep1[0].Message__c.contains('LMD'));
    System.assert(bothStep1[0].Message__c.contains('INGENIEUR'));
    System.assert(bothStep1[0].Message__c.contains('En attente'));
    System.assert(!bothStep1[0].Message__c.contains('Disponible'));

    // 4. BOTH 2nd approval (INGENIEUR) -> final publication notification
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothAcc.Id, 'OK 2').get('ok')
      );
    }
    System.assertEquals('Disponible', fetchSubject(sBothAcc.Id).Statut__c);
    List<Notification__c> bothStep2 = [
      SELECT Destinataire__c, Titre__c, Message__c, Type_Notification__c
      FROM Notification__c
      WHERE Lien_Record__c = :(routePrefix + sBothAcc.Id)
      ORDER BY CreatedDate ASC
    ];
    System.assertEquals(2, bothStep2.size());
    System.assertEquals(ctx.teacherUser.Id, bothStep2[1].Destinataire__c);
    System.assertEquals('Sujet PFE approuvé et publié', bothStep2[1].Titre__c);
    System.assertEquals('Sujet', bothStep2[1].Type_Notification__c);
    System.assert(bothStep2[1].Message__c.contains('LMD et INGENIEUR'));
    System.assert(bothStep2[1].Message__c.contains('Disponible'));

    // 4b. BOTH reverse order: INGENIEUR first -> LMD second
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothIngFirst.Id, 'OK ING 1')
          .get('ok')
      );
    }
    System.assertEquals('En attente', fetchSubject(sBothIngFirst.Id).Statut__c);
    List<Notification__c> ingFirstStep1 = [
      SELECT Destinataire__c, Titre__c, Message__c, Type_Notification__c
      FROM Notification__c
      WHERE
        Lien_Record__c = :(routePrefix + sBothIngFirst.Id)
        AND Destinataire__c = :ctx.teacherUser.Id
        AND Titre__c = 'Première approbation enregistrée'
        AND Type_Notification__c = 'Sujet'
    ];
    System.assertEquals(1, ingFirstStep1.size());
    System.assert(ingFirstStep1[0].Message__c.contains('INGENIEUR'));
    System.assert(ingFirstStep1[0].Message__c.contains('LMD'));
    System.assert(ingFirstStep1[0].Message__c.contains('En attente'));
    System.assert(!ingFirstStep1[0].Message__c.contains('Disponible'));

    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothIngFirst.Id, 'OK LMD 2')
          .get('ok')
      );
    }
    System.assertEquals('Disponible', fetchSubject(sBothIngFirst.Id).Statut__c);
    List<Notification__c> ingFirstStep2 = [
      SELECT Destinataire__c, Titre__c, Message__c, Type_Notification__c
      FROM Notification__c
      WHERE
        Lien_Record__c = :(routePrefix + sBothIngFirst.Id)
        AND Destinataire__c = :ctx.teacherUser.Id
        AND Titre__c = 'Sujet PFE approuvé et publié'
        AND Type_Notification__c = 'Sujet'
    ];
    System.assertEquals(1, ingFirstStep2.size());
    System.assert(ingFirstStep2[0].Message__c.contains('LMD et INGENIEUR'));
    System.assert(ingFirstStep2[0].Message__c.contains('Disponible'));

    // 5. BOTH rejection identifies rejecting track
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sBothRef.Id, 'Refus ING').get('ok')
      );
    }
    List<Notification__c> bothRefNotifs = [
      SELECT Message__c
      FROM Notification__c
      WHERE Lien_Record__c = :(routePrefix + sBothRef.Id)
    ];
    System.assertEquals(1, bothRefNotifs.size());
    System.assert(bothRefNotifs[0].Message__c.contains('INGENIEUR'));
    System.assert(bothRefNotifs[0].Message__c.contains('Refus ING'));

    // 6. Recipient isolation: no notifications sent to other teachers or Responsibles
    System.assertEquals(
      0,
      [
        SELECT COUNT()
        FROM Notification__c
        WHERE
          Destinataire__c IN :new Set<Id>{
            otherTeacherUser.Id,
            ctx.lmdRespUser.Id,
            ctx.ingRespUser.Id
          }
      ]
    );
  }

  @IsTest
  static void testTeacherApprovalEmails_PersonalizationFixedRecipientAndGuards() {
    TestContext ctx = setupContext();
    Enseignant__c teacherWithoutUser = new Enseignant__c(
      Prenom__c = 'Salma',
      Nom__c = 'Berrada',
      Matricule__c = 'ENS-EM-NOUSER',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-2),
      Email__c = 'salma.berrada@univ.edu'
    );
    insert teacherWithoutUser;

    Sujet_PFE__c sLmd = createTeacherSubject(ctx.teacher.Id, 'LMD');
    Sujet_PFE__c sIng = createTeacherSubject(ctx.teacher.Id, 'INGENIEUR');
    Sujet_PFE__c sBothLmdFirst = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sBothIngFirst = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sRefuse = createTeacherSubject(ctx.teacher.Id, 'LMD');
    Sujet_PFE__c sNoUserTeacher = createTeacherSubject(
      teacherWithoutUser.Id,
      'LMD'
    );

    SujetDecisionController.sentEmailsInTest.clear();

    // 1. LMD approval -> 1 email to fixed recipient
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sLmd.Id, 'OK LMD').get('ok')
      );
    }
    System.assertEquals(1, SujetDecisionController.sentEmailsInTest.size());
    Messaging.SingleEmailMessage lmdMail = SujetDecisionController.sentEmailsInTest[0];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      lmdMail.getToAddresses()
    );
    System.assertEquals(
      'Validation de votre sujet PFE : ' + sLmd.Name,
      lmdMail.getSubject()
    );
    System.assert(lmdMail.getPlainTextBody().contains('Karim Mansouri'));
    System.assert(lmdMail.getPlainTextBody().contains(sLmd.Name));
    System.assert(lmdMail.getPlainTextBody().contains('Responsable LMD'));

    // 2. INGENIEUR approval -> 1 additional email
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sIng.Id, 'OK ING').get('ok')
      );
    }
    System.assertEquals(2, SujetDecisionController.sentEmailsInTest.size());
    Messaging.SingleEmailMessage ingMail = SujetDecisionController.sentEmailsInTest[1];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      ingMail.getToAddresses()
    );
    System.assertEquals(
      'Validation de votre sujet PFE : ' + sIng.Name,
      ingMail.getSubject()
    );
    System.assert(ingMail.getPlainTextBody().contains('Karim Mansouri'));
    System.assert(ingMail.getPlainTextBody().contains('Responsable INGENIEUR'));

    // 3. BOTH (LMD -> INGENIEUR): 1st approval sends 0 emails, 2nd sends 1 email
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothLmdFirst.Id, 'OK 1')
          .get('ok')
      );
    }
    System.assertEquals(2, SujetDecisionController.sentEmailsInTest.size());
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothLmdFirst.Id, 'OK 2')
          .get('ok')
      );
    }
    System.assertEquals(3, SujetDecisionController.sentEmailsInTest.size());
    Messaging.SingleEmailMessage bothMail1 = SujetDecisionController.sentEmailsInTest[2];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      bothMail1.getToAddresses()
    );
    System.assert(bothMail1.getPlainTextBody().contains('LMD et INGENIEUR'));
    System.assert(bothMail1.getPlainTextBody().contains('Disponible'));

    // 4. BOTH (INGENIEUR -> LMD): 1st approval sends 0 emails, 2nd sends 1 email
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothIngFirst.Id, 'OK 1')
          .get('ok')
      );
    }
    System.assertEquals(3, SujetDecisionController.sentEmailsInTest.size());
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothIngFirst.Id, 'OK 2')
          .get('ok')
      );
    }
    System.assertEquals(4, SujetDecisionController.sentEmailsInTest.size());
    Messaging.SingleEmailMessage bothMail2 = SujetDecisionController.sentEmailsInTest[3];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      bothMail2.getToAddresses()
    );
    System.assert(bothMail2.getPlainTextBody().contains('LMD et INGENIEUR'));

    // 5. Rejection sends 1 rejection email (0 approval emails); repeated decision sends 0 additional emails
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sRefuse.Id, 'Refus').get('ok')
      );
    }
    System.assertEquals(5, SujetDecisionController.sentEmailsInTest.size());
    System.assertEquals(
      'Résultat de votre sujet PFE : refusé - ' + sRefuse.Name,
      SujetDecisionController.sentEmailsInTest[4].getSubject()
    );
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        false,
        SujetDecisionController.accepterSujet(sLmd.Id, 'Repeat').get('ok')
      );
    }
    System.assertEquals(5, SujetDecisionController.sentEmailsInTest.size());

    // 6. Teacher without Utilisateur_Salesforce__c still sends personalized email
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sNoUserTeacher.Id, 'OK').get('ok')
      );
    }
    System.assertEquals(6, SujetDecisionController.sentEmailsInTest.size());
    Messaging.SingleEmailMessage noUserMail = SujetDecisionController.sentEmailsInTest[5];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      noUserMail.getToAddresses()
    );
    System.assert(noUserMail.getPlainTextBody().contains('Salma Berrada'));
  }

  @IsTest
  static void testTeacherRejectionEmails_AllScenariosAndGuards() {
    TestContext ctx = setupContext();
    Enseignant__c teacherWithoutUser = new Enseignant__c(
      Prenom__c = 'Salma',
      Nom__c = 'Berrada',
      Matricule__c = 'ENS-REJ-NOUSER',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-2),
      Email__c = 'salma.rej@univ.edu'
    );
    insert teacherWithoutUser;

    Sujet_PFE__c sLmd = createTeacherSubject(ctx.teacher.Id, 'LMD');
    Sujet_PFE__c sIng = createTeacherSubject(ctx.teacher.Id, 'INGENIEUR');
    Sujet_PFE__c sBothLmdRef = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sBothIngRef = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sBothAccThenRef = createTeacherSubject(ctx.teacher.Id, 'BOTH');
    Sujet_PFE__c sBothIngAccThenLmdRef = createTeacherSubject(
      ctx.teacher.Id,
      'BOTH'
    );
    sBothIngAccThenLmdRef.Name = 'Sujet BOTH ING Acc LMD Ref';
    update sBothIngAccThenLmdRef;
    Sujet_PFE__c sNoUserBlankComment = createTeacherSubject(
      teacherWithoutUser.Id,
      'LMD'
    );

    SujetDecisionController.sentEmailsInTest.clear();

    // 1. LMD-only rejection with comment -> 1 email
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sLmd.Id, 'Hors programme LMD')
          .get('ok')
      );
    }
    System.assertEquals(1, SujetDecisionController.sentEmailsInTest.size());
    Messaging.SingleEmailMessage lmdMail = SujetDecisionController.sentEmailsInTest[0];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      lmdMail.getToAddresses()
    );
    System.assertEquals(
      'Résultat de votre sujet PFE : refusé - ' + sLmd.Name,
      lmdMail.getSubject()
    );
    System.assert(lmdMail.getPlainTextBody().contains('Karim Mansouri'));
    System.assert(lmdMail.getPlainTextBody().contains('Responsable LMD'));
    System.assert(lmdMail.getPlainTextBody().contains('Statut final : Refusé'));
    System.assert(lmdMail.getPlainTextBody().contains('Hors programme LMD'));

    // 2. INGENIEUR-only rejection with comment -> 1 email
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sIng.Id, 'Hors programme ING')
          .get('ok')
      );
    }
    System.assertEquals(2, SujetDecisionController.sentEmailsInTest.size());
    Messaging.SingleEmailMessage ingMail = SujetDecisionController.sentEmailsInTest[1];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      ingMail.getToAddresses()
    );
    System.assert(ingMail.getPlainTextBody().contains('Responsable INGENIEUR'));
    System.assert(ingMail.getPlainTextBody().contains('Hors programme ING'));

    // 3. BOTH rejected by LMD -> 1 email identifying LMD
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sBothLmdRef.Id, 'Refus LMD BOTH')
          .get('ok')
      );
    }
    System.assertEquals(3, SujetDecisionController.sentEmailsInTest.size());
    System.assert(
      SujetDecisionController.sentEmailsInTest[2]
        .getPlainTextBody()
        .contains('Responsable LMD')
    );

    // 4. BOTH rejected by INGENIEUR -> 1 email identifying INGENIEUR
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sBothIngRef.Id, 'Refus ING BOTH')
          .get('ok')
      );
    }
    System.assertEquals(4, SujetDecisionController.sentEmailsInTest.size());
    System.assert(
      SujetDecisionController.sentEmailsInTest[3]
        .getPlainTextBody()
        .contains('Responsable INGENIEUR')
    );

    // 5. BOTH: 1st approval (0 emails), then 2nd Responsible rejects (1 email distinguishing prior approval)
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(sBothAccThenRef.Id, 'OK LMD')
          .get('ok')
      );
    }
    System.assertEquals(4, SujetDecisionController.sentEmailsInTest.size());
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(
            sBothAccThenRef.Id,
            'Refus final ING'
          )
          .get('ok')
      );
    }
    System.assertEquals(5, SujetDecisionController.sentEmailsInTest.size());
    String accThenRefBody = SujetDecisionController.sentEmailsInTest[4]
      .getPlainTextBody();
    System.assert(accThenRefBody.contains('Responsable LMD'));
    System.assert(accThenRefBody.contains('approuvé'));
    System.assert(accThenRefBody.contains('Responsable INGENIEUR'));
    System.assert(accThenRefBody.contains('Refus final ING'));

    // 6. Repeated / invalid rejection -> 0 additional emails
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        false,
        SujetDecisionController.refuserSujet(sLmd.Id, 'Repeat').get('ok')
      );
    }
    System.assertEquals(5, SujetDecisionController.sentEmailsInTest.size());

    // 7. Missing Utilisateur_Salesforce__c & blank comment -> sends personalized email without inventing a reason
    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(sNoUserBlankComment.Id, '   ')
          .get('ok')
      );
    }
    System.assertEquals(6, SujetDecisionController.sentEmailsInTest.size());
    Messaging.SingleEmailMessage blankMail = SujetDecisionController.sentEmailsInTest[5];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      blankMail.getToAddresses()
    );
    System.assert(blankMail.getPlainTextBody().contains('Salma Berrada'));
    System.assert(!blankMail.getPlainTextBody().contains('Motif du refus'));

    // 8. BOTH: INGENIEUR approves first (0 emails), then LMD rejects second (1 email)
    Integer countBeforeIngAcc = SujetDecisionController.sentEmailsInTest.size();
    System.runAs(ctx.ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(
            sBothIngAccThenLmdRef.Id,
            'OK ING'
          )
          .get('ok')
      );
    }
    System.assertEquals(
      'En attente',
      fetchSubject(sBothIngAccThenLmdRef.Id).Statut__c
    );
    System.assertEquals(
      countBeforeIngAcc,
      SujetDecisionController.sentEmailsInTest.size()
    );

    System.runAs(ctx.lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(
            sBothIngAccThenLmdRef.Id,
            'Refus final LMD'
          )
          .get('ok')
      );
    }
    System.assertEquals(
      'Refusé',
      fetchSubject(sBothIngAccThenLmdRef.Id).Statut__c
    );

    String expectedSubject =
      'Résultat de votre sujet PFE : refusé - ' + sBothIngAccThenLmdRef.Name;
    List<Messaging.SingleEmailMessage> matchedIngThenLmdMails = new List<Messaging.SingleEmailMessage>();
    for (
      Messaging.SingleEmailMessage m : SujetDecisionController.sentEmailsInTest
    ) {
      if (m.getSubject() == expectedSubject) {
        matchedIngThenLmdMails.add(m);
      }
    }
    System.assertEquals(1, matchedIngThenLmdMails.size());
    Messaging.SingleEmailMessage ingThenLmdMail = matchedIngThenLmdMails[0];
    System.assertEquals(
      new List<String>{ 'youcefdabouz013@gmail.com' },
      ingThenLmdMail.getToAddresses()
    );
    String ingThenLmdBody = ingThenLmdMail.getPlainTextBody();
    System.assert(ingThenLmdBody.contains('Karim Mansouri'));
    System.assert(ingThenLmdBody.contains(sBothIngAccThenLmdRef.Name));
    System.assert(ingThenLmdBody.contains('Responsable INGENIEUR'));
    System.assert(ingThenLmdBody.contains('approuvé'));
    System.assert(ingThenLmdBody.contains('Responsable LMD'));
    System.assert(ingThenLmdBody.contains('Statut final : Refusé'));
    System.assert(ingThenLmdBody.contains('Refus final LMD'));
  }
}
