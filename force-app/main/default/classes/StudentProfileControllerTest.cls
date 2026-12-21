@IsTest
private class StudentProfileControllerTest {
  private static User createUser(String suffix, Id profileId) {
    String token = String.valueOf(DateTime.now().getTime()) + suffix;
    User u = new User(
      FirstName = 'Lina',
      LastName = 'Student' + suffix,
      Email = 'student.' + token + '@university.edu',
      Username = 'student.' + token + '@university.edu.test',
      Alias = ('stu' + suffix).left(8),
      TimeZoneSidKey = 'Europe/Paris',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      ProfileId = profileId
    );
    insert u;
    return u;
  }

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
      'A non-admin internal profile is required for student tests.'
    );
    return profiles[0].Id;
  }

  @IsTest
  static void testGetStudentProfile_MasterStudent() {
    Id profileId = nonAdminStandardProfileId();
    User studentUser = createUser('M1', profileId);
    PermissionSet studentAccess = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'PFE_Student_Access'
      LIMIT 1
    ];
    insert new PermissionSetAssignment(
      AssigneeId = studentUser.Id,
      PermissionSetId = studentAccess.Id
    );

    Sp_cialit__c aiSpec = new Sp_cialit__c(Name = 'Artificial Intelligence');
    insert aiSpec;

    Database.insert(
      new List<Etudiant__c>{
        new Etudiant__c(
          Prenom__c = 'Lina',
          Nom__c = 'Haddad',
          Email__c = 'lina.haddad@university.edu',
          Matricule__c = 'ETU-8001',
          Type_Etudiant__c = 'Master',
          Sp_cialit__c = aiSpec.Id,
          Specialite__c = 'Artificial Intelligence',
          Moyenne_M1__c = 15.75,
          Utilisateur_Salesforce__c = studentUser.Id
        )
      },
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    StudentProfileController.StudentProfileDTO dto;
    System.runAs(studentUser) {
      dto = StudentProfileController.getStudentProfile();
    }
    Test.stopTest();

    System.assertEquals(true, dto.hasStudentRecord);
    System.assertEquals('Lina Haddad', dto.fullName);
    System.assertEquals('ETU-8001', dto.matricule);
    System.assertEquals('Master', dto.studentType);
    System.assertEquals('Artificial Intelligence', dto.specialty);
    System.assertEquals(15.75, dto.moyenneM1);
  }

  @IsTest
  static void testGetStudentProfile_MissingStudentRecord() {
    Profile stdProfile = [
      SELECT Id
      FROM Profile
      WHERE UserType = 'Standard'
      LIMIT 1
    ];
    User plainUser = createUser('M2', stdProfile.Id);

    Test.startTest();
    StudentProfileController.StudentProfileDTO dto;
    System.runAs(plainUser) {
      dto = StudentProfileController.getStudentProfile();
    }
    Test.stopTest();

    System.assertEquals(false, dto.hasStudentRecord);
    System.assert(dto.warnings.size() >= 1);
  }

  @IsTest
  static void testGetStudentProfile_LookupTakesPrecedenceAndTextFallback() {
    Id profileId = nonAdminStandardProfileId();
    User lookupUser = createUser('L1', profileId);
    User fallbackUser = createUser('L2', profileId);
    PermissionSet studentAccess = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'PFE_Student_Access'
      LIMIT 1
    ];
    insert new List<PermissionSetAssignment>{
      new PermissionSetAssignment(
        AssigneeId = lookupUser.Id,
        PermissionSetId = studentAccess.Id
      ),
      new PermissionSetAssignment(
        AssigneeId = fallbackUser.Id,
        PermissionSetId = studentAccess.Id
      )
    };

    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    insert seSpec;

    Database.insert(
      new List<Etudiant__c>{
        new Etudiant__c(
          Prenom__c = 'Manel',
          Nom__c = 'Khiri',
          Email__c = 'manel.lookup@university.edu',
          Matricule__c = 'ETU-8010',
          Type_Etudiant__c = 'Master',
          Specialite__c = 'Networks',
          Sp_cialit__c = seSpec.Id,
          Moyenne_M1__c = 14.5,
          Utilisateur_Salesforce__c = lookupUser.Id
        ),
        new Etudiant__c(
          Prenom__c = 'Sami',
          Nom__c = 'Fallback',
          Email__c = 'sami.fallback@university.edu',
          Matricule__c = 'ETU-8011',
          Type_Etudiant__c = 'Master',
          Specialite__c = 'Networks',
          Sp_cialit__c = null,
          Moyenne_M1__c = 13.0,
          Utilisateur_Salesforce__c = fallbackUser.Id
        )
      },
      AccessLevel.SYSTEM_MODE
    );

    Test.startTest();
    StudentProfileController.StudentProfileDTO lookupDto;
    StudentProfileController.StudentProfileDTO fallbackDto;
    System.runAs(lookupUser) {
      lookupDto = StudentProfileController.getStudentProfile();
    }
    System.runAs(fallbackUser) {
      fallbackDto = StudentProfileController.getStudentProfile();
    }
    Test.stopTest();

    System.assertEquals(
      'Software Engineer',
      lookupDto.specialty,
      'Lookup Sp_cialit__r.Name must take precedence over Specialite__c.'
    );
    System.assertEquals(
      null,
      fallbackDto.specialty,
      'Legacy Specialite__c text must never be used as fallback when Sp_cialit__c is null.'
    );
  }
}
