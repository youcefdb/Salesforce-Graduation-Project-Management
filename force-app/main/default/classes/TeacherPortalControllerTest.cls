@IsTest
private class TeacherPortalControllerTest {
  @IsTest
  static void testGetProposalsAndProjects() {
    Profile teacherProfile = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard' AND PermissionsModifyAllData = FALSE
      ORDER BY Name
      LIMIT 1
    ];
    String token = String.valueOf(DateTime.now().getTime());
    User teacherUser = new User(
      FirstName = 'Teacher',
      LastName = 'PortalTest',
      Email = 'teacher.portal.' + token + '@university.edu',
      Username = 'teacher.portal.' + token + '@university.edu.test',
      Alias = 'tport',
      TimeZoneSidKey = 'Europe/Paris',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      ProfileId = teacherProfile.Id
    );
    insert teacherUser;
    PermissionSet teacherAccess = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'PFE_Teacher_Access'
      LIMIT 1
    ];
    insert new PermissionSetAssignment(
      AssigneeId = teacherUser.Id,
      PermissionSetId = teacherAccess.Id
    );

    Enseignant__c ens = new Enseignant__c(
      Nom__c = 'Teacher',
      Prenom__c = 'Test',
      Matricule__c = 'TCH-7001',
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-3),
      Utilisateur_Salesforce__c = teacherUser.Id
    );
    insert ens;

    Sp_cialit__c spec = new Sp_cialit__c(Name = 'GL');
    insert spec;

    Etudiant__c etu = new Etudiant__c(
      Prenom__c = 'Amine',
      Nom__c = 'Saidi',
      Email__c = 'amine.saidi@university.edu',
      Matricule__c = 'ETU-7001',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 13.5
    );
    insert etu;

    proposition_sujet__c prop = new proposition_sujet__c(
      Name = 'Test Proposal',
      Description__c = 'Desc',
      Technologies__c = 'Apex',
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

    Groupe_PFE__c grp = new Groupe_PFE__c(Chef_equipe__c = etu.Id);
    insert grp;

    insert new PFE__c(
      Encadrant__c = ens.Id,
      Groupe__c = grp.Id,
      Sujet__c = prop.Id,
      Statut__c = 'En cours',
      Date_Debut__c = Date.today().addDays(-5)
    );

    Test.startTest();
    TeacherPortalController.SupervisedProjectsDTO projs;
    TeacherPortalController.MyProposalsDTO props;
    System.runAs(teacherUser) {
      projs = TeacherPortalController.getSupervisedProjects();
      props = TeacherPortalController.getMyProposals();
    }
    Test.stopTest();

    System.assertEquals(1, projs.totalCount);
    System.assertEquals(1, projs.activeCount);
    System.assertEquals(1, props.totalCount);
    System.assertEquals(1, props.pendingCount);
    System.assertEquals('Test Proposal', props.proposals[0].title);
  }

  @IsTest
  static void testCreateSubjectAsResponsableUser() {
    List<Profile> respProfiles = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard' AND PermissionsModifyAllData = FALSE
      ORDER BY Name
      LIMIT 1
    ];
    System.assert(
      !respProfiles.isEmpty(),
      'A non-admin internal profile is required for role tests.'
    );
    String uniqueSuffix = String.valueOf(Datetime.now().getTime());
    User respUser;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      respUser = new User(
        FirstName = 'Resp',
        LastName = 'Tester',
        Alias = 'rtst',
        Email = 'resp.tester.' + uniqueSuffix + '@university.edu',
        Username = 'resp.tester.' + uniqueSuffix + '@university.edu.pfe',
        TimeZoneSidKey = 'Europe/Paris',
        LocaleSidKey = 'en_US',
        EmailEncodingKey = 'UTF-8',
        LanguageLocaleKey = 'en_US',
        ProfileId = respProfiles[0].Id
      );
      insert respUser;

      PermissionSet ps = [
        SELECT Id
        FROM PermissionSet
        WHERE Name = 'PFE_Responsable_Access'
        LIMIT 1
      ];
      insert new PermissionSetAssignment(
        AssigneeId = respUser.Id,
        PermissionSetId = ps.Id
      );
    }

    Enseignant__c ens = new Enseignant__c(
      Nom__c = 'Tester',
      Prenom__c = 'Resp',
      Matricule__c = 'TCH-' + uniqueSuffix.right(8),
      Grade__c = 'MCA',
      Date_Recrutement__c = Date.today().addYears(-3),
      Utilisateur_Salesforce__c = respUser.Id,
      OwnerId = respUser.Id
    );
    insert ens;

    Test.startTest();
    System.runAs(respUser) {
      Sujet_PFE__c s = new Sujet_PFE__c(
        Name = 'Test Subject Regression',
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

      Sujet_PFE__c inserted = [
        SELECT Id, Name, Validation_Encadrant__c
        FROM Sujet_PFE__c
        WHERE Id = :s.Id
        WITH USER_MODE
      ];
      System.assertEquals('Test Subject Regression', inserted.Name);
      System.assertEquals('En attente', inserted.Validation_Encadrant__c);

      Flow.Interview flowInterview = Flow.Interview.createInterview(
        'Proposition_Sujet_PFE_Enseignant',
        new Map<String, Object>()
      );
      System.assertNotEquals(null, flowInterview);
    }
    Test.stopTest();
  }
}
