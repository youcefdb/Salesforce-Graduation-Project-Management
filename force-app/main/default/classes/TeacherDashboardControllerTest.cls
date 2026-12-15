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

    insert new PermissionSetAssignment(
      AssigneeId = userId,
      PermissionSetId = ps.Id
    );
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
    Profile stdProfile = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard'
      LIMIT 1
    ];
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
    Database.insert(
      new List<proposition_sujet__c>{ propByA, propByB },
      AccessLevel.SYSTEM_MODE
    );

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
    Database.insert(
      new List<PFE__c>{ pfeActive, pfeDone, pfeOther },
      AccessLevel.SYSTEM_MODE
    );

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

    System.assertEquals(
      2,
      dto.supervisedProjectsCount,
      'Should count only Teacher A projects'
    );
    System.assertEquals(
      1,
      dto.activeProjectsCount,
      'Should count only En cours projects'
    );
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
    Profile stdProfile = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard'
      LIMIT 1
    ];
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

  private static Id nonAdminStandardProfileId() {
    List<Profile> minAccess = [
      SELECT Id
      FROM Profile
      WHERE Name = 'Minimum Access - Salesforce'
      LIMIT 1
    ];
    if (!minAccess.isEmpty()) {
      return minAccess[0].Id;
    }
    List<Profile> profiles = [
      SELECT Id
      FROM Profile
      WHERE
        UserType = 'Standard'
        AND PermissionsModifyAllData = FALSE
        AND PermissionsViewAllData = FALSE
      ORDER BY Name
      LIMIT 1
    ];
    System.assert(
      !profiles.isEmpty(),
      'A non-admin Standard profile is required.'
    );
    return profiles[0].Id;
  }

  private static void assignPermissionSet(Id userId, String psName) {
    PermissionSet ps = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = :psName
      LIMIT 1
    ];
    insert new PermissionSetAssignment(
      AssigneeId = userId,
      PermissionSetId = ps.Id
    );
  }

  @IsTest
  static void testRoleNotifications_TeacherAndDualModeResponsiblesAndStudent() {
    Id stdProfileId = nonAdminStandardProfileId();
    User teacherUser = createUser('RT1', stdProfileId);
    User lmdRespUser = createUser('RR1', stdProfileId);
    User ingRespUser = createUser('RR2', stdProfileId);
    User studentUser = createUser('RS1', stdProfileId);

    assignPermissionSet(teacherUser.Id, 'PFE_Teacher_Access');
    assignPermissionSet(lmdRespUser.Id, 'PFE_Responsable_Access');
    assignPermissionSet(ingRespUser.Id, 'PFE_Responsable_Access');
    assignPermissionSet(studentUser.Id, 'PFE_Student_Access');

    Academic_Year__c ay = new Academic_Year__c(
      Name = '2026-2027',
      Start_Date__c = Date.newInstance(2026, 9, 1),
      End_Date__c = Date.newInstance(2027, 6, 30),
      Status__c = 'Active'
    );
    Database.insert(ay, AccessLevel.SYSTEM_MODE);

    Database.insert(
      new List<Enseignant__c>{
        new Enseignant__c(
          Nom__c = 'Teacher',
          Prenom__c = 'Normal',
          Matricule__c = 'TCH-NOTIF-1',
          Grade__c = 'MCA',
          Date_Recrutement__c = Date.today().addYears(-3),
          Utilisateur_Salesforce__c = teacherUser.Id
        ),
        new Enseignant__c(
          Nom__c = 'RespLmd',
          Prenom__c = 'Dual',
          Matricule__c = 'TCH-NOTIF-2',
          Grade__c = 'Professeur',
          Date_Recrutement__c = Date.today().addYears(-5),
          Utilisateur_Salesforce__c = lmdRespUser.Id
        ),
        new Enseignant__c(
          Nom__c = 'RespIng',
          Prenom__c = 'Dual',
          Matricule__c = 'TCH-NOTIF-3',
          Grade__c = 'MCA',
          Date_Recrutement__c = Date.today().addYears(-4),
          Utilisateur_Salesforce__c = ingRespUser.Id
        )
      },
      AccessLevel.SYSTEM_MODE
    );

    Database.insert(
      new List<Responsable_c__c>{
        new Responsable_c__c(
          Name = 'LMD Resp',
          User__c = lmdRespUser.Id,
          Academic_Year__c = ay.Id,
          Type_responsable__c = 'LMD'
        ),
        new Responsable_c__c(
          Name = 'ING Resp',
          User__c = ingRespUser.Id,
          Academic_Year__c = ay.Id,
          Type_responsable__c = 'INGENIEUR'
        )
      },
      AccessLevel.SYSTEM_MODE
    );

    Database.insert(
      new Etudiant__c(
        Prenom__c = 'Nora',
        Nom__c = 'Student',
        Email__c = studentUser.Email,
        Matricule__c = 'ETU-NOTIF-1',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 14.5,
        Utilisateur_Salesforce__c = studentUser.Id
      ),
      AccessLevel.SYSTEM_MODE
    );

    Database.insert(
      new List<Notification__c>{
        new Notification__c(
          Destinataire__c = teacherUser.Id,
          Titre__c = 'Teacher Unread',
          Message__c = 'For teacher only.',
          Date_Notification__c = Datetime.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet'
        ),
        new Notification__c(
          Destinataire__c = lmdRespUser.Id,
          Titre__c = 'LMD Unread',
          Message__c = 'For LMD responsible only.',
          Date_Notification__c = Datetime.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet'
        ),
        new Notification__c(
          Destinataire__c = lmdRespUser.Id,
          Titre__c = 'LMD Read',
          Message__c = 'Already read.',
          Date_Notification__c = Datetime.now().addHours(-2),
          Lu__c = true,
          Type_Notification__c = 'Autre'
        ),
        new Notification__c(
          Destinataire__c = ingRespUser.Id,
          Titre__c = 'ING Unread',
          Message__c = 'For Ingenieur responsible only.',
          Date_Notification__c = Datetime.now(),
          Lu__c = false,
          Type_Notification__c = 'Encadrement'
        ),
        new Notification__c(
          Destinataire__c = studentUser.Id,
          Titre__c = 'Student Unread',
          Message__c = 'For student only.',
          Date_Notification__c = Datetime.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet'
        )
      },
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    TeacherDashboardController.TeacherDashboardDTO teacherDto;
    System.runAs(teacherUser) {
      teacherDto = TeacherDashboardController.getTeacherDashboardData();
    }

    ResponsiblePortalController.ResponsibleDashboardDTO lmdRespDto;
    TeacherDashboardController.TeacherDashboardDTO lmdTeacherDto;
    System.runAs(lmdRespUser) {
      lmdRespDto = ResponsiblePortalController.getResponsibleDashboardData();
      lmdTeacherDto = TeacherDashboardController.getTeacherDashboardData();
    }

    ResponsiblePortalController.ResponsibleDashboardDTO ingRespDto;
    TeacherDashboardController.TeacherDashboardDTO ingTeacherDto;
    System.runAs(ingRespUser) {
      ingRespDto = ResponsiblePortalController.getResponsibleDashboardData();
      ingTeacherDto = TeacherDashboardController.getTeacherDashboardData();
    }

    StudentPortalController.StudentDashboardDTO studentDto;
    PortalNotificationController.NotificationsResultDTO studentNotifs;
    System.runAs(studentUser) {
      studentDto = StudentPortalController.getStudentDashboardData();
      studentNotifs = PortalNotificationController.getMyNotifications();
    }
    Test.stopTest();

    // 1. Normal Teacher in Teacher Mode
    System.assertEquals(1, teacherDto.unreadNotificationsCount);
    System.assertEquals(1, teacherDto.recentNotifications.size());
    System.assertEquals(
      'Teacher Unread',
      teacherDto.recentNotifications[0].title
    );
    System.assert(
      !teacherDto.warnings.contains(
        'Insufficient field permissions to read Notifications.'
      )
    );

    // 2 & 3. LMD Responsible in Responsible Mode and Teacher Mode
    System.assertEquals(1, lmdRespDto.unreadNotificationsCount);
    System.assertEquals(1, lmdTeacherDto.unreadNotificationsCount);
    System.assertEquals(2, lmdTeacherDto.recentNotifications.size());
    System.assertEquals(
      'LMD Unread',
      lmdTeacherDto.recentNotifications[0].title
    );
    System.assert(
      !lmdTeacherDto.warnings.contains(
        'Insufficient field permissions to read Notifications.'
      )
    );

    // 4 & 5. Ingenieur Responsible in Responsible Mode and Teacher Mode
    System.assertEquals(1, ingRespDto.unreadNotificationsCount);
    System.assertEquals(1, ingTeacherDto.unreadNotificationsCount);
    System.assertEquals(1, ingTeacherDto.recentNotifications.size());
    System.assertEquals(
      'ING Unread',
      ingTeacherDto.recentNotifications[0].title
    );
    System.assert(
      !ingTeacherDto.warnings.contains(
        'Insufficient field permissions to read Notifications.'
      )
    );

    // 6. Student notification access & isolation
    System.assertEquals(1, studentDto.unreadNotificationsCount);
    System.assertEquals(1, studentNotifs.unreadCount);
    System.assertEquals('Student Unread', studentNotifs.notifications[0].title);
  }

  @IsTest
  static void testNotifications_UnreadableOptionalFieldsAndNoObjectAccess() {
    Id stdProfileId = nonAdminStandardProfileId();
    User strippedUser = createUser('ST1', stdProfileId);
    User noObjUser = createUser('NO1', stdProfileId);

    // User 1: Notification__c Read + Destinataire__c Read only (no Titre__c / Message__c / Lu__c / Type_Notification__c)
    PermissionSet strippedPs = new PermissionSet(
      Name = 'TD_Stripped_Notif_' + String.valueOf(DateTime.now().getTime()),
      Label = 'Stripped Notif Access'
    );
    insert strippedPs;
    insert new ObjectPermissions(
      ParentId = strippedPs.Id,
      SobjectType = 'Notification__c',
      PermissionsRead = true
    );
    insert new FieldPermissions(
      ParentId = strippedPs.Id,
      SobjectType = 'Notification__c',
      Field = 'Notification__c.Destinataire__c',
      PermissionsRead = true
    );
    insert new PermissionSetAssignment(
      AssigneeId = strippedUser.Id,
      PermissionSetId = strippedPs.Id
    );

    // User 2: Enseignant__c Read only, NO Notification__c Read
    PermissionSet noObjPs = new PermissionSet(
      Name = 'TD_NoNotifObj_' + String.valueOf(DateTime.now().getTime()),
      Label = 'No Notif Object Access'
    );
    insert noObjPs;
    insert new ObjectPermissions(
      ParentId = noObjPs.Id,
      SobjectType = 'Enseignant__c',
      PermissionsRead = true
    );
    insert new PermissionSetAssignment(
      AssigneeId = noObjUser.Id,
      PermissionSetId = noObjPs.Id
    );

    Database.insert(
      new Notification__c(
        Destinataire__c = strippedUser.Id,
        Titre__c = 'Hidden Title',
        Message__c = 'Hidden Message',
        Date_Notification__c = Datetime.now(),
        Lu__c = false,
        Type_Notification__c = 'Sujet'
      ),
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    TeacherDashboardController.TeacherDashboardDTO strippedDto;
    System.runAs(strippedUser) {
      strippedDto = TeacherDashboardController.getTeacherDashboardData();
    }

    TeacherDashboardController.TeacherDashboardDTO noObjDto;
    System.runAs(noObjUser) {
      noObjDto = TeacherDashboardController.getTeacherDashboardData();
    }
    Test.stopTest();

    System.assertEquals(1, strippedDto.unreadNotificationsCount);
    System.assertEquals(1, strippedDto.recentNotifications.size());
    System.assertNotEquals(
      'Hidden Title',
      strippedDto.recentNotifications[0].title,
      'Unreadable Titre__c must be stripped.'
    );
    System.assertEquals(
      null,
      strippedDto.recentNotifications[0].message,
      'Unreadable Message__c must be stripped.'
    );

    System.assertEquals(0, noObjDto.recentNotifications.size());
    System.assert(
      noObjDto.warnings.contains(
        'You do not have access to Notification records.'
      ),
      'Missing object Read must report warning.'
    );
  }
}
