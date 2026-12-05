@IsTest
private class MyPFESubjectsControllerTest {
    private static User createTeacherUser(String suffix) {
        String token = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Test',
            LastName = 'Teacher' + suffix,
            Email = 'teacher.' + token + '@university.edu',
            Username = 'teacher.' + token + '@university.edu.test',
            Alias = ('tc' + suffix).left(8),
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
    static void testSubjectsForEachTeacherAndCrud() {
        User teacher1User = createTeacherUser('A1');
        User teacher2User = createTeacherUser('B2');

        Enseignant__c teacher1 = new Enseignant__c(
            Nom__c = 'TeacherOne',
            Prenom__c = 'Alice',
            Matricule__c = 'TCH-7101',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-3),
            Utilisateur_Salesforce__c = teacher1User.Id
        );
        Enseignant__c teacher2 = new Enseignant__c(
            Nom__c = 'TeacherTwo',
            Prenom__c = 'Bob',
            Matricule__c = 'TCH-7102',
            Grade__c = 'MCB',
            Date_Recrutement__c = Date.today().addYears(-2),
            Utilisateur_Salesforce__c = teacher2User.Id
        );
        insert new List<Enseignant__c>{ teacher1, teacher2 };

        Sujet_PFE__c s1 = new Sujet_PFE__c(
            Name = 'Teacher 1 Subject',
            Description__c = 'Desc 1',
            Objectifs_du_sujet__c = 'Obj 1',
            Technologies_utilisees__c = 'Apex',
            Specialite__c = 'GL',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher1.Id
        );
        Sujet_PFE__c s2 = new Sujet_PFE__c(
            Name = 'Teacher 2 Subject',
            Description__c = 'Desc 2',
            Objectifs_du_sujet__c = 'Obj 2',
            Technologies_utilisees__c = 'LWC',
            Specialite__c = 'IA',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher2.Id
        );
        Sujet_PFE__c archivedSubj = new Sujet_PFE__c(
            Name = 'Archived Subject',
            Description__c = 'Archived',
            Objectifs_du_sujet__c = 'Obj',
            Statut__c = 'Archivé',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher1.Id
        );
        Sujet_PFE__c assignedSubj = new Sujet_PFE__c(
            Name = 'Assigned Subject',
            Description__c = 'Assigned',
            Objectifs_du_sujet__c = 'Obj',
            Statut__c = 'Affecté',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher1.Id
        );
        insert new List<Sujet_PFE__c>{ s1, s2, archivedSubj, assignedSubj };

        Test.startTest();
        System.runAs(teacher1User) {
            // Excludes Archivé, includes only teacher1 subjects
            List<Sujet_PFE__c> mySubjects = MyPFESubjectsController.getMySubjects();
            System.assertEquals(2, mySubjects.size());

            // Update own subject
            MyPFESubjectsController.updateMySubject(
                s1.Id,
                'Teacher 1 Subject Updated',
                'New Desc',
                'New Obj',
                'Apex, LWC'
            );
            Sujet_PFE__c updated = [
                SELECT Name, Description__c
                FROM Sujet_PFE__c
                WHERE Id = :s1.Id
            ];
            System.assertEquals('Teacher 1 Subject Updated', updated.Name);

            // Empty title rejected
            Boolean emptyTitleDenied = false;
            try {
                MyPFESubjectsController.updateMySubject(s1.Id, '  ', 'd', 'o', 't');
            } catch (AuraHandledException e) {
                emptyTitleDenied = true;
            }
            System.assert(emptyTitleDenied);

            // Title > 80 chars rejected
            Boolean longTitleDenied = false;
            try {
                MyPFESubjectsController.updateMySubject(s1.Id, 'A'.repeat(81), 'd', 'o', 't');
            } catch (AuraHandledException e) {
                longTitleDenied = true;
            }
            System.assert(longTitleDenied);

            // Editing archived subject rejected
            Boolean archivedEditDenied = false;
            try {
                MyPFESubjectsController.updateMySubject(archivedSubj.Id, 'New', 'd', 'o', 't');
            } catch (AuraHandledException e) {
                archivedEditDenied = true;
            }
            System.assert(archivedEditDenied);

            // Null subjectId rejected
            Boolean nullIdDenied = false;
            try {
                MyPFESubjectsController.archiveMySubject(null);
            } catch (AuraHandledException e) {
                nullIdDenied = true;
            }
            System.assert(nullIdDenied);

            // Cannot update or delete another teacher's subject
            Boolean crossOwnerUpdateDenied = false;
            try {
                MyPFESubjectsController.updateMySubject(s2.Id, 'Hack', 'd', 'o', 't');
            } catch (AuraHandledException e) {
                crossOwnerUpdateDenied = true;
            }
            System.assert(crossOwnerUpdateDenied);

            Boolean crossOwnerDeleteDenied = false;
            try {
                MyPFESubjectsController.deleteMySubject(s2.Id);
            } catch (AuraHandledException e) {
                crossOwnerDeleteDenied = true;
            }
            System.assert(crossOwnerDeleteDenied);

            // Cannot archive or delete assigned subject
            Boolean archiveAssignedDenied = false;
            try {
                MyPFESubjectsController.archiveMySubject(assignedSubj.Id);
            } catch (AuraHandledException e) {
                archiveAssignedDenied = true;
            }
            System.assert(archiveAssignedDenied);

            Boolean deleteAssignedDenied = false;
            try {
                MyPFESubjectsController.deleteMySubject(assignedSubj.Id);
            } catch (AuraHandledException e) {
                deleteAssignedDenied = true;
            }
            System.assert(deleteAssignedDenied);

            // Archive own subject hides it from getMySubjects
            MyPFESubjectsController.archiveMySubject(s1.Id);
            System.assertEquals(1, MyPFESubjectsController.getMySubjects().size());

            // Delete own unlinked subject
            MyPFESubjectsController.deleteMySubject(s1.Id);
            System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Id = :s1.Id]);
        }
        System.runAs(teacher2User) {
            // Teacher 2 sees only their own 1 subject
            System.assertEquals(1, MyPFESubjectsController.getMySubjects().size());
        }

        // User without Enseignant__c record gets empty list and error on write
        User noTeacherUser = createTeacherUser('NT3');
        System.runAs(noTeacherUser) {
            System.assertEquals(0, MyPFESubjectsController.getMySubjects().size());
            Boolean noTeacherDenied = false;
            try {
                MyPFESubjectsController.archiveMySubject(s2.Id);
            } catch (AuraHandledException e) {
                noTeacherDenied = true;
            }
            System.assert(noTeacherDenied);
        }
        Test.stopTest();
    }
}
