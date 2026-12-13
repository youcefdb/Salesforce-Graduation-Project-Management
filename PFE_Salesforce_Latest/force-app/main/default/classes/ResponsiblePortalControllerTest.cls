@IsTest
private class ResponsiblePortalControllerTest {
  private static User createUser(String suffix) {
    String token = String.valueOf(DateTime.now().getTime()) + suffix;
    User u = new User(
      FirstName = 'Test',
      LastName = 'Resp' + suffix,
      Email = 'resp.' + token + '@university.edu',
      Username = 'resp.' + token + '@university.edu.test',
      Alias = ('rp' + suffix).left(8),
      TimeZoneSidKey = 'Europe/Paris',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      ProfileId = UserInfo.getProfileId()
    );
    insert u;
    return u;
  }

  @IsTest
  static void testDashboardAndDecisionWorkflow() {
    User respUser = createUser('A1');
    User teacherUser = createUser('T1');

    Academic_Year__c ay = new Academic_Year__c(
      Name = '2026-2027',
      Start_Date__c = Date.newInstance(2026, 9, 1),
      End_Date__c = Date.newInstance(2027, 6, 30),
      Status__c = 'Active'
    );
    insert ay;

    Enseignant__c respTeacher = new Enseignant__c(
      Nom__c = 'Bey',
      Prenom__c = 'Meriem',
      Matricule__c = 'TCH-8001',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-5),
      Utilisateur_Salesforce__c = respUser.Id
    );
    Enseignant__c proposer = new Enseignant__c(
      Nom__c = 'Amrani',
      Prenom__c = 'Karim',
      Matricule__c = 'TCH-8002',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-3),
      Utilisateur_Salesforce__c = teacherUser.Id
    );
    insert new List<Enseignant__c>{ respTeacher, proposer };

    insert new Responsable_c__c(
      Name = 'Meriem Bey - 2026-2027',
      User__c = respUser.Id,
      Academic_Year__c = ay.Id,
      Type_responsable__c = 'INGENIEUR'
    );

    Sp_cialit__c spec = new Sp_cialit__c(Name = 'IA & Data');
    insert spec;

    Etudiant__c etu = new Etudiant__c(
      Prenom__c = 'Yasmine',
      Nom__c = 'Haddad',
      Email__c = 'yasmine.haddad@university.edu',
      Matricule__c = 'ETU-8001',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 14.0,
      Moyenne_4eme_Annee__c = 14.5
    );
    insert etu;

    proposition_sujet__c p1 = new proposition_sujet__c(
      Name = 'AI Subject 1',
      Description__c = 'Deep learning PFE',
      Technologies__c = 'Python, PyTorch',
      Specialite__c = spec.Id,
      Etudiant_Propose__c = etu.Id,
      Encadrant_Souhaite__c = proposer.Id,
      Decision_Enseignant__c = 'En attente',
      Type_Sujets__c = 'classique',
      Type_Sujet__c = 'En attente',
      Decision_Responsable__c = 'En attente',
      Nombre_Max_Etudiants__c = 2,
      Date_Proposition__c = Date.today()
    );
    proposition_sujet__c p2 = new proposition_sujet__c(
      Name = 'Cloud Subject 2',
      Description__c = 'Cloud native PFE',
      Technologies__c = 'Kubernetes',
      Specialite__c = spec.Id,
      Enseignant__c = proposer.Id,
      Etudiant_Propose__c = etu.Id,
      Encadrant_Souhaite__c = proposer.Id,
      Decision_Enseignant__c = 'En attente',
      Type_Sujets__c = 'classique',
      Type_Sujet__c = 'En attente',
      Decision_Responsable__c = 'En attente',
      Nombre_Max_Etudiants__c = 2,
      Date_Proposition__c = Date.today()
    );
    insert new List<proposition_sujet__c>{ p1, p2 };

    Test.startTest();
    ResponsiblePortalController.ResponsibleDashboardDTO dash;
    ResponsiblePortalController.ProposalsPageDTO pageDto;
    System.runAs(respUser) {
      dash = ResponsiblePortalController.getResponsibleDashboardData();
      ResponsiblePortalController.submitProposalDecision(
        p1.Id,
        'Acceptée',
        'Approved for catalogue.'
      );
      ResponsiblePortalController.submitProposalDecision(
        p2.Id,
        'Modification demandée',
        'Clarify scope.'
      );
      pageDto = ResponsiblePortalController.getProposalsAndCatalogue();
    }
    Test.stopTest();

    System.assertEquals(2, dash.pendingCount);
    System.assertEquals('Professeur', dash.academicGrade);
    System.assertEquals('INGENIEUR', dash.responsibleType);
    System.assertEquals(2, pageDto.proposals.size());
    proposition_sujet__c updatedP1 = [
      SELECT Decision_Responsable__c
      FROM proposition_sujet__c
      WHERE Id = :p1.Id
    ];
    System.assertEquals('Acceptée', updatedP1.Decision_Responsable__c);
  }

  @IsTest
  static void testUnauthorizedTeacherDenied() {
    User normalTeacher = createUser('T2');
    insert new Enseignant__c(
      Nom__c = 'Normal',
      Prenom__c = 'Teacher',
      Matricule__c = 'TCH-8099',
      Grade__c = 'MA',
      Date_Recrutement__c = Date.today().addYears(-2),
      Utilisateur_Salesforce__c = normalTeacher.Id
    );

    Boolean threw = false;
    System.runAs(normalTeacher) {
      try {
        ResponsiblePortalController.getResponsibleDashboardData();
      } catch (AuraHandledException ex) {
        threw = true;
      }
    }
    System.assertEquals(
      true,
      threw,
      'Normal teacher must not access Responsible portal controller'
    );
  }

  private static User createResponsibleSetup(String suffix, String respType) {
    User u = createUser(suffix);
    Academic_Year__c ay = new Academic_Year__c(
      Name = 'AY-' + suffix,
      Start_Date__c = Date.newInstance(2026, 9, 1),
      End_Date__c = Date.newInstance(2027, 6, 30),
      Status__c = 'Active'
    );
    insert ay;

    Enseignant__c ens = new Enseignant__c(
      Nom__c = 'Resp' + suffix,
      Prenom__c = 'User',
      Matricule__c = 'TCH-' +
        suffix +
        '-' +
        String.valueOf(Math.abs(Crypto.getRandomInteger())).left(4),
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-3),
      Utilisateur_Salesforce__c = u.Id
    );
    insert ens;

    insert new Responsable_c__c(
      User__c = u.Id,
      Academic_Year__c = ay.Id,
      Type_responsable__c = respType
    );
    PermissionSet respPs = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'PFE_Responsable_Access'
      LIMIT 1
    ];
    insert new PermissionSetAssignment(
      AssigneeId = u.Id,
      PermissionSetId = respPs.Id
    );
    return u;
  }

  @IsTest
  static void testStudyPathAnalytics_EmptyDatasets() {
    User lmdUser = createResponsibleSetup('EM1', 'LMD');

    System.runAs(lmdUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO dto = ResponsiblePortalController.getStudyPathAnalytics();

      System.assertEquals('LMD', dto.studyPathLabel);
      System.assertEquals('Master', dto.studentTrack);
      System.assertEquals(0, dto.totalGraduatedStudents);
      System.assertEquals(0, dto.totalBranchStudents);
      System.assertEquals(8, dto.scoreHistogram.size());
      for (ResponsiblePortalController.HistogramBucket b : dto.scoreHistogram) {
        System.assertEquals(0, b.count);
      }
      System.assertEquals(4, dto.branchDistribution.size());
      System.assertEquals('SE', dto.branchDistribution[0].shortLabel);
      System.assertEquals(
        'Software Engineering',
        dto.branchDistribution[0].fullName
      );
      System.assertEquals(0, dto.branchDistribution[0].count);
      System.assertEquals('AI', dto.branchDistribution[1].shortLabel);
      System.assertEquals(
        'Artificial Intelligence',
        dto.branchDistribution[1].fullName
      );
      System.assertEquals(0, dto.branchDistribution[1].count);
      System.assertEquals('NET', dto.branchDistribution[2].shortLabel);
      System.assertEquals('Networks', dto.branchDistribution[2].fullName);
      System.assertEquals(0, dto.branchDistribution[2].count);
      System.assertEquals('SEC', dto.branchDistribution[3].shortLabel);
      System.assertEquals('Security', dto.branchDistribution[3].fullName);
      System.assertEquals(0, dto.branchDistribution[3].count);
    }
  }

  @IsTest
  static void testStudyPathAnalytics_LmdAndIngIsolation_GroupAndLatestPv() {
    User lmdUser = createResponsibleSetup('LM1', 'LMD');
    User ingUser = createResponsibleSetup('IN1', 'INGENIEUR');

    Etudiant__c mSe1 = new Etudiant__c(
      Prenom__c = 'M1',
      Nom__c = 'SE1',
      Email__c = 'm1se@univ.edu',
      Matricule__c = 'MAT-101',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 13,
      Specialite__c = 'Software Engineering'
    );
    Etudiant__c mAi1 = new Etudiant__c(
      Prenom__c = 'M2',
      Nom__c = 'AI1',
      Email__c = 'm2ai@univ.edu',
      Matricule__c = 'MAT-102',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14,
      Specialite__c = 'Artificial Intelligence'
    );
    Etudiant__c mNet1 = new Etudiant__c(
      Prenom__c = 'M3',
      Nom__c = 'NET1',
      Email__c = 'm3net@univ.edu',
      Matricule__c = 'MAT-103',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 12,
      Specialite__c = 'Networks'
    );
    Etudiant__c mBlank = new Etudiant__c(
      Prenom__c = 'M4',
      Nom__c = 'Blank',
      Email__c = 'm4bl@univ.edu',
      Matricule__c = 'MAT-104',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 11,
      Specialite__c = null
    );
    Etudiant__c mExited = new Etudiant__c(
      Prenom__c = 'M5',
      Nom__c = 'Exited',
      Email__c = 'm5ex@univ.edu',
      Matricule__c = 'MAT-105',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 10,
      Specialite__c = 'Software Engineering'
    );
    Etudiant__c ingSe1 = new Etudiant__c(
      Prenom__c = 'I1',
      Nom__c = 'ING1',
      Email__c = 'i1@univ.edu',
      Matricule__c = 'MAT-201',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 15,
      Moyenne_4eme_Annee__c = 15,
      Specialite__c = 'Networks'
    );
    insert new List<Etudiant__c>{ mSe1, mAi1, mNet1, mBlank, mExited, ingSe1 };

    Groupe_PFE__c grp = new Groupe_PFE__c(Chef_equipe__c = mAi1.Id);
    insert grp;

    // Duplicate active row for mAi1 + active row for mNet1 + Sorti row for mExited
    insert new List<Membre_Groupe__c>{
      new Membre_Groupe__c(
        Groupe__c = grp.Id,
        Etudiant__c = mAi1.Id,
        Statut__c = 'Actif'
      ),
      new Membre_Groupe__c(
        Groupe__c = grp.Id,
        Etudiant__c = mAi1.Id,
        Statut__c = 'Actif'
      ),
      new Membre_Groupe__c(
        Groupe__c = grp.Id,
        Etudiant__c = mNet1.Id,
        Statut__c = 'Actif'
      ),
      new Membre_Groupe__c(
        Groupe__c = grp.Id,
        Etudiant__c = mExited.Id,
        Statut__c = 'Sorti'
      )
    };

    PFE__c pfeInd = new PFE__c(Etudiant__c = mSe1.Id, Statut__c = 'Terminé');
    PFE__c pfeGrp = new PFE__c(Groupe__c = grp.Id, Statut__c = 'Terminé');
    PFE__c pfeIng = new PFE__c(Etudiant__c = ingSe1.Id, Statut__c = 'Terminé');
    insert new List<PFE__c>{ pfeInd, pfeGrp, pfeIng };

    Soutenance__c soutInd = new Soutenance__c(
      PFE__c = pfeInd.Id,
      Date_Soutenance__c = Date.today().addDays(-2)
    );
    Soutenance__c soutGrp = new Soutenance__c(
      PFE__c = pfeGrp.Id,
      Date_Soutenance__c = Date.today().addDays(-1)
    );
    Soutenance__c soutIng = new Soutenance__c(
      PFE__c = pfeIng.Id,
      Date_Soutenance__c = Date.today()
    );
    insert new List<Soutenance__c>{ soutInd, soutGrp, soutIng };

    // mSe1 has an older Admis PV (9.00) and a newer Admis PV (16.50) + non-Admis Valide PV (19.00)
    // mAi1 & mNet1 share group PV (14.50)
    // ingSe1 has Admis PV (18.50) — must only show for ING Responsible
    insert new List<Proces_Verbal__c>{
      new Proces_Verbal__c(
        Soutenance__c = soutInd.Id,
        Decision_Finale__c = 'Admis',
        Note_Finale__c = 9.00,
        Date_PV__c = Date.today().addDays(-10)
      ),
      new Proces_Verbal__c(
        Soutenance__c = soutInd.Id,
        Decision_Finale__c = 'Admis',
        Note_Finale__c = 16.50,
        Date_PV__c = Date.today().addDays(-1)
      ),
      new Proces_Verbal__c(
        Soutenance__c = soutInd.Id,
        Decision_Finale__c = 'Validé',
        Note_Finale__c = 19.00,
        Date_PV__c = Date.today()
      ),
      new Proces_Verbal__c(
        Soutenance__c = soutGrp.Id,
        Decision_Finale__c = 'Admis',
        Note_Finale__c = 14.50,
        Date_PV__c = Date.today().addDays(-1)
      ),
      new Proces_Verbal__c(
        Soutenance__c = soutGrp.Id,
        Decision_Finale__c = 'Ajourné',
        Note_Finale__c = 6.00,
        Date_PV__c = Date.today()
      ),
      new Proces_Verbal__c(
        Soutenance__c = soutIng.Id,
        Decision_Finale__c = 'Admis',
        Note_Finale__c = 18.50,
        Date_PV__c = Date.today()
      )
    };

    System.runAs(lmdUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO lmdDto = ResponsiblePortalController.getStudyPathAnalytics();

      System.assertEquals('LMD', lmdDto.studyPathLabel);
      // mSe1 (16.50), mAi1 (14.50, deduplicated), mNet1 (14.50) = 3 graduated Master students
      System.assertEquals(3, lmdDto.totalGraduatedStudents);
      System.assertEquals(
        0,
        lmdDto.scoreHistogram[2].count,
        'Older 9.00 PV must be ignored'
      );
      System.assertEquals(
        2,
        lmdDto.scoreHistogram[5].count,
        '14-16 should have 2 active group members'
      );
      System.assertEquals(
        1,
        lmdDto.scoreHistogram[6].count,
        '16-18 should have mSe1 latest 16.50'
      );
      System.assertEquals(
        0,
        lmdDto.scoreHistogram[7].count,
        'Valide 19.00 and ING 18.50 must be excluded'
      );

      // Master branches: SE=2 (mSe1, mExited), AI=1 (mAi1), NET=1 (mNet1), SEC=0; mBlank excluded
      System.assertEquals(4, lmdDto.totalBranchStudents);
      System.assertEquals(4, lmdDto.branchDistribution.size());
      System.assertEquals(2, lmdDto.branchDistribution[0].count);
      System.assertEquals(1, lmdDto.branchDistribution[1].count);
      System.assertEquals(1, lmdDto.branchDistribution[2].count);
      System.assertEquals('SEC', lmdDto.branchDistribution[3].shortLabel);
      System.assertEquals(0, lmdDto.branchDistribution[3].count);
    }

    System.runAs(ingUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO ingDto = ResponsiblePortalController.getStudyPathAnalytics();

      System.assertEquals('INGENIEUR', ingDto.studyPathLabel);
      System.assertEquals(1, ingDto.totalGraduatedStudents);
      System.assertEquals(
        1,
        ingDto.scoreHistogram[7].count,
        '18-20 should contain ingSe1 18.50'
      );
      System.assertEquals(1, ingDto.totalBranchStudents);
      System.assertEquals(3, ingDto.branchDistribution.size());
      System.assertEquals(0, ingDto.branchDistribution[0].count);
      System.assertEquals(0, ingDto.branchDistribution[1].count);
      System.assertEquals(1, ingDto.branchDistribution[2].count);
    }
  }

  @IsTest
  static void testStudyPathAnalytics_AllHistogramBoundaries() {
    User lmdUser = createResponsibleSetup('BND', 'LMD');

    List<Decimal> scores = new List<Decimal>{
      0.00,
      4.99,
      5.00,
      7.99,
      8.00,
      9.99,
      10.00,
      11.99,
      12.00,
      13.99,
      14.00,
      15.99,
      16.00,
      17.99,
      18.00,
      20.00
    };

    List<Etudiant__c> students = new List<Etudiant__c>();
    for (Integer i = 0; i < scores.size(); i++) {
      students.add(
        new Etudiant__c(
          Prenom__c = 'B',
          Nom__c = 'S' + i,
          Email__c = 'bs' + i + '@univ.edu',
          Matricule__c = 'BND-' + i,
          Type_Etudiant__c = 'Master',
          Moyenne_M1__c = 12,
          Specialite__c = 'Software Engineering'
        )
      );
    }
    insert students;

    List<PFE__c> pfes = new List<PFE__c>();
    for (Etudiant__c stu : students) {
      pfes.add(new PFE__c(Etudiant__c = stu.Id, Statut__c = 'Terminé'));
    }
    insert pfes;

    List<Soutenance__c> souts = new List<Soutenance__c>();
    for (PFE__c p : pfes) {
      souts.add(
        new Soutenance__c(PFE__c = p.Id, Date_Soutenance__c = Date.today())
      );
    }
    insert souts;

    List<Proces_Verbal__c> pvs = new List<Proces_Verbal__c>();
    for (Integer i = 0; i < scores.size(); i++) {
      pvs.add(
        new Proces_Verbal__c(
          Soutenance__c = souts[i].Id,
          Decision_Finale__c = 'Admis',
          Note_Finale__c = scores[i],
          Date_PV__c = Date.today()
        )
      );
    }
    insert pvs;

    System.runAs(lmdUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO dto = ResponsiblePortalController.getStudyPathAnalytics();

      System.assertEquals(16, dto.totalGraduatedStudents);
      for (Integer i = 0; i < 8; i++) {
        System.assertEquals(
          2,
          dto.scoreHistogram[i].count,
          'Bucket ' + i + ' must have 2 boundary scores'
        );
      }
    }
  }

  @IsTest
  static void testStudyPathAnalytics_UnauthorizedTeacherDenied() {
    User teacherUser = createUser('UT1');
    insert new Enseignant__c(
      Nom__c = 'Regular',
      Prenom__c = 'Teacher',
      Matricule__c = 'TCH-UNAUTH',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-2),
      Utilisateur_Salesforce__c = teacherUser.Id
    );

    Boolean threw = false;
    System.runAs(teacherUser) {
      try {
        ResponsiblePortalController.getStudyPathAnalytics();
      } catch (AuraHandledException ex) {
        threw = true;
      }
    }
    System.assertEquals(
      true,
      threw,
      'Non-Responsible teacher must be denied analytics access'
    );
  }

  @IsTest
  static void testStudyPathAnalytics_LmdSecurityIncluded_IngExcluded() {
    User lmdUser = createResponsibleSetup('SEC1', 'LMD');
    User ingUser = createResponsibleSetup('SEC2', 'INGENIEUR');

    insert new List<Etudiant__c>{
      new Etudiant__c(
        Prenom__c = 'S1',
        Nom__c = 'Master',
        Email__c = 's1.sec@university.edu',
        Matricule__c = 'ETU-SEC1',
        Type_Etudiant__c = 'Master',
        Specialite__c = 'Software Engineering',
        Moyenne_M1__c = 13.0
      ),
      new Etudiant__c(
        Prenom__c = 'S2',
        Nom__c = 'Master',
        Email__c = 's2.sec@university.edu',
        Matricule__c = 'ETU-SEC2',
        Type_Etudiant__c = 'Master',
        Specialite__c = 'Artificial Intelligence',
        Moyenne_M1__c = 13.5
      ),
      new Etudiant__c(
        Prenom__c = 'S3',
        Nom__c = 'Master',
        Email__c = 's3.sec@university.edu',
        Matricule__c = 'ETU-SEC3',
        Type_Etudiant__c = 'Master',
        Specialite__c = 'Networks',
        Moyenne_M1__c = 14.0
      ),
      new Etudiant__c(
        Prenom__c = 'S4',
        Nom__c = 'Master',
        Email__c = 's4.sec@university.edu',
        Matricule__c = 'ETU-SEC4',
        Type_Etudiant__c = 'Master',
        Specialite__c = 'Security',
        Moyenne_M1__c = 14.5
      ),
      new Etudiant__c(
        Prenom__c = 'I1',
        Nom__c = 'Ing',
        Email__c = 'i1.sec@university.edu',
        Matricule__c = 'ETU-ISEC1',
        Type_Etudiant__c = 'Ingenieur',
        Specialite__c = 'Security',
        Moyenne_3eme_Annee__c = 14.0,
        Moyenne_4eme_Annee__c = 14.5
      )
    };

    System.runAs(lmdUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO lmdDto = ResponsiblePortalController.getStudyPathAnalytics();
      System.assertEquals(4, lmdDto.totalBranchStudents);
      System.assertEquals(4, lmdDto.branchDistribution.size());
      System.assertEquals('SEC', lmdDto.branchDistribution[3].shortLabel);
      System.assertEquals('Security', lmdDto.branchDistribution[3].fullName);
      System.assertEquals(1, lmdDto.branchDistribution[3].count);
      System.assertEquals(25.0, lmdDto.branchDistribution[3].percentage);
    }

    System.runAs(ingUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO ingDto = ResponsiblePortalController.getStudyPathAnalytics();
      System.assertEquals(0, ingDto.totalBranchStudents);
      System.assertEquals(3, ingDto.branchDistribution.size());
    }
  }
}