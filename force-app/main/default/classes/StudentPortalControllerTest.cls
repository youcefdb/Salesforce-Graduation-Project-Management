@IsTest
private class StudentPortalControllerTest {
  @IsTest
  static void testStudentDashboardAndPfeData() {
    Sp_cialit__c netSpec = new Sp_cialit__c(Name = 'Networks');
    insert netSpec;

    Etudiant__c student = new Etudiant__c(
      Prenom__c = 'Lina',
      Nom__c = 'Mansouri',
      Email__c = 'lina.mansouri@university.edu',
      Matricule__c = 'ETU-6001',
      Type_Etudiant__c = 'Ingenieur',
      Sp_cialit__c = netSpec.Id,
      Moyenne_3eme_Annee__c = 15.0,
      Moyenne_4eme_Annee__c = 15.5,
      Utilisateur_Salesforce__c = UserInfo.getUserId()
    );
    insert student;

    Enseignant__c ens = new Enseignant__c(
      Nom__c = 'Supervisor',
      Prenom__c = 'Karim',
      Matricule__c = 'TCH-6001',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-4)
    );
    Enseignant__c ens2 = new Enseignant__c(
      Nom__c = 'Responsible',
      Prenom__c = 'Nadia',
      Matricule__c = 'TCH-6002',
      Grade__c = 'Professeur',
      Date_Recrutement__c = Date.today().addYears(-6)
    );
    insert new List<Enseignant__c>{ ens, ens2 };

    insert new List<Sujet_PFE__c>{
      new Sujet_PFE__c(
        Name = 'Available PFE Topic',
        Description__c = 'Cloud security',
        Type_de_proposition__c = 'Étudiant',
        Etudiant_proposant__c = student.Id,
        Encadrant__c = ens.Id,
        Date_de_proposition__c = Date.today(),
        Statut__c = 'Disponible'
      ),
      new Sujet_PFE__c(
        Name = 'Second Active Topic',
        Description__c = 'Networks analytics',
        Type_de_proposition__c = 'Enseignant',
        Study_Path__c = 'INGENIEUR',
        Specialites_INGENIEUR__c = 'Networks',
        Encadrant__c = ens2.Id,
        Date_de_proposition__c = Date.today(),
        Statut__c = 'Disponible'
      ),
      new Sujet_PFE__c(
        Name = 'Archived Hidden Topic',
        Description__c = 'Archived',
        Type_de_proposition__c = 'Enseignant',
        Encadrant__c = ens2.Id,
        Date_de_proposition__c = Date.today(),
        Statut__c = 'Archivé'
      )
    };

    Groupe_PFE__c grp = new Groupe_PFE__c(Chef_equipe__c = student.Id);
    insert grp;

    PFE__c activePfe = new PFE__c(
      Groupe__c = grp.Id,
      Statut__c = 'En cours',
      Date_Debut__c = Date.today().addDays(-10)
    );
    insert activePfe;
    activePfe = [SELECT Name FROM PFE__c WHERE Id = :activePfe.Id];

    Test.startTest();
    StudentPortalController.StudentDashboardDTO dash = StudentPortalController.getStudentDashboardData();
    StudentPortalController.StudentPfeDTO pfe = StudentPortalController.getStudentPfeData();
    Test.stopTest();

    System.assertEquals('Lina Mansouri', dash.studentName);
    System.assertEquals('Ingenieur', dash.studentType);
    System.assertEquals(1, dash.availableSubjectsCount);
    System.assertEquals(1, pfe.availableSubjects.size());
    System.assertEquals(true, pfe.hasActivePfe);
    System.assertEquals(
      activePfe.Name,
      pfe.pfeTitle,
      'The PFE title should fall back to the PFE record when its related subject is unavailable.'
    );
  }

  @IsTest
  static void testIndividualPfeCompatibility() {
    Etudiant__c student = new Etudiant__c(
      Prenom__c = 'Yanis',
      Nom__c = 'Brahimi',
      Email__c = 'yanis.brahimi@university.edu',
      Matricule__c = 'ETU-6002',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 14.5,
      Moyenne_4eme_Annee__c = 15.0,
      Utilisateur_Salesforce__c = UserInfo.getUserId()
    );
    insert student;

    Enseignant__c ens = new Enseignant__c(
      Nom__c = 'Encadrant',
      Prenom__c = 'Samir',
      Matricule__c = 'TCH-6003',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-3)
    );
    insert ens;

    Sujet_PFE__c sujet = new Sujet_PFE__c(
      Name = 'Individual AI Topic',
      Description__c = 'Individual PFE subject',
      Type_de_proposition__c = 'Étudiant',
      Etudiant_proposant__c = student.Id,
      Encadrant__c = ens.Id,
      Date_de_proposition__c = Date.today(),
      Statut__c = 'Disponible'
    );
    insert sujet;

    PFE__c individualPfe = new PFE__c(
      Etudiant__c = student.Id,
      Sujet_PFE__c = sujet.Id,
      Statut__c = 'En cours',
      Date_Debut__c = Date.today().addDays(-5)
    );
    insert individualPfe;

    Test.startTest();
    StudentPortalController.StudentPfeDTO pfe = StudentPortalController.getStudentPfeData();
    Test.stopTest();

    System.assertEquals(
      true,
      pfe.hasActivePfe,
      'Individual PFE should be detected.'
    );
    System.assertEquals(
      'Individual AI Topic',
      pfe.pfeTitle,
      'Individual PFE title should resolve from Sujet_PFE__r.Name.'
    );
  }

  @IsTest
  static void testSpecialtyLookupPrecedence() {
    Sp_cialit__c aiSpec = new Sp_cialit__c(Name = 'Artificial Intelligence');
    insert aiSpec;

    Etudiant__c student = new Etudiant__c(
      Prenom__c = 'Test',
      Nom__c = 'Student',
      Email__c = 'test.spec@university.edu',
      Matricule__c = 'ETU-6099',
      Type_Etudiant__c = 'Master',
      Specialite__c = null,
      Sp_cialit__c = aiSpec.Id,
      Moyenne_M1__c = 15.0,
      Utilisateur_Salesforce__c = UserInfo.getUserId()
    );
    insert student;

    Test.startTest();
    StudentPortalController.StudentDashboardDTO dash = StudentPortalController.getStudentDashboardData();
    Test.stopTest();

    System.assertEquals(
      'Artificial Intelligence',
      dash.specialty,
      'Dashboard DTO should resolve specialty from Sp_cialit__r.Name when Specialite__c is null.'
    );

    student.Sp_cialit__c = null;
    student.Specialite__c = 'Networks';
    update student;

    StudentPortalController.StudentDashboardDTO noLookupDash = StudentPortalController.getStudentDashboardData();
    System.assertEquals(
      null,
      noLookupDash.specialty,
      'Dashboard DTO must return null when Sp_cialit__c is null even if Specialite__c is populated.'
    );
  }

  private static User createTestUser(String tag) {
    Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
    String uniq =
      tag + String.valueOf(Math.abs(Crypto.getRandomInteger())).left(6);
    User u = new User(
      Alias = uniq.left(8),
      Email = uniq + '@test.pfe.edu',
      EmailEncodingKey = 'UTF-8',
      LastName = 'Test_' + tag,
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Europe/Paris',
      UserName = uniq + '@test.pfe.edu'
    );
    insert u;
    List<PermissionSet> stuPs = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'PFE_Student_Access'
      LIMIT 1
    ];
    if (!stuPs.isEmpty()) {
      insert new PermissionSetAssignment(
        AssigneeId = u.Id,
        PermissionSetId = stuPs[0].Id
      );
    }
    return u;
  }

  @IsTest
  static void testCatalogueEligibility_LmdIngenieurBothAndFailClosed() {
    User lmdUser = createTestUser('LMDSE');
    User ingUser = createTestUser('INGNET');
    User noSpecUser = createTestUser('NOSPEC');

    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    Sp_cialit__c netSpec = new Sp_cialit__c(Name = 'Networks');
    insert new List<Sp_cialit__c>{ seSpec, netSpec };

    Etudiant__c lmdStudent = new Etudiant__c(
      Prenom__c = 'Sami',
      Nom__c = 'Lmd',
      Email__c = 'sami.lmd@university.edu',
      Matricule__c = 'ETU-ELIG-1',
      Type_Etudiant__c = 'Master',
      Sp_cialit__c = seSpec.Id,
      Specialite__c = 'Networks', // Legacy text intentionally differs; must be ignored
      Moyenne_M1__c = 14.0,
      Utilisateur_Salesforce__c = lmdUser.Id
    );
    Etudiant__c ingStudent = new Etudiant__c(
      Prenom__c = 'Rania',
      Nom__c = 'Ing',
      Email__c = 'rania.ing@university.edu',
      Matricule__c = 'ETU-ELIG-2',
      Type_Etudiant__c = 'Ingenieur',
      Sp_cialit__c = netSpec.Id,
      Moyenne_3eme_Annee__c = 14.0,
      Moyenne_4eme_Annee__c = 14.5,
      Utilisateur_Salesforce__c = ingUser.Id
    );
    Etudiant__c noSpecStudent = new Etudiant__c(
      Prenom__c = 'Nabil',
      Nom__c = 'NoSpec',
      Email__c = 'nabil.ns@university.edu',
      Matricule__c = 'ETU-ELIG-3',
      Type_Etudiant__c = 'Master',
      Sp_cialit__c = null,
      Specialite__c = 'UnmappedLegacySpec', // Leaves Sp_cialit__c null after EtudiantTrigger; never used as fallback
      Moyenne_M1__c = 13.0,
      Utilisateur_Salesforce__c = noSpecUser.Id
    );
    insert new List<Etudiant__c>{ lmdStudent, ingStudent, noSpecStudent };

    Enseignant__c ens = new Enseignant__c(
      Nom__c = 'Prof',
      Prenom__c = 'Elig',
      Matricule__c = 'TCH-ELIG-1',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-3)
    );
    insert ens;

    insert new List<Sujet_PFE__c>{
      // 1. LMD + Software Engineering -> visible to LMD SE only
      new Sujet_PFE__c(
        Name = 'LMD SE Match',
        Description__c = 'LMD Software Engineering subject',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'Disponible',
        Study_Path__c = 'LMD',
        Specialites_LMD__c = 'Software Engineering',
        Encadrant__c = ens.Id,
        Date_de_proposition__c = Date.today()
      ),
      // 2. BOTH: LMD SE + INGENIEUR AI -> visible to LMD SE, NOT INGENIEUR Networks
      new Sujet_PFE__c(
        Name = 'BOTH LMD SE Only',
        Description__c = 'BOTH LMD SE and INGENIEUR AI subject',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'Disponible',
        Study_Path__c = 'BOTH',
        Specialites_LMD__c = 'Software Engineering;Artificial Intelligence',
        Specialites_INGENIEUR__c = 'Artificial Intelligence',
        Encadrant__c = ens.Id,
        Date_de_proposition__c = Date.today()
      ),
      // 3. INGENIEUR Networks -> visible to INGENIEUR Networks only
      new Sujet_PFE__c(
        Name = 'ING Networks Match',
        Description__c = 'INGENIEUR Networks subject',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'Disponible',
        Study_Path__c = 'INGENIEUR',
        Specialites_INGENIEUR__c = 'Networks',
        Encadrant__c = ens.Id,
        Date_de_proposition__c = Date.today()
      ),
      // 4. BOTH: LMD Networks + INGENIEUR Networks -> visible to INGENIEUR Networks, NOT LMD SE
      new Sujet_PFE__c(
        Name = 'BOTH Networks Match',
        Description__c = 'BOTH LMD and INGENIEUR Networks subject',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'Disponible',
        Study_Path__c = 'BOTH',
        Specialites_LMD__c = 'Networks',
        Specialites_INGENIEUR__c = 'Networks',
        Encadrant__c = ens.Id,
        Date_de_proposition__c = Date.today()
      ),
      // 5. Empty specialty list -> excluded for all
      new Sujet_PFE__c(
        Name = 'Empty Spec List',
        Description__c = 'Subject with no specialties',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'Disponible',
        Study_Path__c = 'LMD',
        Encadrant__c = ens.Id,
        Date_de_proposition__c = Date.today()
      ),
      // 6. Pending status -> excluded for all
      new Sujet_PFE__c(
        Name = 'Pending SE Subject',
        Description__c = 'Pending LMD Software Engineering subject',
        Type_de_proposition__c = 'Enseignant',
        Statut__c = 'En attente',
        Study_Path__c = 'LMD',
        Specialites_LMD__c = 'Software Engineering',
        Encadrant__c = ens.Id,
        Date_de_proposition__c = Date.today()
      ),
      // 7. Non-teacher proposal -> excluded from teacher catalogue
      new Sujet_PFE__c(
        Name = 'Student Proposal Excluded',
        Description__c = 'Student-originated subject excluded from teacher catalogue',
        Type_de_proposition__c = 'Étudiant',
        Etudiant_proposant__c = lmdStudent.Id,
        Statut__c = 'Disponible',
        Study_Path__c = 'LMD',
        Specialites_LMD__c = 'Software Engineering',
        Encadrant__c = ens.Id,
        Date_de_proposition__c = Date.today()
      )
    };

    System.runAs(lmdUser) {
      StudentPortalController.StudentDashboardDTO dash = StudentPortalController.getStudentDashboardData();
      StudentPortalController.StudentPfeDTO pfe = StudentPortalController.getStudentPfeData();
      System.assertEquals(2, dash.availableSubjectsCount);
      System.assertEquals(2, pfe.availableSubjects.size());
    }

    System.runAs(ingUser) {
      StudentPortalController.StudentDashboardDTO dash = StudentPortalController.getStudentDashboardData();
      StudentPortalController.StudentPfeDTO pfe = StudentPortalController.getStudentPfeData();
      System.assertEquals(2, dash.availableSubjectsCount);
      System.assertEquals(2, pfe.availableSubjects.size());
    }

    System.runAs(noSpecUser) {
      StudentPortalController.StudentDashboardDTO dash = StudentPortalController.getStudentDashboardData();
      StudentPortalController.StudentPfeDTO pfe = StudentPortalController.getStudentPfeData();
      System.assertEquals(0, dash.availableSubjectsCount);
      System.assertEquals(0, pfe.availableSubjects.size());
    }
  }

  @IsTest
  static void testStudentPrivacyAndMissingRecord() {
    User userA = createTestUser('PRIVA');
    User userB = createTestUser('PRIVB');
    User orphanUser = createTestUser('ORPH');

    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    insert seSpec;

    Etudiant__c stuA = new Etudiant__c(
      Prenom__c = 'Stu',
      Nom__c = 'A',
      Email__c = 'stua@university.edu',
      Matricule__c = 'ETU-PRIV-A',
      Type_Etudiant__c = 'Master',
      Sp_cialit__c = seSpec.Id,
      Moyenne_M1__c = 14.0,
      Utilisateur_Salesforce__c = userA.Id
    );
    Etudiant__c stuB = new Etudiant__c(
      Prenom__c = 'Stu',
      Nom__c = 'B',
      Email__c = 'stub@university.edu',
      Matricule__c = 'ETU-PRIV-B',
      Type_Etudiant__c = 'Master',
      Sp_cialit__c = seSpec.Id,
      Moyenne_M1__c = 15.0,
      Utilisateur_Salesforce__c = userB.Id
    );
    insert new List<Etudiant__c>{ stuA, stuB };

    Enseignant__c proposer = new Enseignant__c(
      Nom__c = 'Supervisor',
      Prenom__c = 'Priv',
      Matricule__c = 'TCH-PRIV-1',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-2)
    );
    insert proposer;

    insert new proposition_sujet__c(
      Name = 'Private Proposal B',
      Description__c = 'Secret B',
      Etudiant_Propose__c = stuB.Id,
      Encadrant_Souhaite__c = proposer.Id,
      Specialite__c = seSpec.Id,
      Decision_Enseignant__c = 'En attente',
      Type_Sujet__c = 'En attente',
      Type_Sujets__c = 'classique',
      Date_Proposition__c = Date.today(),
      Decision_Responsable__c = 'En attente'
    );
    insert new PFE__c(
      Etudiant__c = stuB.Id,
      Statut__c = 'En cours',
      Date_Debut__c = Date.today()
    );

    System.runAs(userA) {
      StudentPortalController.StudentPfeDTO pfeA = StudentPortalController.getStudentPfeData();
      System.assertEquals(0, pfeA.myProposals.size());
      System.assertEquals(false, pfeA.hasActivePfe);
    }

    System.runAs(orphanUser) {
      Boolean threw = false;
      try {
        StudentPortalController.getStudentDashboardData();
      } catch (AuraHandledException ex) {
        threw = true;
      }
      System.assertEquals(true, threw);
    }
  }
}
