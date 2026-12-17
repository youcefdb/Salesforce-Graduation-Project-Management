@IsTest
private class PortalContextControllerTest {
  private static Id nonAdminStandardProfileId() {
    List<Profile> profiles = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard' AND PermissionsModifyAllData = FALSE
      ORDER BY Name
      LIMIT 1
    ];
    System.assert(
      !profiles.isEmpty(),
      'A non-admin internal profile is required for role tests.'
    );
    return profiles[0].Id;
  }

  private static User createUser(String suffix, Id profileId) {
    String token = String.valueOf(DateTime.now().getTime()) + suffix;
    User u = new User(
      FirstName = 'Test',
      LastName = 'User' + suffix,
      Email = 'portal.' + token + '@university.edu',
      Username = 'portal.' + token + '@university.edu.test',
      Alias = ('prt' + suffix).left(8),
      TimeZoneSidKey = 'Europe/Paris',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      ProfileId = profileId
    );
    insert u;
    return u;
  }

  private static void assignRoleAccess(
    User targetUser,
    List<String> permissionSetNames
  ) {
    if (permissionSetNames.isEmpty()) {
      return;
    }
    Map<String, PermissionSet> byName = new Map<String, PermissionSet>();
    for (PermissionSet ps : [
      SELECT Id, Name
      FROM PermissionSet
      WHERE Name IN :permissionSetNames
    ]) {
      byName.put(ps.Name, ps);
    }
    System.assertEquals(
      permissionSetNames.size(),
      byName.size(),
      'The role access permission sets required by this application must be deployed.'
    );
    List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
    for (String name : permissionSetNames) {
      assignments.add(
        new PermissionSetAssignment(
          AssigneeId = targetUser.Id,
          PermissionSetId = byName.get(name).Id
        )
      );
    }
    insert assignments;
  }

  @IsTest
  static void testStudentRoleResolution() {
    Id standardProfileId = nonAdminStandardProfileId();
    User studentUser = createUser('S1', standardProfileId);
    assignRoleAccess(studentUser, new List<String>{ 'PFE_Student_Access' });

    Database.insert(
      new Etudiant__c(
        Prenom__c = 'Amine',
        Nom__c = 'Ziani',
        Email__c = 'amine.ziani@university.edu',
        Matricule__c = 'ETU-9101',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 14.5,
        Utilisateur_Salesforce__c = studentUser.Id
      ),
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    PortalContextController.PortalUserContextDTO ctx;
    System.runAs(studentUser) {
      ctx = PortalContextController.getPortalUserContext();
    }
    Test.stopTest();

    System.assertEquals(PortalContextController.ROLE_STUDENT, ctx.role);
    System.assertEquals(true, ctx.isStudent);
    System.assertEquals(false, ctx.isResponsible);
    System.assertEquals(false, ctx.canSwitchWorkspace);
    System.assertEquals(studentUser.Id, ctx.userId);
    System.assertEquals(false, ctx.hasTeacherRecord);
    System.assertEquals(true, ctx.isRoleResolved);
    System.assertEquals('Amine Ziani', ctx.displayName);
    System.assertEquals('Student_Dashboard__c', ctx.homePageName);
    System.assert(!ctx.allowedPages.contains('My_Supervised_Projects__c'));
    System.assert(!ctx.allowedPages.contains('Responsible_Subjects__c'));
    System.assert(!ctx.allowedPages.contains('Teacher_Archives__c'));
    System.assert(!ctx.allowedPages.contains('Responsible_Archives__c'));
  }

  @IsTest
  static void testTeacherRoleResolution() {
    Id standardProfileId = nonAdminStandardProfileId();
    User teacherUser = createUser('T1', standardProfileId);
    assignRoleAccess(teacherUser, new List<String>{ 'PFE_Teacher_Access' });

    Database.insert(
      new Enseignant__c(
        Nom__c = 'Benali',
        Prenom__c = 'Karim',
        Matricule__c = 'TCH-9101',
        Grade__c = 'Professeur',
        Date_Recrutement__c = Date.today().addYears(-4),
        Utilisateur_Salesforce__c = teacherUser.Id
      ),
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    PortalContextController.PortalUserContextDTO ctx;
    System.runAs(teacherUser) {
      ctx = PortalContextController.getPortalUserContext();
    }
    Test.stopTest();

    System.assertEquals(PortalContextController.ROLE_TEACHER, ctx.role);
    System.assertEquals(true, ctx.hasTeacherRecord);
    System.assertEquals(false, ctx.isResponsible);
    System.assertEquals(false, ctx.canSwitchWorkspace);
    System.assertEquals(false, ctx.isStudent);
    System.assertEquals('Karim Benali', ctx.displayName);
    System.assertEquals('Home', ctx.homePageName);
    System.assert(ctx.allowedPages.contains('My_Supervised_Projects__c'));
    System.assert(ctx.allowedPages.contains('Teacher_Archives__c'));
    System.assert(!ctx.allowedPages.contains('Responsible_Subjects__c'));
    System.assert(!ctx.allowedPages.contains('Responsible_Archives__c'));
  }

  @IsTest
  static void testResponsibleRoleResolution() {
    Id standardProfileId = nonAdminStandardProfileId();
    User respUser = createUser('R1', standardProfileId);
    assignRoleAccess(
      respUser,
      new List<String>{ 'PFE_Teacher_Access', 'PFE_Responsable_Access' }
    );

    Academic_Year__c ay = new Academic_Year__c(
      Name = '2025-2026',
      Start_Date__c = Date.newInstance(2025, 9, 1),
      End_Date__c = Date.newInstance(2026, 6, 30),
      Status__c = 'Active'
    );
    Database.insert(ay, AccessLevel.SYSTEM_MODE);

    Database.insert(
      new Enseignant__c(
        Nom__c = 'Bey',
        Prenom__c = 'Meriem',
        Matricule__c = 'TCH-9102',
        Grade__c = 'MCA',
        Date_Recrutement__c = Date.today().addYears(-6),
        Utilisateur_Salesforce__c = respUser.Id
      ),
      AccessLevel.SYSTEM_MODE
    );

    Database.insert(
      new Responsable_c__c(
        Name = 'Resp LMD',
        User__c = respUser.Id,
        Academic_Year__c = ay.Id,
        Type_responsable__c = 'LMD'
      ),
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    PortalContextController.PortalUserContextDTO ctx;
    System.runAs(respUser) {
      ctx = PortalContextController.getPortalUserContext();
    }
    Test.stopTest();

    System.assertEquals(PortalContextController.ROLE_RESPONSIBLE, ctx.role);
    System.assertEquals(
      PortalContextController.ROLE_RESPONSIBLE,
      ctx.portalType
    );
    System.assertEquals(
      PortalContextController.ROLE_TEACHER,
      ctx.academicIdentity
    );
    System.assertEquals(true, ctx.hasTeacherRecord);
    System.assertEquals(true, ctx.isResponsible);
    System.assertEquals(true, ctx.canSwitchWorkspace);
    System.assertEquals(respUser.Id, ctx.userId);
    System.assertEquals('MCA', ctx.academicGrade);
    System.assertEquals('LMD', ctx.responsibleType);
    System.assertEquals('Responsible_Dashboard__c', ctx.homePageName);
    System.assert(ctx.allowedPages.contains('My_Supervised_Projects__c'));
    System.assert(
      ctx.allowedPages.contains('Teacher_Supervision_Requests__c')
    );
    System.assert(ctx.allowedPages.contains('My_PFE_Subjects__c'));
    System.assert(ctx.allowedPages.contains('Responsible_Dashboard__c'));
    System.assert(ctx.allowedPages.contains('Responsible_Proposals__c'));
    System.assert(ctx.allowedPages.contains('Responsible_Subjects__c'));
    System.assert(ctx.allowedPages.contains('Responsible_Archives__c'));
    System.assert(!ctx.allowedPages.contains('Teacher_Archives__c'));
    System.assert(!ctx.allowedPages.contains('Student_PFE__c'));
  }

  @IsTest
  static void testResponsibleWithoutTeacherFailsClosed() {
    Id standardProfileId = nonAdminStandardProfileId();
    User orphanRespUser = createUser('R2', standardProfileId);
    assignRoleAccess(
      orphanRespUser,
      new List<String>{ 'PFE_Responsable_Access' }
    );

    Academic_Year__c ay = new Academic_Year__c(
      Name = '2026-2027',
      Start_Date__c = Date.newInstance(2026, 9, 1),
      End_Date__c = Date.newInstance(2027, 6, 30),
      Status__c = 'Active'
    );
    Database.insert(ay, AccessLevel.SYSTEM_MODE);

    Database.insert(
      new Responsable_c__c(
        Name = 'Orphan Resp',
        User__c = orphanRespUser.Id,
        Academic_Year__c = ay.Id,
        Type_responsable__c = 'INGENIEUR'
      ),
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    PortalContextController.PortalUserContextDTO ctx;
    System.runAs(orphanRespUser) {
      ctx = PortalContextController.getPortalUserContext();
    }
    Test.stopTest();

    System.assertEquals(PortalContextController.ROLE_UNRESOLVED, ctx.role);
    System.assertEquals(false, ctx.isRoleResolved);
    System.assertEquals(false, ctx.isResponsible);
    System.assertEquals(0, ctx.allowedPages.size());
  }

  @IsTest
  static void testInternalAdminWithoutAcademicRecord() {
    Id adminProfileId = UserInfo.getProfileId();
    User adminUser = createUser('A1', adminProfileId);

    Test.startTest();
    PortalContextController.PortalUserContextDTO ctx;
    System.runAs(adminUser) {
      ctx = PortalContextController.getPortalUserContext();
    }
    Test.stopTest();

    System.assertEquals(PortalContextController.ROLE_INTERNAL_ADMIN, ctx.role);
    System.assertEquals(false, ctx.isRoleResolved);
    System.assertEquals(0, ctx.allowedPages.size());
  }

  @IsTest
  static void testRoleConflict_StudentAndTeacher() {
    Id standardProfileId = nonAdminStandardProfileId();
    User conflictUser = createUser('C1', standardProfileId);
    assignRoleAccess(
      conflictUser,
      new List<String>{ 'PFE_Student_Access', 'PFE_Teacher_Access' }
    );

    Database.insert(
      new Etudiant__c(
        Prenom__c = 'Samir',
        Nom__c = 'Conflict',
        Email__c = 'samir.conflict@university.edu',
        Matricule__c = 'ETU-9199',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 13.0,
        Utilisateur_Salesforce__c = conflictUser.Id
      ),
      AccessLevel.SYSTEM_MODE
    );

    Database.insert(
      new Enseignant__c(
        Nom__c = 'Conflict',
        Prenom__c = 'Samir',
        Matricule__c = 'TCH-9199',
        Grade__c = 'Professeur',
        Date_Recrutement__c = Date.today().addYears(-2),
        Utilisateur_Salesforce__c = conflictUser.Id
      ),
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    PortalContextController.PortalUserContextDTO ctx;
    System.runAs(conflictUser) {
      ctx = PortalContextController.getPortalUserContext();
    }
    Test.stopTest();

    System.assertEquals(true, ctx.hasRoleConflict);
    System.assertEquals(false, ctx.isRoleResolved);
    System.assertEquals(PortalContextController.ROLE_UNRESOLVED, ctx.role);
    System.assertEquals(0, ctx.allowedPages.size());
  }
}
