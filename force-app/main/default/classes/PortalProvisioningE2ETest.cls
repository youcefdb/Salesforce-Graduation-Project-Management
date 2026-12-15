@IsTest
private class PortalProvisioningE2ETest {
  private static User createMinimalUser(String prefix) {
    List<Profile> profiles = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard' AND PermissionsModifyAllData = FALSE
      ORDER BY Name
      LIMIT 1
    ];
    System.assert(
      !profiles.isEmpty(),
      'A non-admin internal profile is required for provisioning tests.'
    );
    String uniq =
      prefix +
      String.valueOf(Datetime.now().getTime()) +
      String.valueOf(Math.abs(Crypto.getRandomInteger())).left(4);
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
      ProfileId = profiles[0].Id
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
      studentUser = createMinimalUser('stu');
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
    Database.insert(etu, AccessLevel.SYSTEM_MODE);
    Test.stopTest();

    Etudiant__c savedEtu = [
      SELECT Id, OwnerId
      FROM Etudiant__c
      WHERE Id = :etu.Id
    ];
    System.assertEquals(
      studentUser.Id,
      savedEtu.OwnerId,
      'Student trigger must set OwnerId.'
    );

    Integer psgCount = [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :studentUser.Id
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
      teacherUser = createMinimalUser('tch');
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

    Enseignant__c savedEns = [
      SELECT Id, OwnerId
      FROM Enseignant__c
      WHERE Id = :ens.Id
    ];
    System.assertEquals(
      teacherUser.Id,
      savedEns.OwnerId,
      'Teacher trigger must set OwnerId.'
    );

    Integer psgCount = [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :teacherUser.Id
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
      respUser = createMinimalUser('rsp');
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
    Database.insert(etu, AccessLevel.SYSTEM_MODE);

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
      WHERE
        AssigneeId = :respUser.Id
        AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_RESPONSABLE
    ];
    System.assertEquals(
      1,
      psgCount,
      'PFE_Responsable PSG must be auto-assigned.'
    );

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
    Database.insert(prop, AccessLevel.SYSTEM_MODE);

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

      ResponsiblePortalController.submitProposalDecision(
        prop.Id,
        'Acceptée',
        'Approved in E2E'
      );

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

  private class RecordingDispatcher implements PortalProvisioningService.QueueableDispatcher {
    public List<Queueable> enqueuedJobs = new List<Queueable>();
    public Id enqueue(Queueable job) {
      enqueuedJobs.add(job);
      return null;
    }
  }

  @IsTest
  static void testManualUserThenEtudiantCreated() {
    ensurePsgCalculated(PortalProvisioningService.PSG_STUDENT);
    User studentUser;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      studentUser = createMinimalUser('mstu');
    }

    Test.startTest();
    Etudiant__c etu = new Etudiant__c(
      Prenom__c = 'Lina',
      Nom__c = 'Khelifi',
      Email__c = studentUser.Email,
      Matricule__c = 'ETU-MAN-01',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 15.0,
      Utilisateur_Salesforce__c = studentUser.Id
    );
    Database.insert(etu, AccessLevel.SYSTEM_MODE);
    Test.stopTest();

    Integer psgCount = [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :studentUser.Id
        AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_STUDENT
        AND IsActive = TRUE
    ];
    System.assertEquals(
      1,
      psgCount,
      'PFE_Student PSG must be auto-assigned after Etudiant__c creation.'
    );

    System.runAs(studentUser) {
      PortalContextController.PortalUserContextDTO ctx = PortalContextController.getPortalUserContext();
      System.assertEquals('student', ctx.role);
      System.assertEquals(true, ctx.isRoleResolved);
    }
  }

  @IsTest
  static void testEtudiantExistsBeforeUserCreation() {
    ensurePsgCalculated(PortalProvisioningService.PSG_STUDENT);
    String email =
      'prelinked.' +
      String.valueOf(Datetime.now().getTime()) +
      '@university.edu';

    Etudiant__c etu = new Etudiant__c(
      Prenom__c = 'Omar',
      Nom__c = 'Saidi',
      Email__c = email,
      Matricule__c = 'ETU-PRE-01',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 13.8
    );
    Database.insert(etu, AccessLevel.SYSTEM_MODE);

    RecordingDispatcher rec = new RecordingDispatcher();
    PortalProvisioningService.dispatcher = rec;

    List<Profile> profiles = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard' AND PermissionsModifyAllData = FALSE
      ORDER BY Name
      LIMIT 1
    ];
    User studentUser;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      String token = String.valueOf(DateTime.now().getTime()) + 'pre';
      studentUser = new User(
        FirstName = 'Omar',
        LastName = 'Saidi',
        Alias = 'omars',
        Email = email,
        Username = 'omar.' + token + '@university.edu.pfe',
        TimeZoneSidKey = 'Europe/Paris',
        LocaleSidKey = 'en_US',
        EmailEncodingKey = 'UTF-8',
        LanguageLocaleKey = 'en_US',
        ProfileId = profiles[0].Id
      );
      insert studentUser;
    }

    // Step 1: UserTrigger enqueued UserLinkQueueable
    System.assertEquals(
      1,
      rec.enqueuedJobs.size(),
      'UserTrigger must enqueue UserLinkQueueable.'
    );
    rec.enqueuedJobs[0].execute(null);

    Etudiant__c linkedEtu = [
      SELECT Utilisateur_Salesforce__c, OwnerId
      FROM Etudiant__c
      WHERE Id = :etu.Id
    ];
    System.assertEquals(
      studentUser.Id,
      linkedEtu.Utilisateur_Salesforce__c,
      'UserLinkQueueable must link Etudiant__c by Email.'
    );
    System.assertEquals(
      studentUser.Id,
      linkedEtu.OwnerId,
      'UserLinkQueueable must set OwnerId.'
    );

    // Step 2: UserLinkQueueable chained ProvisioningQueueable
    System.assertEquals(
      2,
      rec.enqueuedJobs.size(),
      'UserLinkQueueable must chain ProvisioningQueueable.'
    );
    Test.startTest();
    System.runAs(new User(Id = UserInfo.getUserId())) {
      rec.enqueuedJobs[1].execute(null);
    }
    Test.stopTest();

    Integer psgCount = [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :studentUser.Id
        AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_STUDENT
        AND IsActive = TRUE
    ];
    System.assertEquals(
      1,
      psgCount,
      'ProvisioningQueueable must auto-assign PFE_Student.'
    );

    System.runAs(studentUser) {
      PortalContextController.PortalUserContextDTO ctx = PortalContextController.getPortalUserContext();
      System.assertEquals('student', ctx.role);
      System.assertEquals(true, ctx.isRoleResolved);
    }
  }

  @IsTest
  static void testIdempotencyAndReassignment() {
    ensurePsgCalculated(PortalProvisioningService.PSG_STUDENT);
    User userA;
    User userB;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      userA = createMinimalUser('ida');
      userB = createMinimalUser('idb');
    }

    Etudiant__c etu = new Etudiant__c(
      Prenom__c = 'Ines',
      Nom__c = 'Brahimi',
      Email__c = 'ines.brahimi@university.edu',
      Matricule__c = 'ETU-IDM-01',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14.2,
      Utilisateur_Salesforce__c = userA.Id
    );
    Database.insert(etu, AccessLevel.SYSTEM_MODE);

    Test.startTest();
    // Repeated reconcile must remain idempotent (System.runAs avoids MIXED_DML_OPERATION with setup DML)
    System.runAs(new User(Id = UserInfo.getUserId())) {
      PortalProvisioningService.reconcileUsers(new Set<Id>{ userA.Id });
      PortalProvisioningService.reconcileUsers(new Set<Id>{ userA.Id });
    }
    Integer countA = [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :userA.Id
        AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_STUDENT
    ];
    System.assertEquals(
      1,
      countA,
      'Repeated provisioning must not duplicate PermissionSetAssignment.'
    );

    // Reassign Etudiant__c to userB
    etu.Utilisateur_Salesforce__c = userB.Id;
    Database.update(etu, AccessLevel.SYSTEM_MODE);
    System.runAs(new User(Id = UserInfo.getUserId())) {
      PortalProvisioningService.reconcileUsers(
        new Set<Id>{ userA.Id, userB.Id }
      );
    }
    Test.stopTest();

    Integer countAAfter = [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :userA.Id
        AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_STUDENT
    ];
    Integer countBAfter = [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :userB.Id
        AND PermissionSetGroup.DeveloperName = :PortalProvisioningService.PSG_STUDENT
    ];
    System.assertEquals(
      0,
      countAAfter,
      'Old user must lose PFE_Student after reassignment.'
    );
    System.assertEquals(
      1,
      countBAfter,
      'New user must receive PFE_Student after reassignment.'
    );
  }

  @IsTest
  static void testTransientRetryAndErrorClassification() {
    ensurePsgCalculated(PortalProvisioningService.PSG_STUDENT);
    RecordingDispatcher rec = new RecordingDispatcher();
    PortalProvisioningService.dispatcher = rec;

    User studentUser;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      studentUser = createMinimalUser('rty');
    }

    Etudiant__c etu = new Etudiant__c(
      Prenom__c = 'Rami',
      Nom__c = 'Toumi',
      Email__c = 'rami.toumi@university.edu',
      Matricule__c = 'ETU-RTY-01',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14.0,
      Utilisateur_Salesforce__c = studentUser.Id
    );
    Database.insert(etu, AccessLevel.SYSTEM_MODE);

    System.assertEquals(
      PortalProvisioningService.ErrorCategory.RETRYABLE_TRANSIENT,
      PortalProvisioningService.classifyError(
        StatusCode.UNABLE_TO_LOCK_ROW,
        'Lock error'
      )
    );
    System.assertEquals(
      PortalProvisioningService.ErrorCategory.PERMISSION_OR_CONFIG,
      PortalProvisioningService.classifyError(
        StatusCode.FIELD_INTEGRITY_EXCEPTION,
        'License incompatible'
      )
    );

    rec.enqueuedJobs.clear();
    PortalProvisioningService.simulatedInsertErrors.add(
      'UNABLE_TO_LOCK_ROW: Simulated transient lock'
    );
    PortalProvisioningService.recordedAdminAlerts.clear();

    Test.startTest();
    // Attempt 0 -> should schedule retry 1
    System.runAs(new User(Id = UserInfo.getUserId())) {
      PortalProvisioningService.reconcileUsers(
        new Set<Id>{ studentUser.Id },
        0
      );
    }
    System.assertEquals(
      1,
      rec.enqueuedJobs.size(),
      'Transient failure must schedule bounded retry.'
    );

    // Exhausted retries (MAX_RETRIES) -> should NOT schedule another retry, must alert admins
    System.runAs(new User(Id = UserInfo.getUserId())) {
      PortalProvisioningService.reconcileUsers(
        new Set<Id>{ studentUser.Id },
        PortalProvisioningService.MAX_RETRIES
      );
    }
    Test.stopTest();

    System.assertEquals(
      1,
      rec.enqueuedJobs.size(),
      'Exhausted retries must stop chaining.'
    );
    System.assert(
      !PortalProvisioningService.recordedAdminAlerts.isEmpty(),
      'Exhausted retries must notify admins.'
    );
    PortalProvisioningService.simulatedInsertErrors.clear();
  }
}
