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
    static void testTeacherOwnershipAndArchiveIsolation() {
        User teacherAUser = createTeacherUser('A1');
        User teacherBUser = createTeacherUser('B2');
        User respUser = createTeacherUser('R3');

        Academic_Year__c ay = new Academic_Year__c(
            Name = '2026-2027',
            Start_Date__c = Date.newInstance(2026, 9, 1),
            End_Date__c = Date.newInstance(2027, 6, 30),
            Status__c = 'Active'
        );
        insert ay;

        Enseignant__c teacherA = new Enseignant__c(
            Nom__c = 'TeacherOne',
            Prenom__c = 'Alice',
            Matricule__c = 'TCH-7101',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-3),
            Utilisateur_Salesforce__c = teacherAUser.Id
        );
        Enseignant__c teacherB = new Enseignant__c(
            Nom__c = 'TeacherTwo',
            Prenom__c = 'Bob',
            Matricule__c = 'TCH-7102',
            Grade__c = 'MCB',
            Date_Recrutement__c = Date.today().addYears(-2),
            Utilisateur_Salesforce__c = teacherBUser.Id
        );
        Enseignant__c respTeacher = new Enseignant__c(
            Nom__c = 'RespOwner',
            Prenom__c = 'Nadia',
            Matricule__c = 'TCH-7103',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-6),
            Utilisateur_Salesforce__c = respUser.Id
        );
        insert new List<Enseignant__c>{ teacherA, teacherB, respTeacher };

        insert new Responsable_c__c(
            Name = 'Resp Nadia',
            User__c = respUser.Id,
            Academic_Year__c = ay.Id,
            Type_responsable__c = 'LMD'
        );

        Sujet_PFE__c subA = new Sujet_PFE__c(
            Name = 'Teacher A Subject',
            Description__c = 'Desc A',
            Objectifs_du_sujet__c = 'Obj A',
            Technologies_utilisees__c = 'Apex',
            Specialite__c = 'GL',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacherA.Id
        );
        Sujet_PFE__c subB = new Sujet_PFE__c(
            Name = 'Teacher B Subject',
            Description__c = 'Desc B',
            Objectifs_du_sujet__c = 'Obj B',
            Technologies_utilisees__c = 'LWC',
            Specialite__c = 'IA',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacherB.Id
        );
        Sujet_PFE__c subResp = new Sujet_PFE__c(
            Name = 'Responsible Archived Subject',
            Description__c = 'Resp Desc',
            Objectifs_du_sujet__c = 'Resp Obj',
            Statut__c = 'Archivé',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = respTeacher.Id
        );
        Sujet_PFE__c assignedSubj = new Sujet_PFE__c(
            Name = 'Assigned Subject',
            Description__c = 'Assigned',
            Objectifs_du_sujet__c = 'Obj',
            Statut__c = 'Affecté',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacherA.Id
        );
        Sujet_PFE__c reservedSubj = new Sujet_PFE__c(
            Name = 'Reserved Subject',
            Description__c = 'Reserved',
            Objectifs_du_sujet__c = 'Obj',
            Statut__c = 'Réservé',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacherA.Id
        );
        insert new List<Sujet_PFE__c>{ subA, subB, subResp, assignedSubj, reservedSubj };

        Test.startTest();
        System.runAs(teacherAUser) {
            // Active subjects: only Teacher A's non-archived subjects
            List<Sujet_PFE__c> activeA = MyPFESubjectsController.getMySubjects();
            System.assertEquals(3, activeA.size());
            System.assertEquals(0, MyPFESubjectsController.getArchivedSubjects().size());

            // Update own subject
            MyPFESubjectsController.updateMySubject(
                subA.Id,
                'Teacher A Subject Updated',
                'New Desc',
                'New Obj',
                'Apex, LWC'
            );
            Sujet_PFE__c updated = [SELECT Name FROM Sujet_PFE__c WHERE Id = :subA.Id];
            System.assertEquals('Teacher A Subject Updated', updated.Name);

            // Validation checks
            Boolean emptyTitleDenied = false;
            try {
                MyPFESubjectsController.updateMySubject(subA.Id, '  ', 'd', 'o', 't');
            } catch (AuraHandledException e) {
                emptyTitleDenied = true;
            }
            System.assert(emptyTitleDenied);

            Boolean longTitleDenied = false;
            try {
                MyPFESubjectsController.updateMySubject(subA.Id, 'A'.repeat(81), 'd', 'o', 't');
            } catch (AuraHandledException e) {
                longTitleDenied = true;
            }
            System.assert(longTitleDenied);

            // Cross-owner Teacher B and Responsible denial
            for (Id foreignId : new List<Id>{ subB.Id, subResp.Id }) {
                Boolean uDenied = false;
                try { MyPFESubjectsController.updateMySubject(foreignId, 'Hack', 'd', 'o', 't'); }
                catch (AuraHandledException e) { uDenied = true; }
                System.assert(uDenied);

                Boolean aDenied = false;
                try { MyPFESubjectsController.archiveMySubject(foreignId); }
                catch (AuraHandledException e) { aDenied = true; }
                System.assert(aDenied);

                Boolean rDenied = false;
                try { MyPFESubjectsController.unarchiveMySubject(foreignId); }
                catch (AuraHandledException e) { rDenied = true; }
                System.assert(rDenied);

                Boolean dDenied = false;
                try { MyPFESubjectsController.deleteMySubject(foreignId); }
                catch (AuraHandledException e) { dDenied = true; }
                System.assert(dDenied);
            }

            // Cannot archive or delete assigned or reserved subject
            for (Id lockedId : new List<Id>{ assignedSubj.Id, reservedSubj.Id }) {
                Boolean archiveLockedDenied = false;
                try { MyPFESubjectsController.archiveMySubject(lockedId); }
                catch (AuraHandledException e) { archiveLockedDenied = true; }
                System.assert(archiveLockedDenied);

                Boolean deleteLockedDenied = false;
                try { MyPFESubjectsController.deleteMySubject(lockedId); }
                catch (AuraHandledException e) { deleteLockedDenied = true; }
                System.assert(deleteLockedDenied);
            }

            // Archive own subject -> visible only in Teacher A's archive
            MyPFESubjectsController.archiveMySubject(subA.Id);
            System.assertEquals(2, MyPFESubjectsController.getMySubjects().size());
            List<Sujet_PFE__c> archA = MyPFESubjectsController.getArchivedSubjects();
            System.assertEquals(1, archA.size());
            System.assertEquals(subA.Id, archA[0].Id);
        }

        // Cross-role archive isolation checks while subA is archived
        System.runAs(teacherBUser) {
            System.assertEquals(1, MyPFESubjectsController.getMySubjects().size());
            System.assertEquals(0, MyPFESubjectsController.getArchivedSubjects().size());
        }
        System.runAs(respUser) {
            ResponsibleSubjectsController.SubjectsPageDTO respArch =
                ResponsibleSubjectsController.getSubjects('', 'Archivé', '');
            System.assertEquals(1, respArch.subjects.size());
            System.assertEquals(subResp.Id, respArch.subjects[0].id);
        }

        // Teacher A restores and then deletes own subject
        System.runAs(teacherAUser) {
            MyPFESubjectsController.unarchiveMySubject(subA.Id);
            System.assertEquals(0, MyPFESubjectsController.getArchivedSubjects().size());
            System.assertEquals(3, MyPFESubjectsController.getMySubjects().size());

            MyPFESubjectsController.deleteMySubject(subA.Id);
            System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Id = :subA.Id]);
        }

        // User without Enseignant__c record gets empty lists and error on write
        User noTeacherUser = createTeacherUser('NT4');
        System.runAs(noTeacherUser) {
            System.assertEquals(0, MyPFESubjectsController.getMySubjects().size());
            System.assertEquals(0, MyPFESubjectsController.getArchivedSubjects().size());
            Boolean noTeacherDenied = false;
            try {
                MyPFESubjectsController.archiveMySubject(subB.Id);
            } catch (AuraHandledException e) {
                noTeacherDenied = true;
            }
            System.assert(noTeacherDenied);
        }
        Test.stopTest();
    }
}
