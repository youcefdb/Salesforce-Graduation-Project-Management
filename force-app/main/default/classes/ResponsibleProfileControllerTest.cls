@IsTest
private class ResponsibleProfileControllerTest {
  private static User createTestUser(String suffix) {
    Profile standardProfile = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard'
      LIMIT 1
    ];

    String uniqueToken = String.valueOf(DateTime.now().getTime()) + suffix;
    User testUser = new User(
      FirstName = 'Meriem',
      LastName = 'Responsible' + suffix,
      Email = 'responsible.' + uniqueToken + '@university.edu',
      Username = 'responsible.' + uniqueToken + '@university.edu.test',
      Alias = ('resp' + suffix).left(8),
      TimeZoneSidKey = 'Europe/Paris',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      Phone = '+213555010101',
      ProfileId = standardProfile.Id
    );
    insert testUser;
    List<PermissionSet> roleAccess = [
      SELECT Id
      FROM PermissionSet
      WHERE Name IN ('PFE_Teacher_Access', 'PFE_Responsable_Access')
    ];
    System.assertEquals(
      2,
      roleAccess.size(),
      'Teacher and Responsible access permission sets must be deployed.'
    );
    insert new List<PermissionSetAssignment>{
      new PermissionSetAssignment(
        AssigneeId = testUser.Id,
        PermissionSetId = roleAccess[0].Id
      ),
      new PermissionSetAssignment(
        AssigneeId = testUser.Id,
        PermissionSetId = roleAccess[1].Id
      )
    };
    return testUser;
  }

  private static Academic_Year__c createAcademicYear() {
    Academic_Year__c ay = new Academic_Year__c(
      Name = '2025-2026',
      Start_Date__c = Date.newInstance(2025, 9, 1),
      End_Date__c = Date.newInstance(2026, 6, 30),
      Status__c = 'Active'
    );
    insert ay;
    return ay;
  }

  private static Enseignant__c createTeacher(
    Id userId,
    String matriculeSuffix,
    String grade
  ) {
    Enseignant__c teacher = new Enseignant__c(
      Nom__c = 'Responsible',
      Prenom__c = 'Meriem',
      Email__c = 'teacher.' + matriculeSuffix + '@university.edu',
      Matricule__c = 'MAT-' + matriculeSuffix,
      Grade__c = grade,
      Date_Recrutement__c = Date.today().addYears(-5),
      Utilisateur_Salesforce__c = userId
    );
    insert teacher;
    return teacher;
  }

  @IsTest
  static void testGetResponsibleProfile_FullDataWithMultipleDepartments() {
    User respUser = createTestUser('A');
    Academic_Year__c ay = createAcademicYear();

    Responsable_c__c resp = new Responsable_c__c(
      Name = 'Resp 2025-2026',
      User__c = respUser.Id,
      Academic_Year__c = ay.Id
    );
    Database.insert(resp, AccessLevel.SYSTEM_MODE);

    Enseignant__c teacher = createTeacher(respUser.Id, '1001', 'MCA');

    Department__c deptCs = new Department__c(
      Name = 'Computer Science',
      Description__c = 'CS Department',
      Status__c = 'Actif'
    );
    Department__c deptMath = new Department__c(
      Name = 'Mathematics',
      Description__c = 'Math Department',
      Status__c = 'Actif'
    );
    insert new List<Department__c>{ deptCs, deptMath };

    insert new List<Teacher_Department__c>{
      new Teacher_Department__c(
        Enseignant__c = teacher.Id,
        Department__c = deptCs.Id
      ),
      new Teacher_Department__c(
        Enseignant__c = teacher.Id,
        Department__c = deptMath.Id
      )
    };

    Test.startTest();
    ResponsibleProfileController.ResponsibleProfileDTO dto;
    System.runAs(respUser) {
      dto = ResponsibleProfileController.getResponsibleProfile();
    }
    Test.stopTest();

    System.assertEquals(
      respUser.Id,
      dto.userId,
      'Should return current user ID'
    );
    System.assertEquals('Meriem', dto.firstName);
    System.assertEquals('ResponsibleA', dto.lastName);
    System.assertEquals('Meriem ResponsibleA', dto.fullName);
    System.assertEquals(respUser.Email.toLowerCase(), dto.email.toLowerCase());
    System.assertEquals('+213555010101', dto.phone);

    System.assertEquals(true, dto.isResponsible);
    System.assertEquals('Teacher · Responsible', dto.userRole);
    System.assertEquals('2025-2026', dto.academicYear);
    System.assertEquals(false, dto.hasMultipleResponsibleRecords);

    System.assertEquals(true, dto.hasTeacherRecord);
    System.assertEquals('MCA', dto.grade);
    System.assertEquals(Date.today().addYears(-5), dto.recruitmentDate);
    System.assertEquals(false, dto.hasMultipleTeacherRecords);

    System.assertEquals(true, dto.hasDepartments);
    System.assertEquals(2, dto.departments.size());
    System.assertEquals('Computer Science', dto.departments[0]);
    System.assertEquals('Mathematics', dto.departments[1]);
    System.assertEquals(
      0,
      dto.warnings.size(),
      'No warnings expected when all records exist'
    );
  }

  @IsTest
  static void testGetResponsibleProfile_MissingRecordsHandledGracefully() {
    User plainUser = createTestUser('B');

    Test.startTest();
    ResponsibleProfileController.ResponsibleProfileDTO dto;
    System.runAs(plainUser) {
      dto = ResponsibleProfileController.getResponsibleProfile();
    }
    Test.stopTest();

    System.assertEquals(plainUser.Id, dto.userId);
    System.assertEquals(false, dto.isResponsible);
    System.assertEquals('Teacher', dto.userRole);
    System.assertEquals(false, dto.hasTeacherRecord);
    System.assertEquals(false, dto.hasDepartments);
    System.assert(
      dto.warnings.size() >= 1,
      'Warnings should explain missing Teacher record'
    );
  }

  @IsTest
  static void testGetResponsibleProfile_TeacherWithoutDepartmentsAndDuplicates() {
    User respUser = createTestUser('C');
    Academic_Year__c ay = createAcademicYear();

    Database.insert(
      new List<Responsable_c__c>{
        new Responsable_c__c(
          Name = 'Resp 1',
          User__c = respUser.Id,
          Academic_Year__c = ay.Id
        ),
        new Responsable_c__c(
          Name = 'Resp 2',
          User__c = respUser.Id,
          Academic_Year__c = ay.Id
        )
      },
      AccessLevel.SYSTEM_MODE
    );

    createTeacher(respUser.Id, '2001', 'Professeur');

    Test.startTest();
    ResponsibleProfileController.ResponsibleProfileDTO dto;
    System.runAs(respUser) {
      dto = ResponsibleProfileController.getResponsibleProfile();
    }
    Test.stopTest();

    System.assertEquals(true, dto.isResponsible);
    System.assertEquals(true, dto.hasMultipleResponsibleRecords);
    System.assertEquals(true, dto.hasTeacherRecord);
    System.assertEquals('Professeur', dto.grade);
    System.assertEquals(false, dto.hasDepartments);
    System.assertEquals(0, dto.departments.size());
    System.assert(
      dto.warnings.size() >= 2,
      'Should warn about duplicate Responsible and missing departments'
    );
  }

  @IsTest
  static void testGetResponsibleProfile_UserIsolation() {
    User userA = createTestUser('D');
    User userB = createTestUser('E');
    Academic_Year__c ay = createAcademicYear();

    Database.insert(
      new Responsable_c__c(
        Name = 'Resp B',
        User__c = userB.Id,
        Academic_Year__c = ay.Id
      ),
      AccessLevel.SYSTEM_MODE
    );
    Enseignant__c teacherB = createTeacher(userB.Id, '3001', 'MCB');
    Department__c deptB = new Department__c(
      Name = 'Physics',
      Description__c = 'Physics Department',
      Status__c = 'Actif'
    );
    insert deptB;
    insert new Teacher_Department__c(
      Enseignant__c = teacherB.Id,
      Department__c = deptB.Id
    );

    Test.startTest();
    ResponsibleProfileController.ResponsibleProfileDTO dtoA;
    System.runAs(userA) {
      dtoA = ResponsibleProfileController.getResponsibleProfile();
    }
    Test.stopTest();

    System.assertEquals(userA.Id, dtoA.userId);
    System.assertEquals(
      false,
      dtoA.isResponsible,
      'User A must not see User B Responsible record'
    );
    System.assertEquals(
      false,
      dtoA.hasTeacherRecord,
      'User A must not see User B Teacher record'
    );
    System.assertEquals(
      0,
      dtoA.departments.size(),
      'User A must not see User B Departments'
    );
  }
}
