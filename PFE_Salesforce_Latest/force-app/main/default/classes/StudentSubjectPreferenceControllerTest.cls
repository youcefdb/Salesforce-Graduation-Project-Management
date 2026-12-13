@IsTest(SeeAllData=true)
private class StudentSubjectPreferenceControllerTest {

    private class TestData {
        Id studentId;
        List<Id> subjectIds = new List<Id>();
    }

    private static String getFirstActiveProposalType() {
        for (Schema.PicklistEntry entry :
             Sujet_PFE__c.Type_de_proposition__c.getDescribe().getPicklistValues()) {
            if (entry.isActive()) {
                return entry.getValue();
            }
        }
        System.assert(false, 'Aucune valeur active pour Type_de_proposition__c.');
        return null;
    }

    private static TestData createTestData() {

        List<Enseignant__c> teachers = [
            SELECT Id
            FROM Enseignant__c
            LIMIT 1
        ];

        System.assert(
            !teachers.isEmpty(),
            'Aucun enseignant existant dans Salesforce.'
        );

        TestData data = new TestData();

        Etudiant__c student = new Etudiant__c(
            Nom__c = 'Test',
            Prenom__c = 'Etudiant',
            Email__c = 'test.preferences@example.com',
            Utilisateur_Salesforce__c = UserInfo.getUserId()
        );
        insert student;

        data.studentId = student.Id;

        String proposalType = getFirstActiveProposalType();

        List<Sujet_PFE__c> subjects = new List<Sujet_PFE__c>();

        for (Integer i = 1; i <= 10; i++) {
            Sujet_PFE__c subject = new Sujet_PFE__c(
                Encadrant__c = teachers[0].Id,
                Statut__c = 'Disponible',
                Date_de_proposition__c = Date.today(),
                Type_de_proposition__c = proposalType,
                Description__c = 'Description de test du sujet ' + i
            );

            if (!Sujet_PFE__c.Name.getDescribe().isAutoNumber()) {
                subject.Name = 'Sujet test ' + i;
            }

            subjects.add(subject);
        }

        insert subjects;

        for (Sujet_PFE__c subject : subjects) {
            data.subjectIds.add(subject.Id);
        }

        return data;
    }

    private static List<Integer> getRanks() {
        return new List<Integer>{1,2,3,4,5,6,7,8,9,10};
    }

    @IsTest
    static void testGetAvailableSubjectsAndPreferences() {

        TestData data = createTestData();

        Test.startTest();
        List<Sujet_PFE__c> subjects =
            StudentSubjectPreferenceController.getAvailableSubjects();

        List<Preference_Sujet__c> preferences =
            StudentSubjectPreferenceController.getMyPreferences();
        Test.stopTest();

        Set<Id> returnedSubjectIds = new Map<Id, Sujet_PFE__c>(subjects).keySet();

        System.assert(
            returnedSubjectIds.containsAll(data.subjectIds),
            'Les 10 sujets créés pour le test doivent être présents dans le catalogue.'
        );
        System.assertEquals(0, preferences.size());
    }

    @IsTest
    static void testSaveAndModifyPreferences() {

        TestData data = createTestData();
        List<Integer> ranks = getRanks();

        Test.startTest();

        List<Preference_Sujet__c> firstSave =
            StudentSubjectPreferenceController.savePreferences(
                data.subjectIds,
                ranks
            );

        System.assertEquals(10, firstSave.size());

        // Modifier le classement : le dernier sujet devient prioritaire.
        for (Integer i = 0; i < 10; i++) {
            ranks[i] = 10 - i;
        }

        List<Preference_Sujet__c> secondSave =
            StudentSubjectPreferenceController.savePreferences(
                data.subjectIds,
                ranks
            );

        Test.stopTest();

        System.assertEquals(10, secondSave.size());
        System.assertEquals(1, secondSave[0].Rang__c);
        System.assertEquals(data.subjectIds[9], secondSave[0].Sujet_PFE__c);

        List<Preference_Sujet__c> finalPreferences = [
            SELECT Id
            FROM Preference_Sujet__c
            WHERE Etudiant__c = :data.studentId
        ];

        System.assertEquals(10, finalPreferences.size());
    }

    @IsTest
    static void testRejectIncorrectNumberOfSubjects() {

        Boolean exceptionThrown = false;

        Test.startTest();
        try {
            StudentSubjectPreferenceController.savePreferences(
                new List<Id>(),
                new List<Integer>()
            );
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }

    @IsTest
    static void testRejectDuplicateRanks() {

        TestData data = createTestData();
        List<Integer> ranks = getRanks();

        ranks[9] = 9;

        Boolean exceptionThrown = false;

        Test.startTest();
        try {
            StudentSubjectPreferenceController.savePreferences(
                data.subjectIds,
                ranks
            );
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }

    @IsTest
    static void testRejectUnavailableSubject() {

        TestData data = createTestData();

        Sujet_PFE__c subject = [
            SELECT Id, Statut__c
            FROM Sujet_PFE__c
            WHERE Id = :data.subjectIds[0]
        ];

        subject.Statut__c = 'Réservé';
        update subject;

        Boolean exceptionThrown = false;

        Test.startTest();
        try {
            StudentSubjectPreferenceController.savePreferences(
                data.subjectIds,
                getRanks()
            );
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }
}