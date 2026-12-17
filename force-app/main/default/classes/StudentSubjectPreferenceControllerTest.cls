@IsTest
private class StudentSubjectPreferenceControllerTest {

    @TestSetup
    static void setupData() {
        Enseignant__c teacher = new Enseignant__c(
            Nom__c = 'Test',
            Prenom__c = 'Teacher',
            Matricule__c = 'ENS-TEST-001',
            Date_Recrutement__c = Date.today(),
            Grade__c = 'Professeur'
        );
        insert teacher;

        List<Sujet_PFE__c> subjects = new List<Sujet_PFE__c>();

        for (Integer i = 1; i <= 10; i++) {
            subjects.add(new Sujet_PFE__c(
                Name = 'Sujet Test ' + i,
                Description__c = 'Description du sujet de test numero ' + i,
                Encadrant__c = teacher.Id,
                Date_de_proposition__c = Date.today(),
                Statut__c = 'Disponible',
                Type_de_proposition__c = 'Enseignant'
            ));
        }

        subjects.add(new Sujet_PFE__c(
            Name = 'Sujet Archive',
            Description__c = 'Sujet non disponible',
            Encadrant__c = teacher.Id,
            Date_de_proposition__c = Date.today(),
            Statut__c = 'Archivé',
            Type_de_proposition__c = 'Enseignant'
        ));

        insert subjects;
    }

    private static User createStudentUser(String suffix) {
        Profile p = [
            SELECT Id
            FROM Profile
            WHERE Name = 'System Administrator'
            LIMIT 1
        ];

        String uniqueValue = suffix + '.' +
            String.valueOf(DateTime.now().getTime()) +
            '@example.test';

        User u = new User(
            Alias = ('et' + suffix).left(8),
            Email = uniqueValue,
            EmailEncodingKey = 'UTF-8',
            LastName = 'Etudiant ' + suffix,
            LanguageLocaleKey = 'fr',
            LocaleSidKey = 'fr_FR',
            TimeZoneSidKey = 'Europe/Paris',
            Username = uniqueValue,
            ProfileId = p.Id
        );
        insert u;
        return u;
    }

    private static User createStandardUserWithStudentPermSet(String suffix) {
        Profile p = [
            SELECT Id
            FROM Profile
            WHERE UserType = 'Standard'
            AND Name != 'System Administrator'
            LIMIT 1
        ];

        String uniqueValue = 'std.' + suffix + '.' +
            String.valueOf(DateTime.now().getTime()) +
            '@example.test';

        User u = new User(
            Alias = ('st' + suffix).left(8),
            Email = uniqueValue,
            EmailEncodingKey = 'UTF-8',
            LastName = 'Student ' + suffix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Europe/Paris',
            Username = uniqueValue,
            ProfileId = p.Id
        );
        insert u;

        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'PFE_Student_Access'
            LIMIT 1
        ];
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert new PermissionSetAssignment(
                AssigneeId = u.Id,
                PermissionSetId = ps.Id
            );
        }
        return u;
    }

    private static Etudiant__c createStudent(
        User u,
        String suffix,
        Id groupId
    ) {
        Etudiant__c student = new Etudiant__c(
            Nom__c = 'Etudiant',
            Prenom__c = suffix,
            Email__c = suffix + '@example.test',
            Utilisateur_Salesforce__c = u.Id,
            Groupe__c = groupId
        );
        Database.insert(student, AccessLevel.SYSTEM_MODE);
        return student;
    }

    private static List<Id> getSubjectIds() {
        List<Id> ids = new List<Id>();

        for (Sujet_PFE__c subject : [
            SELECT Id
            FROM Sujet_PFE__c
            WHERE Statut__c = 'Disponible'
            ORDER BY Name
        ]) {
            ids.add(subject.Id);
        }

        return ids;
    }

    private static List<Integer> getRanks() {
        List<Integer> ranks = new List<Integer>();

        for (Integer i = 1; i <= 10; i++) {
            ranks.add(i);
        }

        return ranks;
    }

    @IsTest
    static void testGetAvailableSubjects() {
        Test.startTest();
        List<Sujet_PFE__c> result =
            StudentSubjectPreferenceController.getAvailableSubjects();
        Test.stopTest();

        System.assertEquals(10, result.size());
    }

    @IsTest
    static void testSaveAndGetIndividualPreferences() {
        User u = createStudentUser('A');
        createStudent(u, 'A', null);

        System.runAs(u) {
            Test.startTest();

            StudentSubjectPreferenceController.savePreferences(
                getSubjectIds(),
                getRanks()
            );

            List<Preference_Sujet__c> saved =
                StudentSubjectPreferenceController.getMyPreferences();

            Test.stopTest();

            System.assertEquals(10, saved.size());
            System.assertEquals(1, saved[0].Rang__c);
            System.assertEquals(10, saved[9].Rang__c);
            System.assertEquals(null, saved[0].Groupe__c);
        }
    }

    @IsTest
    static void testGroupLeaderCanSavePreferences() {
        User leaderUser = createStudentUser('L');

        Groupe_PFE__c groupRecord = new Groupe_PFE__c();
        insert groupRecord;

        Etudiant__c leader = createStudent(
            leaderUser, 'Leader', groupRecord.Id
        );

        groupRecord.Chef_equipe__c = leader.Id;
        update groupRecord;

        System.runAs(leaderUser) {
            Test.startTest();

            StudentSubjectPreferenceController.savePreferences(
                getSubjectIds(),
                getRanks()
            );

            List<Preference_Sujet__c> saved =
                StudentSubjectPreferenceController.getMyPreferences();

            Test.stopTest();

            System.assertEquals(10, saved.size());
            System.assertEquals(groupRecord.Id, saved[0].Groupe__c);
            System.assertEquals(null, saved[0].Etudiant__c);
        }
    }

    @IsTest
    static void testNonLeaderCannotSaveGroupPreferences() {
        User leaderUser = createStudentUser('L2');
        User memberUser = createStudentUser('M');

        Groupe_PFE__c groupRecord = new Groupe_PFE__c();
        insert groupRecord;

        Etudiant__c leader = createStudent(
            leaderUser, 'Leader2', groupRecord.Id
        );

        createStudent(memberUser, 'Member2', groupRecord.Id);

        groupRecord.Chef_equipe__c = leader.Id;
        update groupRecord;

        System.runAs(memberUser) {
            try {
                StudentSubjectPreferenceController.savePreferences(
                    getSubjectIds(),
                    getRanks()
                );
                System.assert(
                    false,
                    'Un membre non chef ne doit pas modifier les préférences.'
                );
            } catch (AuraHandledException e) {
                System.assert(true);
            }
        }
    }

    @IsTest
    static void testNonLeaderCanReadGroupPreferences() {
        User leaderUser = createStudentUser('L3');
        User memberUser = createStudentUser('M3');

        Groupe_PFE__c groupRecord = new Groupe_PFE__c();
        insert groupRecord;

        Etudiant__c leader = createStudent(
            leaderUser, 'Leader3', groupRecord.Id
        );

        createStudent(memberUser, 'Member3', groupRecord.Id);

        groupRecord.Chef_equipe__c = leader.Id;
        update groupRecord;

        System.runAs(leaderUser) {
            StudentSubjectPreferenceController.savePreferences(
                getSubjectIds(),
                getRanks()
            );
        }

        System.runAs(memberUser) {
            List<Preference_Sujet__c> saved =
                StudentSubjectPreferenceController.getMyPreferences();

            System.assertEquals(10, saved.size());
            System.assertEquals(groupRecord.Id, saved[0].Groupe__c);
        }
    }

    @IsTest
    static void testRejectDuplicateSubjects() {
        User u = createStudentUser('B');
        createStudent(u, 'B', null);

        System.runAs(u) {
            List<Id> ids = getSubjectIds();
            ids[9] = ids[0];

            try {
                StudentSubjectPreferenceController.savePreferences(
                    ids,
                    getRanks()
                );
                System.assert(
                    false,
                    'Les sujets en double doivent être refusés.'
                );
            } catch (AuraHandledException e) {
                System.assert(true);
            }
        }
    }

    @IsTest
    static void testRejectInvalidNumberOfSubjects() {
        User u = createStudentUser('C');
        createStudent(u, 'C', null);

        System.runAs(u) {
            try {
                StudentSubjectPreferenceController.savePreferences(
                    new List<Id>(),
                    new List<Integer>()
                );
                System.assert(
                    false,
                    'Dix sujets sont obligatoires.'
                );
            } catch (AuraHandledException e) {
                System.assert(true);
            }
        }
    }

    @IsTest
    static void testIndividualStudentWithPermissionSetAndIsolation() {
        User studentAUser = createStandardUserWithStudentPermSet('IndA');
        User studentBUser = createStandardUserWithStudentPermSet('IndB');
        Etudiant__c studentA = createStudent(studentAUser, 'IndA', null);
        createStudent(studentBUser, 'IndB', null);

        List<Id> subjectIds = getSubjectIds();
        List<Integer> ranks = getRanks();

        Test.startTest();
        System.runAs(studentAUser) {
            List<Sujet_PFE__c> available =
                StudentSubjectPreferenceController.getAvailableSubjects();
            System.assertEquals(10, available.size());

            StudentSubjectPreferenceController.savePreferences(subjectIds, ranks);
            List<Preference_Sujet__c> savedA =
                StudentSubjectPreferenceController.getMyPreferences();
            System.assertEquals(10, savedA.size());
            System.assertEquals(studentA.Id, savedA[0].Etudiant__c);
            System.assertEquals(null, savedA[0].Groupe__c);

            // Update preferences with reversed priorities
            List<Integer> updatedRanks = new List<Integer>();
            for (Integer i = 10; i >= 1; i--) {
                updatedRanks.add(i);
            }
            StudentSubjectPreferenceController.savePreferences(subjectIds, updatedRanks);
            List<Preference_Sujet__c> afterUpdate =
                StudentSubjectPreferenceController.getMyPreferences();
            System.assertEquals(10, afterUpdate.size());
            System.assertEquals(subjectIds[9], afterUpdate[0].Sujet_PFE__c);
        }

        System.runAs(studentBUser) {
            List<Preference_Sujet__c> savedB =
                StudentSubjectPreferenceController.getMyPreferences();
            System.assertEquals(0, savedB.size(), 'Student B must not see Student A preferences');
        }
        Test.stopTest();
    }

    @IsTest
    static void testRejectDuplicatePrioritiesAndUnavailableSubjects() {
        User u = createStudentUser('D');
        createStudent(u, 'D', null);

        List<Id> ids = getSubjectIds();
        Sujet_PFE__c archived = [
            SELECT Id
            FROM Sujet_PFE__c
            WHERE Statut__c = 'Archivé'
            LIMIT 1
        ];

        System.runAs(u) {
            List<Integer> dupRanks = getRanks();
            dupRanks[9] = 1;

            Boolean dupDenied = false;
            try {
                StudentSubjectPreferenceController.savePreferences(ids, dupRanks);
            } catch (AuraHandledException e) {
                dupDenied = true;
            }
            System.assert(dupDenied, 'Duplicate priorities must be rejected');

            List<Integer> outOfRangeRanks = getRanks();
            outOfRangeRanks[9] = 11;

            Boolean rangeDenied = false;
            try {
                StudentSubjectPreferenceController.savePreferences(ids, outOfRangeRanks);
            } catch (AuraHandledException e) {
                rangeDenied = true;
            }
            System.assert(rangeDenied, 'Out-of-range priorities must be rejected');

            List<Id> withArchived = new List<Id>(ids);
            withArchived[9] = archived.Id;

            Boolean unavailableDenied = false;
            try {
                StudentSubjectPreferenceController.savePreferences(withArchived, getRanks());
            } catch (AuraHandledException e) {
                unavailableDenied = true;
            }
            System.assert(unavailableDenied, 'Unavailable subjects must be rejected');
        }
    }

    @IsTest
    static void testMissingStudentRecordThrows() {
        User noStudentUser = createStudentUser('NS');
        System.runAs(noStudentUser) {
            Boolean threw = false;
            try {
                StudentSubjectPreferenceController.getMyPreferences();
            } catch (AuraHandledException e) {
                threw = true;
            }
            System.assert(threw, 'User without Etudiant__c must be rejected');
        }
    }

    @IsTest
    static void testRemoveIndividualPreferenceAndCrossStudentIsolation() {
        User studentAUser = createStandardUserWithStudentPermSet('RemA');
        User studentBUser = createStandardUserWithStudentPermSet('RemB');
        createStudent(studentAUser, 'RemA', null);
        createStudent(studentBUser, 'RemB', null);

        List<Id> subjectIds = getSubjectIds();
        List<Integer> ranks = getRanks();
        Id targetPrefId;

        Test.startTest();
        System.runAs(studentAUser) {
            StudentSubjectPreferenceController.savePreferences(subjectIds, ranks);
            List<Preference_Sujet__c> savedA =
                StudentSubjectPreferenceController.getMyPreferences();
            System.assertEquals(10, savedA.size());
            targetPrefId = savedA[0].Id;
        }

        System.runAs(studentBUser) {
            Boolean crossDeleteDenied = false;
            try {
                StudentSubjectPreferenceController.removePreference(targetPrefId);
            } catch (AuraHandledException e) {
                crossDeleteDenied = true;
            }
            System.assert(
                crossDeleteDenied,
                'Student B must not be able to delete Student A preference'
            );
        }

        System.runAs(studentAUser) {
            StudentSubjectPreferenceController.removePreference(targetPrefId);
            List<Preference_Sujet__c> remaining =
                StudentSubjectPreferenceController.getMyPreferences();
            System.assertEquals(9, remaining.size(), 'One saved preference should be removed');
        }
        Test.stopTest();
    }
}