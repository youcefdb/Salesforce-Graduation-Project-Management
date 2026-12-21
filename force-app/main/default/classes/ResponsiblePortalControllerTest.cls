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
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14.0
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
    System.assertEquals(
      0,
      dash.pendingProposals.size(),
      'Legacy proposition_sujet__c records must not appear in Sujet_PFE__c pending preview.'
    );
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
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert new PermissionSetAssignment(
        AssigneeId = u.Id,
        PermissionSetId = respPs.Id
      );
    }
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

    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    Sp_cialit__c aiSpec = new Sp_cialit__c(Name = 'Artificial Intelligence');
    Sp_cialit__c netSpec = new Sp_cialit__c(Name = 'Networks');
    Sp_cialit__c secSpec = new Sp_cialit__c(Name = 'Security');
    insert new List<Sp_cialit__c>{ seSpec, aiSpec, netSpec, secSpec };

    Etudiant__c mSe1 = new Etudiant__c(
      Prenom__c = 'M1',
      Nom__c = 'SE1',
      Email__c = 'm1se@univ.edu',
      Matricule__c = 'MAT-101',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 13,
      Sp_cialit__c = seSpec.Id,
      Specialite__c = null
    );
    Etudiant__c mAi1 = new Etudiant__c(
      Prenom__c = 'M2',
      Nom__c = 'AI1',
      Email__c = 'm2ai@univ.edu',
      Matricule__c = 'MAT-102',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14,
      Sp_cialit__c = aiSpec.Id,
      Specialite__c = 'Networks'
    );
    Etudiant__c mNet1 = new Etudiant__c(
      Prenom__c = 'M3',
      Nom__c = 'NET1',
      Email__c = 'm3net@univ.edu',
      Matricule__c = 'MAT-103',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 12,
      Sp_cialit__c = netSpec.Id,
      Specialite__c = 'Networks'
    );
    Etudiant__c mBlank = new Etudiant__c(
      Prenom__c = 'M4',
      Nom__c = 'Blank',
      Email__c = 'm4bl@univ.edu',
      Matricule__c = 'MAT-104',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 11,
      Sp_cialit__c = null,
      Specialite__c = null
    );
    Etudiant__c mExited = new Etudiant__c(
      Prenom__c = 'M5',
      Nom__c = 'Exited',
      Email__c = 'm5ex@univ.edu',
      Matricule__c = 'MAT-105',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 10,
      Sp_cialit__c = seSpec.Id,
      Specialite__c = null
    );
    Etudiant__c ingSe1 = new Etudiant__c(
      Prenom__c = 'I1',
      Nom__c = 'ING1',
      Email__c = 'i1@univ.edu',
      Matricule__c = 'MAT-201',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 15,
      Moyenne_4eme_Annee__c = 15,
      Sp_cialit__c = netSpec.Id,
      Specialite__c = null
    );
    Etudiant__c ingSec = new Etudiant__c(
      Prenom__c = 'I2',
      Nom__c = 'INGSEC',
      Email__c = 'i2@univ.edu',
      Matricule__c = 'MAT-202',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 14,
      Moyenne_4eme_Annee__c = 14,
      Sp_cialit__c = secSpec.Id,
      Specialite__c = null
    );
    insert new List<Etudiant__c>{
      mSe1,
      mAi1,
      mNet1,
      mBlank,
      mExited,
      ingSe1,
      ingSec
    };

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
  static void testSubmitProposalDecisionNotificationSecurity() {
    User respUser = createUser('RN1');
    User teacherUser = createUser('TN1');
    User studentUser = createUser('SN1');

    Academic_Year__c ay = new Academic_Year__c(
      Name = '2026-2027',
      Start_Date__c = Date.newInstance(2026, 9, 1),
      End_Date__c = Date.newInstance(2027, 6, 30),
      Status__c = 'Active'
    );
    insert ay;

    Enseignant__c respTeacher = new Enseignant__c(
      Nom__c = 'Resp',
      Prenom__c = 'Notif',
      Matricule__c = 'TCH-8101',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-5),
      Utilisateur_Salesforce__c = respUser.Id
    );
    Enseignant__c regularTeacher = new Enseignant__c(
      Nom__c = 'Reg',
      Prenom__c = 'Teacher',
      Matricule__c = 'TCH-8102',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-3),
      Utilisateur_Salesforce__c = teacherUser.Id
    );
    insert new List<Enseignant__c>{ respTeacher, regularTeacher };

    insert new Responsable_c__c(
      Name = 'Notif Resp - 2026-2027',
      User__c = respUser.Id,
      Academic_Year__c = ay.Id,
      Type_responsable__c = 'INGENIEUR'
    );

    Sp_cialit__c spec = new Sp_cialit__c(Name = 'IA & Data');
    insert spec;

    Etudiant__c etu = new Etudiant__c(
      Prenom__c = 'Amine',
      Nom__c = 'Kaci',
      Email__c = 'amine.kaci@university.edu',
      Matricule__c = 'ETU-8101',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 14.0,
      Moyenne_4eme_Annee__c = 15.0,
      Utilisateur_Salesforce__c = studentUser.Id
    );
    insert etu;

    proposition_sujet__c prop = new proposition_sujet__c(
      Name = 'Secure Notif Subject',
      Description__c = 'Security test',
      Technologies__c = 'Apex',
      Specialite__c = spec.Id,
      Etudiant_Propose__c = etu.Id,
      Encadrant_Souhaite__c = regularTeacher.Id,
      Decision_Enseignant__c = 'En attente',
      Type_Sujets__c = 'classique',
      Type_Sujet__c = 'En attente',
      Decision_Responsable__c = 'En attente',
      Nombre_Max_Etudiants__c = 1,
      Date_Proposition__c = Date.today()
    );
    insert prop;

    Boolean unauthorizedDenied = false;
    System.runAs(teacherUser) {
      try {
        ResponsiblePortalController.submitProposalDecision(
          prop.Id,
          'Refusée',
          'Unauthorized attempt'
        );
      } catch (AuraHandledException ex) {
        unauthorizedDenied = true;
      }
    }
    System.assertEquals(
      true,
      unauthorizedDenied,
      'Non-Responsible user must not be able to submit proposal decisions or create notifications.'
    );
    System.assertEquals(
      0,
      [
        SELECT COUNT()
        FROM Notification__c
        WHERE Destinataire__c = :studentUser.Id
      ]
    );

    System.runAs(respUser) {
      ResponsiblePortalController.submitProposalDecision(
        prop.Id,
        'Modification demandée',
        'Add architecture diagram.'
      );
    }

    List<Notification__c> notifs = [
      SELECT Destinataire__c, Titre__c, Message__c, Type_Notification__c
      FROM Notification__c
      WHERE Destinataire__c = :studentUser.Id
    ];
    System.assertEquals(1, notifs.size());
    System.assertEquals(studentUser.Id, notifs[0].Destinataire__c);
    System.assertEquals(
      'PFE Subject Modification Requested',
      notifs[0].Titre__c
    );
    System.assertEquals(
      true,
      notifs[0].Message__c.contains('Add architecture diagram.')
    );
    System.assertEquals('Sujet', notifs[0].Type_Notification__c);
  }

  @IsTest
  static void testStudyPathAnalytics_GraduationScoresBySpecialization() {
    User lmdUser = createResponsibleSetup('GS1', 'LMD');
    User ingUser = createResponsibleSetup('GS2', 'INGENIEUR');

    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    Sp_cialit__c aiSpec = new Sp_cialit__c(Name = 'Artificial Intelligence');
    Sp_cialit__c netSpec = new Sp_cialit__c(Name = 'Networks');
    Sp_cialit__c secSpec = new Sp_cialit__c(Name = 'Security');
    insert new List<Sp_cialit__c>{ seSpec, aiSpec, netSpec, secSpec };

    // Master students: legacy Specialite__c intentionally differs from Sp_cialit__c lookup
    Etudiant__c mSe1 = new Etudiant__c(
      Prenom__c = 'L1',
      Nom__c = 'SE1',
      Email__c = 'l1se@univ.edu',
      Matricule__c = 'MAT-GS-1',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14,
      Specialite__c = 'Networks',
      Sp_cialit__c = seSpec.Id
    );
    Etudiant__c mSe2 = new Etudiant__c(
      Prenom__c = 'L2',
      Nom__c = 'SE2',
      Email__c = 'l2se@univ.edu',
      Matricule__c = 'MAT-GS-2',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 15,
      Sp_cialit__c = seSpec.Id
    );
    Etudiant__c mSec = new Etudiant__c(
      Prenom__c = 'L3',
      Nom__c = 'SEC',
      Email__c = 'l3sec@univ.edu',
      Matricule__c = 'MAT-GS-3',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 16,
      Sp_cialit__c = secSpec.Id
    );
    Etudiant__c ingAi = new Etudiant__c(
      Prenom__c = 'I1',
      Nom__c = 'INGAI',
      Email__c = 'i1ai@univ.edu',
      Matricule__c = 'MAT-GS-4',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 14,
      Moyenne_4eme_Annee__c = 15,
      Sp_cialit__c = aiSpec.Id
    );
    insert new List<Etudiant__c>{ mSe1, mSe2, mSec, ingAi };

    Groupe_PFE__c grp = new Groupe_PFE__c(Chef_equipe__c = mSe1.Id);
    insert grp;
    // Duplicate active membership for mSe1 must be deduplicated
    insert new List<Membre_Groupe__c>{
      new Membre_Groupe__c(
        Groupe__c = grp.Id,
        Etudiant__c = mSe1.Id,
        Statut__c = 'Actif'
      ),
      new Membre_Groupe__c(
        Groupe__c = grp.Id,
        Etudiant__c = mSe1.Id,
        Statut__c = 'Actif'
      ),
      new Membre_Groupe__c(
        Groupe__c = grp.Id,
        Etudiant__c = mSe2.Id,
        Statut__c = 'Actif'
      )
    };

    PFE__c pfeGrp = new PFE__c(Groupe__c = grp.Id, Statut__c = 'Terminé');
    PFE__c pfeSec = new PFE__c(Etudiant__c = mSec.Id, Statut__c = 'Terminé');
    PFE__c pfeIng = new PFE__c(Etudiant__c = ingAi.Id, Statut__c = 'Terminé');
    insert new List<PFE__c>{ pfeGrp, pfeSec, pfeIng };

    Soutenance__c soutGrp = new Soutenance__c(
      PFE__c = pfeGrp.Id,
      Date_Soutenance__c = Date.today().addDays(-1)
    );
    Soutenance__c soutSec = new Soutenance__c(
      PFE__c = pfeSec.Id,
      Date_Soutenance__c = Date.today()
    );
    Soutenance__c soutIng = new Soutenance__c(
      PFE__c = pfeIng.Id,
      Date_Soutenance__c = Date.today()
    );
    insert new List<Soutenance__c>{ soutGrp, soutSec, soutIng };

    insert new List<Proces_Verbal__c>{
      // Older Admis PV ignored for latest selection
      new Proces_Verbal__c(
        Soutenance__c = soutGrp.Id,
        Decision_Finale__c = 'Admis',
        Note_Finale__c = 10.00,
        Date_PV__c = Date.today().addDays(-10)
      ),
      // Latest Admis PV for group (mSe1 + mSe2 each get 16.00 once -> SE avg = 16.00)
      new Proces_Verbal__c(
        Soutenance__c = soutGrp.Id,
        Decision_Finale__c = 'Admis',
        Note_Finale__c = 16.00,
        Date_PV__c = Date.today().addDays(-1)
      ),
      new Proces_Verbal__c(
        Soutenance__c = soutSec.Id,
        Decision_Finale__c = 'Admis',
        Note_Finale__c = 18.00,
        Date_PV__c = Date.today()
      ),
      new Proces_Verbal__c(
        Soutenance__c = soutIng.Id,
        Decision_Finale__c = 'Admis',
        Note_Finale__c = 17.50,
        Date_PV__c = Date.today()
      )
    };

    System.runAs(lmdUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO lmdDto = ResponsiblePortalController.getStudyPathAnalytics();
      System.assertEquals(4, lmdDto.graduationScoresByBranch.size());
      System.assertEquals('SE', lmdDto.graduationScoresByBranch[0].shortLabel);
      System.assertEquals(
        16.00,
        lmdDto.graduationScoresByBranch[0].averageScore
      );
      System.assertEquals(2, lmdDto.graduationScoresByBranch[0].studentCount);
      System.assertEquals('AI', lmdDto.graduationScoresByBranch[1].shortLabel);
      System.assertEquals(0, lmdDto.graduationScoresByBranch[1].studentCount);
      System.assertEquals('NET', lmdDto.graduationScoresByBranch[2].shortLabel);
      System.assertEquals(0, lmdDto.graduationScoresByBranch[2].studentCount);
      System.assertEquals('SEC', lmdDto.graduationScoresByBranch[3].shortLabel);
      System.assertEquals(
        18.00,
        lmdDto.graduationScoresByBranch[3].averageScore
      );
      System.assertEquals(1, lmdDto.graduationScoresByBranch[3].studentCount);
    }

    System.runAs(ingUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO ingDto = ResponsiblePortalController.getStudyPathAnalytics();
      System.assertEquals(3, ingDto.graduationScoresByBranch.size());
      System.assertEquals('AI', ingDto.graduationScoresByBranch[1].shortLabel);
      System.assertEquals(
        17.50,
        ingDto.graduationScoresByBranch[1].averageScore
      );
      System.assertEquals(1, ingDto.graduationScoresByBranch[1].studentCount);
    }
  }

  @IsTest
  static void testStudyPathAnalytics_PerformanceOverview_LmdAndIngIsolation() {
    User lmdUser = createResponsibleSetup('PO1', 'LMD');
    User ingUser = createResponsibleSetup('PO2', 'INGENIEUR');

    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    Sp_cialit__c aiSpec = new Sp_cialit__c(Name = 'Artificial Intelligence');
    Sp_cialit__c netSpec = new Sp_cialit__c(Name = 'Networks');
    Sp_cialit__c secSpec = new Sp_cialit__c(Name = 'Security');
    insert new List<Sp_cialit__c>{ seSpec, aiSpec, netSpec, secSpec };

    insert new List<Etudiant__c>{
      // LMD: SE (14 + 16) / 2 = 15.00; SEC = 17.00
      new Etudiant__c(
        Prenom__c = 'P1',
        Nom__c = 'LmdSe1',
        Email__c = 'p1@univ.edu',
        Matricule__c = 'MAT-PO-1',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 14.00,
        Sp_cialit__c = seSpec.Id
      ),
      new Etudiant__c(
        Prenom__c = 'P2',
        Nom__c = 'LmdSe2',
        Email__c = 'p2@univ.edu',
        Matricule__c = 'MAT-PO-2',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 16.00,
        Sp_cialit__c = seSpec.Id
      ),
      new Etudiant__c(
        Prenom__c = 'P4',
        Nom__c = 'LmdSec',
        Email__c = 'p4@univ.edu',
        Matricule__c = 'MAT-PO-4',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 17.00,
        Sp_cialit__c = secSpec.Id
      ),
      // ING: AI ((12+16)/2 = 14, (18+18)/2 = 18) -> avg = 16.00; SEC excluded
      new Etudiant__c(
        Prenom__c = 'P5',
        Nom__c = 'IngAi1',
        Email__c = 'p5@univ.edu',
        Matricule__c = 'MAT-PO-5',
        Type_Etudiant__c = 'Ingenieur',
        Moyenne_3eme_Annee__c = 12.00,
        Moyenne_4eme_Annee__c = 16.00,
        Sp_cialit__c = aiSpec.Id
      ),
      new Etudiant__c(
        Prenom__c = 'P6',
        Nom__c = 'IngAi2',
        Email__c = 'p6@univ.edu',
        Matricule__c = 'MAT-PO-6',
        Type_Etudiant__c = 'Ingenieur',
        Moyenne_3eme_Annee__c = 18.00,
        Moyenne_4eme_Annee__c = 18.00,
        Sp_cialit__c = aiSpec.Id
      ),
      new Etudiant__c(
        Prenom__c = 'P9',
        Nom__c = 'IngSecExcluded',
        Email__c = 'p9@univ.edu',
        Matricule__c = 'MAT-PO-9',
        Type_Etudiant__c = 'Ingenieur',
        Moyenne_3eme_Annee__c = 15.00,
        Moyenne_4eme_Annee__c = 15.00,
        Sp_cialit__c = secSpec.Id
      )
    };

    // Verify NULL academic average exclusion (cannot be inserted due to org Validation Rule)
    ResponsiblePortalController.StudyPathAnalyticsDTO nullLmd = ResponsiblePortalController.computePerformanceForStudents(
      new List<Etudiant__c>{
        new Etudiant__c(Moyenne_M1__c = null, Sp_cialit__r = seSpec),
        new Etudiant__c(Moyenne_M1__c = 15.00, Sp_cialit__r = seSpec)
      },
      'Master'
    );
    System.assertEquals(1, nullLmd.totalPerformanceStudents);
    System.assertEquals(15.00, nullLmd.performanceByBranch[0].averageScore);

    ResponsiblePortalController.StudyPathAnalyticsDTO nullIng = ResponsiblePortalController.computePerformanceForStudents(
      new List<Etudiant__c>{
        new Etudiant__c(
          Moyenne_3eme_Annee__c = null,
          Moyenne_4eme_Annee__c = 15.00,
          Sp_cialit__r = aiSpec
        ),
        new Etudiant__c(
          Moyenne_3eme_Annee__c = 15.00,
          Moyenne_4eme_Annee__c = null,
          Sp_cialit__r = netSpec
        ),
        new Etudiant__c(
          Moyenne_3eme_Annee__c = 12.00,
          Moyenne_4eme_Annee__c = 16.00,
          Sp_cialit__r = aiSpec
        )
      },
      'Ingenieur'
    );
    System.assertEquals(1, nullIng.totalPerformanceStudents);
    System.assertEquals(14.00, nullIng.performanceByBranch[1].averageScore);
    System.assertEquals(0, nullIng.performanceByBranch[2].studentCount);

    System.runAs(lmdUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO lmdDto = ResponsiblePortalController.getStudyPathAnalytics();
      System.assertEquals(3, lmdDto.totalPerformanceStudents);
      System.assertEquals(4, lmdDto.performanceByBranch.size());
      System.assertEquals('SE', lmdDto.performanceByBranch[0].shortLabel);
      System.assertEquals(15.00, lmdDto.performanceByBranch[0].averageScore);
      System.assertEquals(2, lmdDto.performanceByBranch[0].studentCount);
      System.assertEquals('AI', lmdDto.performanceByBranch[1].shortLabel);
      System.assertEquals(0, lmdDto.performanceByBranch[1].studentCount);
      System.assertEquals('NET', lmdDto.performanceByBranch[2].shortLabel);
      System.assertEquals(0, lmdDto.performanceByBranch[2].studentCount);
      System.assertEquals('SEC', lmdDto.performanceByBranch[3].shortLabel);
      System.assertEquals(17.00, lmdDto.performanceByBranch[3].averageScore);
      System.assertEquals(1, lmdDto.performanceByBranch[3].studentCount);
    }

    System.runAs(ingUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO ingDto = ResponsiblePortalController.getStudyPathAnalytics();
      System.assertEquals(2, ingDto.totalPerformanceStudents);
      System.assertEquals(3, ingDto.performanceByBranch.size());
      System.assertEquals('SE', ingDto.performanceByBranch[0].shortLabel);
      System.assertEquals(0, ingDto.performanceByBranch[0].studentCount);
      System.assertEquals('AI', ingDto.performanceByBranch[1].shortLabel);
      System.assertEquals(16.00, ingDto.performanceByBranch[1].averageScore);
      System.assertEquals(2, ingDto.performanceByBranch[1].studentCount);
      System.assertEquals('NET', ingDto.performanceByBranch[2].shortLabel);
      System.assertEquals(0, ingDto.performanceByBranch[2].studentCount);
    }
  }

  @IsTest
  static void testStudyPathAnalytics_BranchCategories_LmdIncludesZeroSecAndIngExcludesSec() {
    User lmdUser = createResponsibleSetup('BC1', 'LMD');
    User ingUser = createResponsibleSetup('BC2', 'INGENIEUR');

    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    Sp_cialit__c aiSpec = new Sp_cialit__c(Name = 'Artificial Intelligence');
    Sp_cialit__c netSpec = new Sp_cialit__c(Name = 'Networks');
    Sp_cialit__c secSpec = new Sp_cialit__c(Name = 'Security');
    insert new List<Sp_cialit__c>{ seSpec, aiSpec, netSpec, secSpec };

    insert new List<Etudiant__c>{
      // LMD students (no Security student -> SEC must still appear with count 0)
      new Etudiant__c(
        Prenom__c = 'L1',
        Nom__c = 'Se',
        Email__c = 'bc1@univ.edu',
        Matricule__c = 'MAT-BC-1',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 14.00,
        Sp_cialit__c = seSpec.Id
      ),
      new Etudiant__c(
        Prenom__c = 'L2',
        Nom__c = 'Ai',
        Email__c = 'bc2@univ.edu',
        Matricule__c = 'MAT-BC-2',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 15.00,
        Sp_cialit__c = aiSpec.Id
      ),
      new Etudiant__c(
        Prenom__c = 'L3',
        Nom__c = 'Net',
        Email__c = 'bc3@univ.edu',
        Matricule__c = 'MAT-BC-3',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 13.00,
        Sp_cialit__c = netSpec.Id
      ),
      // INGENIEUR students (includes a Security student -> SEC must still be excluded)
      new Etudiant__c(
        Prenom__c = 'I1',
        Nom__c = 'Se',
        Email__c = 'bc4@univ.edu',
        Matricule__c = 'MAT-BC-4',
        Type_Etudiant__c = 'Ingenieur',
        Moyenne_3eme_Annee__c = 14.00,
        Moyenne_4eme_Annee__c = 15.00,
        Sp_cialit__c = seSpec.Id
      ),
      new Etudiant__c(
        Prenom__c = 'I2',
        Nom__c = 'Sec',
        Email__c = 'bc5@univ.edu',
        Matricule__c = 'MAT-BC-5',
        Type_Etudiant__c = 'Ingenieur',
        Moyenne_3eme_Annee__c = 16.00,
        Moyenne_4eme_Annee__c = 17.00,
        Sp_cialit__c = secSpec.Id
      )
    };

    System.runAs(lmdUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO lmdDto = ResponsiblePortalController.getStudyPathAnalytics();
      System.assertEquals(3, lmdDto.totalBranchStudents);
      System.assertEquals(4, lmdDto.branchDistribution.size());
      System.assertEquals('SE', lmdDto.branchDistribution[0].shortLabel);
      System.assertEquals(1, lmdDto.branchDistribution[0].count);
      System.assertEquals('AI', lmdDto.branchDistribution[1].shortLabel);
      System.assertEquals(1, lmdDto.branchDistribution[1].count);
      System.assertEquals('NET', lmdDto.branchDistribution[2].shortLabel);
      System.assertEquals(1, lmdDto.branchDistribution[2].count);
      System.assertEquals('SEC', lmdDto.branchDistribution[3].shortLabel);
      System.assertEquals(0, lmdDto.branchDistribution[3].count);
    }

    System.runAs(ingUser) {
      ResponsiblePortalController.StudyPathAnalyticsDTO ingDto = ResponsiblePortalController.getStudyPathAnalytics();
      System.assertEquals(1, ingDto.totalBranchStudents);
      System.assertEquals(3, ingDto.branchDistribution.size());
      System.assertEquals('SE', ingDto.branchDistribution[0].shortLabel);
      System.assertEquals(1, ingDto.branchDistribution[0].count);
      System.assertEquals('AI', ingDto.branchDistribution[1].shortLabel);
      System.assertEquals(0, ingDto.branchDistribution[1].count);
      System.assertEquals('NET', ingDto.branchDistribution[2].shortLabel);
      System.assertEquals(0, ingDto.branchDistribution[2].count);
      for (
        ResponsiblePortalController.BranchSlice slice : ingDto.branchDistribution
      ) {
        System.assertNotEquals(
          'SEC',
          slice.shortLabel,
          'SEC must never appear in INGENIEUR branch distribution'
        );
      }
    }
  }

  @IsTest
  static void testDashboardKpis_TeacherSubjectsAndBothLifecycle() {
    User lmdRespUser = createUser('RLMDKPI');
    User ingRespUser = createUser('RINGKPI');
    User teacherUser = createUser('TCHKPI');
    List<PermissionSet> psList = [
      SELECT Id
      FROM PermissionSet
      WHERE Name IN ('PFE_Responsable_Access', 'PFE_Responsable_Decision')
    ];
    List<PermissionSetAssignment> psas = new List<PermissionSetAssignment>();
    for (PermissionSet ps : psList) {
      psas.add(
        new PermissionSetAssignment(
          AssigneeId = lmdRespUser.Id,
          PermissionSetId = ps.Id
        )
      );
      psas.add(
        new PermissionSetAssignment(
          AssigneeId = ingRespUser.Id,
          PermissionSetId = ps.Id
        )
      );
    }
    if (!psas.isEmpty()) {
      insert psas;
    }

    Enseignant__c lmdEns = new Enseignant__c(
      Nom__c = 'LmdResp',
      Prenom__c = 'Kpi',
      Matricule__c = 'TCH-KPI-LMD',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-5),
      Utilisateur_Salesforce__c = lmdRespUser.Id
    );
    Enseignant__c ingEns = new Enseignant__c(
      Nom__c = 'IngResp',
      Prenom__c = 'Kpi',
      Matricule__c = 'TCH-KPI-ING',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-5),
      Utilisateur_Salesforce__c = ingRespUser.Id
    );
    Enseignant__c teacher = new Enseignant__c(
      Nom__c = 'Proposer',
      Prenom__c = 'Kpi',
      Matricule__c = 'TCH-KPI-PROP',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-3),
      Utilisateur_Salesforce__c = teacherUser.Id
    );
    insert new List<Enseignant__c>{ lmdEns, ingEns, teacher };

    Academic_Year__c ay = new Academic_Year__c(
      Name = '2025-2026',
      Start_Date__c = Date.newInstance(2025, 9, 1),
      End_Date__c = Date.newInstance(2026, 6, 30),
      Status__c = 'Active'
    );
    insert ay;

    insert new List<Responsable_c__c>{
      new Responsable_c__c(
        Name = 'Resp LMD KPI',
        Type_responsable__c = 'LMD',
        Academic_Year__c = ay.Id,
        User__c = lmdRespUser.Id
      ),
      new Responsable_c__c(
        Name = 'Resp ING KPI',
        Type_responsable__c = 'INGENIEUR',
        Academic_Year__c = ay.Id,
        User__c = ingRespUser.Id
      )
    };

    Sujet_PFE__c lmdPending = new Sujet_PFE__c(
      Name = 'LMD Pending',
      Description__c = 'Pending LMD subject',
      Type_de_proposition__c = 'Enseignant',
      Statut__c = 'En attente',
      Study_Path__c = 'LMD',
      Specialites_LMD__c = 'Security',
      Encadrant__c = teacher.Id,
      Date_de_proposition__c = Date.today()
    );
    Sujet_PFE__c bothSubject = new Sujet_PFE__c(
      Name = 'BOTH Pending',
      Description__c = 'Pending BOTH subject',
      Type_de_proposition__c = 'Enseignant',
      Statut__c = 'En attente',
      Study_Path__c = 'BOTH',
      Specialites_LMD__c = 'Software Engineering',
      Specialites_INGENIEUR__c = 'Networks',
      Encadrant__c = teacher.Id,
      Date_de_proposition__c = Date.today()
    );
    Sujet_PFE__c refusedSubject = new Sujet_PFE__c(
      Name = 'LMD Refused',
      Description__c = 'Refused subject',
      Type_de_proposition__c = 'Enseignant',
      Statut__c = 'Refusé',
      Study_Path__c = 'LMD',
      Specialites_LMD__c = 'Networks',
      Encadrant__c = teacher.Id,
      Date_de_proposition__c = Date.today()
    );
    Sujet_PFE__c availableSubject = new Sujet_PFE__c(
      Name = 'LMD Available',
      Description__c = 'Available subject',
      Type_de_proposition__c = 'Enseignant',
      Statut__c = 'Disponible',
      Study_Path__c = 'LMD',
      Specialites_LMD__c = 'Artificial Intelligence',
      Encadrant__c = teacher.Id,
      Date_de_proposition__c = Date.today()
    );
    insert new List<Sujet_PFE__c>{
      lmdPending,
      bothSubject,
      refusedSubject,
      availableSubject
    };

    System.runAs(lmdRespUser) {
      ResponsiblePortalController.ResponsibleDashboardDTO lmdDash = ResponsiblePortalController.getResponsibleDashboardData();
      System.assertEquals(2, lmdDash.pendingCount);
      System.assertEquals(1, lmdDash.catalogueCount);
      System.assertEquals(1, lmdDash.acceptedCount);
      System.assertEquals(1, lmdDash.rejectedCount);
    }
    System.runAs(ingRespUser) {
      ResponsiblePortalController.ResponsibleDashboardDTO ingDash = ResponsiblePortalController.getResponsibleDashboardData();
      System.assertEquals(1, ingDash.pendingCount);
      System.assertEquals(0, ingDash.catalogueCount);
      System.assertEquals(0, ingDash.acceptedCount);
      System.assertEquals(0, ingDash.rejectedCount);
    }

    System.runAs(lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(bothSubject.Id, 'OK LMD')
          .get('ok')
      );
      ResponsiblePortalController.ResponsibleDashboardDTO lmdDash = ResponsiblePortalController.getResponsibleDashboardData();
      System.assertEquals(1, lmdDash.pendingCount);
      System.assertEquals(1, lmdDash.catalogueCount);
      System.assertEquals(2, lmdDash.acceptedCount);
      System.assertEquals(1, lmdDash.rejectedCount);
    }
    System.runAs(ingRespUser) {
      ResponsiblePortalController.ResponsibleDashboardDTO ingDash = ResponsiblePortalController.getResponsibleDashboardData();
      System.assertEquals(1, ingDash.pendingCount);
      System.assertEquals(0, ingDash.catalogueCount);
      System.assertEquals(0, ingDash.acceptedCount);
    }

    System.runAs(ingRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.accepterSujet(bothSubject.Id, 'OK ING')
          .get('ok')
      );
      ResponsiblePortalController.ResponsibleDashboardDTO ingDash = ResponsiblePortalController.getResponsibleDashboardData();
      System.assertEquals(0, ingDash.pendingCount);
      System.assertEquals(1, ingDash.catalogueCount);
      System.assertEquals(1, ingDash.acceptedCount);
    }

    System.runAs(lmdRespUser) {
      System.assertEquals(
        true,
        SujetDecisionController.refuserSujet(lmdPending.Id, 'No').get('ok')
      );
      ResponsiblePortalController.ResponsibleDashboardDTO lmdDash = ResponsiblePortalController.getResponsibleDashboardData();
      System.assertEquals(0, lmdDash.pendingCount);
      System.assertEquals(2, lmdDash.catalogueCount);
      System.assertEquals(2, lmdDash.acceptedCount);
      System.assertEquals(2, lmdDash.rejectedCount);
    }
  }

  @IsTest
  static void testDashboardKpisAggregateBothStudentAndTeacherProposalsByTrack() {
    User lmdRespUser = createUser('KLMD');
    User ingRespUser = createUser('KING');
    User teacherUser = createUser('KTCH');
    User lmdStuUser = createUser('KMS');
    User ingStuUser = createUser('KIS');

    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    insert seSpec;

    Enseignant__c lmdRespEns = new Enseignant__c(
      Prenom__c = 'Lmd',
      Nom__c = 'RespKpi',
      Matricule__c = 'ENS-KLMD',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-5),
      Utilisateur_Salesforce__c = lmdRespUser.Id
    );
    Enseignant__c ingRespEns = new Enseignant__c(
      Prenom__c = 'Ing',
      Nom__c = 'RespKpi',
      Matricule__c = 'ENS-KING',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-5),
      Utilisateur_Salesforce__c = ingRespUser.Id
    );
    Enseignant__c teacher = new Enseignant__c(
      Prenom__c = 'Teach',
      Nom__c = 'Kpi',
      Matricule__c = 'ENS-KTCH',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-3),
      Utilisateur_Salesforce__c = teacherUser.Id
    );
    insert new List<Enseignant__c>{ lmdRespEns, ingRespEns, teacher };

    Academic_Year__c ay = new Academic_Year__c(
      Name = '2025-2026',
      Start_Date__c = Date.newInstance(2025, 9, 1),
      End_Date__c = Date.newInstance(2026, 6, 30),
      Status__c = 'Active'
    );
    insert ay;

    insert new List<Responsable_c__c>{
      new Responsable_c__c(
        User__c = lmdRespUser.Id,
        Type_responsable__c = 'LMD',
        Academic_Year__c = ay.Id
      ),
      new Responsable_c__c(
        User__c = ingRespUser.Id,
        Type_responsable__c = 'INGENIEUR',
        Academic_Year__c = ay.Id
      )
    };

    Etudiant__c masterStu = new Etudiant__c(
      Prenom__c = 'Master',
      Nom__c = 'Stu',
      Email__c = 'm.kpi@univ.edu',
      Matricule__c = 'MAT-KM1',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14,
      Sp_cialit__c = seSpec.Id,
      Utilisateur_Salesforce__c = lmdStuUser.Id
    );
    Etudiant__c ingStu = new Etudiant__c(
      Prenom__c = 'Ing',
      Nom__c = 'Stu',
      Email__c = 'i.kpi@univ.edu',
      Matricule__c = 'MAT-KI1',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 14,
      Moyenne_4eme_Annee__c = 15,
      Sp_cialit__c = seSpec.Id,
      Utilisateur_Salesforce__c = ingStuUser.Id
    );
    insert new List<Etudiant__c>{ masterStu, ingStu };

    List<PermissionSet> psList = [
      SELECT Id
      FROM PermissionSet
      WHERE Name IN ('PFE_Responsable_Access', 'PFE_Responsable_Decision')
    ];
    List<PermissionSetAssignment> psas = new List<PermissionSetAssignment>();
    for (PermissionSet ps : psList) {
      psas.add(
        new PermissionSetAssignment(
          AssigneeId = lmdRespUser.Id,
          PermissionSetId = ps.Id
        )
      );
      psas.add(
        new PermissionSetAssignment(
          AssigneeId = ingRespUser.Id,
          PermissionSetId = ps.Id
        )
      );
    }
    if (!psas.isEmpty()) {
      insert psas;
    }

    // Insert student proposals (Etudiant) + teacher subjects (Enseignant)
    insert new List<Sujet_PFE__c>{
      new Sujet_PFE__c(
        Name = 'LMD Student Pending',
        Description__c = 'Desc',
        Type_de_proposition__c = 'Étudiant',
        Statut__c = 'En attente',
        Validation_Encadrant__c = 'En attente',
        D_cision_responsable__c = 'En attente',
        Etudiant_proposant__c = masterStu.Id,
        Encadrant__c = teacher.Id,
        Date_de_proposition__c = Date.today()
      ),
      new Sujet_PFE__c(
        Name = 'LMD Student Accepted',
        Description__c = 'Desc',
        Type_de_proposition__c = 'Étudiant',
        Statut__c = 'Disponible',
        Validation_Encadrant__c = 'Approuvé',
        D_cision_responsable__c = 'Accepté',
        Etudiant_proposant__c = masterStu.Id,
        Encadrant__c = teacher.Id,
        Date_de_proposition__c = Date.today()
      ),
      new Sujet_PFE__c(
        Name = 'LMD Student Modification',
        Description__c = 'Desc',
        Type_de_proposition__c = 'Étudiant',
        Statut__c = 'Modification demandée',
        Validation_Encadrant__c = 'En attente',
        D_cision_responsable__c = 'Modification demandée',
        Etudiant_proposant__c = masterStu.Id,
        Encadrant__c = teacher.Id,
        Date_de_proposition__c = Date.today()
      ),
      new Sujet_PFE__c(
        Name = 'LMD Student Rejected',
        Description__c = 'Desc',
        Type_de_proposition__c = 'Étudiant',
        Statut__c = 'Refusé',
        Validation_Encadrant__c = 'En attente',
        D_cision_responsable__c = 'Refusé',
        Etudiant_proposant__c = masterStu.Id,
        Encadrant__c = teacher.Id,
        Date_de_proposition__c = Date.today()
      ),
      new Sujet_PFE__c(
        Name = 'ING Student Pending',
        Description__c = 'Desc',
        Type_de_proposition__c = 'Étudiant',
        Statut__c = 'En attente',
        Validation_Encadrant__c = 'En attente',
        D_cision_responsable__c = 'En attente',
        Etudiant_proposant__c = ingStu.Id,
        Encadrant__c = teacher.Id,
        Date_de_proposition__c = Date.today()
      ),
      new Sujet_PFE__c(
        Name = 'LMD Teacher Pending',
        Description__c = 'Desc',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'En attente',
        Study_Path__c = 'LMD',
        Specialites_LMD__c = 'Software Engineering',
        Encadrant__c = teacher.Id,
        Date_de_proposition__c = Date.today()
      ),
      new Sujet_PFE__c(
        Name = 'LMD Teacher Approved',
        Description__c = 'Desc',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'Disponible',
        Study_Path__c = 'LMD',
        Specialites_LMD__c = 'Software Engineering',
        Encadrant__c = teacher.Id,
        Date_de_proposition__c = Date.today()
      ),
      new Sujet_PFE__c(
        Name = 'LMD Teacher Rejected',
        Description__c = 'Desc',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'Refusé',
        Study_Path__c = 'LMD',
        Specialites_LMD__c = 'Software Engineering',
        Encadrant__c = teacher.Id,
        Date_de_proposition__c = Date.today()
      )
    };

    Test.startTest();
    ResponsiblePortalController.ResponsibleDashboardDTO lmdDash;
    ResponsiblePortalController.ResponsibleDashboardDTO ingDash;
    ResponsiblePortalController.ProposalsPageDTO lmdPage;
    ResponsiblePortalController.ProposalsPageDTO ingPage;
    System.runAs(lmdRespUser) {
      lmdDash = ResponsiblePortalController.getResponsibleDashboardData();
      lmdPage = ResponsiblePortalController.getProposalsAndCatalogue();
    }
    System.runAs(ingRespUser) {
      ingDash = ResponsiblePortalController.getResponsibleDashboardData();
      ingPage = ResponsiblePortalController.getProposalsAndCatalogue();
    }
    Test.stopTest();

    // LMD sees 1 student pending + 1 teacher pending = 2
    System.assertEquals(2, lmdDash.pendingCount);
    System.assertEquals(2, lmdDash.pendingProposals.size());
    // LMD sees 1 student accepted + 1 teacher accepted = 2
    System.assertEquals(2, lmdDash.acceptedCount);
    // LMD sees 1 student modification requested = 1
    System.assertEquals(1, lmdDash.modificationCount);
    // LMD sees 1 student rejected + 1 teacher rejected = 2
    System.assertEquals(2, lmdDash.rejectedCount);
    // Approved catalogue has 2 LMD Disponible records, matching Approved Catalogue tab
    System.assertEquals(2, lmdDash.catalogueCount);
    System.assertEquals(2, lmdPage.catalogueSubjects.size());

    // INGENIEUR sees only its 1 ING student pending, and 0 LMD items
    System.assertEquals(1, ingDash.pendingCount);
    System.assertEquals(1, ingDash.pendingProposals.size());
    System.assertEquals(
      'ING Student Pending',
      ingDash.pendingProposals[0].title
    );
    System.assertEquals(0, ingDash.acceptedCount);
    System.assertEquals(0, ingDash.modificationCount);
    System.assertEquals(0, ingDash.rejectedCount);
    System.assertEquals(0, ingDash.catalogueCount);
    System.assertEquals(0, ingPage.catalogueSubjects.size());
  }
}
