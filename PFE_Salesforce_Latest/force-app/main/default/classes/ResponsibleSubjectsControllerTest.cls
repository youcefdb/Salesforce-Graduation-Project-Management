@IsTest
private class ResponsibleSubjectsControllerTest {
    private static String resolvePicklistValueByPrefix(Schema.SObjectField fieldRef, String prefix) {
        List<Schema.PicklistEntry> entries = fieldRef.getDescribe().getPicklistValues();
        String firstActive = null;
        String target = normalizeForMatch(prefix);
        for (Schema.PicklistEntry entry : entries) {
            if (!entry.isActive()) {
                continue;
            }
            if (firstActive == null) {
                firstActive = entry.getValue();
            }
            if (normalizeForMatch(entry.getValue()).startsWith(target) ||
                normalizeForMatch(entry.getLabel()).startsWith(target)) {
                return entry.getValue();
            }
        }
        return firstActive;
    }

    private static String normalizeForMatch(String input) {
        if (input == null) {
            return '';
        }
        return input.trim()
            .toLowerCase()
            .replace('é', 'e')
            .replace('è', 'e')
            .replace('ê', 'e')
            .replace('à', 'a');
    }

    private static User createUser(String suffix) {
        String token = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Test',
            LastName = 'RespSubj' + suffix,
            Email = 'resp.subj.' + token + '@university.edu',
            Username = 'resp.subj.' + token + '@university.edu.test',
            Alias = ('rs' + suffix).left(8),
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
    static void testResponsibleOwnershipAndCrossUserIsolation() {
        User lmdUser = createUser('LMD1');
        User ingUser = createUser('ING1');
        User teacherOnlyUser = createUser('TCH1');

        Academic_Year__c ay = new Academic_Year__c(
            Name = '2026-2027',
            Start_Date__c = Date.newInstance(2026, 9, 1),
            End_Date__c = Date.newInstance(2027, 6, 30),
            Status__c = 'Active'
        );
        insert ay;

        Enseignant__c lmdTeacher = new Enseignant__c(
            Nom__c = 'Tadlaoui',
            Prenom__c = 'Mohamed',
            Matricule__c = 'TCH-9101',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-5),
            Utilisateur_Salesforce__c = lmdUser.Id
        );
        Enseignant__c ingTeacher = new Enseignant__c(
            Nom__c = 'Bey',
            Prenom__c = 'Meriem',
            Matricule__c = 'TCH-9102',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-4),
            Utilisateur_Salesforce__c = ingUser.Id
        );
        Enseignant__c regularTeacher = new Enseignant__c(
            Nom__c = 'Khelifi',
            Prenom__c = 'Walid',
            Matricule__c = 'TCH-9103',
            Grade__c = 'MCB',
            Date_Recrutement__c = Date.today().addYears(-2),
            Utilisateur_Salesforce__c = teacherOnlyUser.Id
        );
        insert new List<Enseignant__c>{ lmdTeacher, ingTeacher, regularTeacher };

        insert new List<Responsable_c__c>{
            new Responsable_c__c(
                Name = 'Resp LMD',
                User__c = lmdUser.Id,
                Academic_Year__c = ay.Id,
                Type_responsable__c = 'LMD'
            ),
            new Responsable_c__c(
                Name = 'Resp ING',
                User__c = ingUser.Id,
                Academic_Year__c = ay.Id,
                Type_responsable__c = 'INGENIEUR'
            )
        };

        Etudiant__c masterStudent = new Etudiant__c(
            Prenom__c = 'Sara',
            Nom__c = 'Boudiaf',
            Email__c = 'sara.boudiaf@university.edu',
            Matricule__c = 'ETU-9101',
            Type_Etudiant__c = 'Master',
            Moyenne_M1__c = 14.5,
            Specialite__c = 'Software Engineering'
        );
        Etudiant__c ingStudent = new Etudiant__c(
            Prenom__c = 'Yacine',
            Nom__c = 'Mansouri',
            Email__c = 'yacine.mansouri@university.edu',
            Matricule__c = 'ETU-9102',
            Type_Etudiant__c = 'Ingenieur',
            Moyenne_3eme_Annee__c = 15.0,
            Moyenne_4eme_Annee__c = 15.5,
            Specialite__c = 'Artificial Intelligence'
        );
        insert new List<Etudiant__c>{ masterStudent, ingStudent };

        Sujet_PFE__c lmdOwnedSubject = new Sujet_PFE__c(
            Name = 'LMD Owned Subject',
            Description__c = 'Owned by LMD Responsible',
            Objectifs_du_sujet__c = 'Build cloud platform',
            Technologies_utilisees__c = 'Apex, LWC',
            Specialite__c = 'GL',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = lmdTeacher.Id
        );
        Sujet_PFE__c lmdMasterSubject = new Sujet_PFE__c(
            Name = 'LMD Master Subject',
            Description__c = 'Master student subject owned by LMD Resp',
            Objectifs_du_sujet__c = 'Research ML',
            Technologies_utilisees__c = 'Python',
            Specialite__c = 'IA',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = lmdTeacher.Id,
            Etudiant_proposant__c = masterStudent.Id,
            Validation_Encadrant__c = 'Approuvé'
        );
        Sujet_PFE__c teacherOwnedSubject = new Sujet_PFE__c(
            Name = 'Teacher Owned Subject',
            Description__c = 'Owned by regular Teacher',
            Objectifs_du_sujet__c = 'Teacher goal',
            Specialite__c = 'GL',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = regularTeacher.Id
        );
        Sujet_PFE__c teacherArchivedSubject = new Sujet_PFE__c(
            Name = 'Teacher Archived Subject',
            Description__c = 'Archived by regular Teacher',
            Objectifs_du_sujet__c = 'Hidden from others',
            Specialite__c = 'GL',
            Statut__c = 'Archivé',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = regularTeacher.Id
        );
        Sujet_PFE__c teacherRejectedSubject = new Sujet_PFE__c(
            Name = 'Teacher Rejected Subject',
            Description__c = 'Rejected subject owned by regular Teacher',
            Objectifs_du_sujet__c = 'Excluded from active Subject Management',
            Specialite__c = 'GL',
            Statut__c = 'Refusé',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = regularTeacher.Id
        );
        Sujet_PFE__c ingActiveInScopeSubject = new Sujet_PFE__c(
            Name = 'Ingenieur Resp Active Subject',
            Description__c = 'Active teacher-proposed subject owned by Resp B',
            Objectifs_du_sujet__c = 'Visible in active list',
            Specialite__c = 'GL',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = ingTeacher.Id
        );
        Sujet_PFE__c ingArchivedSubject = new Sujet_PFE__c(
            Name = 'Ingenieur Resp Archived Subject',
            Description__c = 'Archived by Resp B',
            Objectifs_du_sujet__c = 'Hidden from Resp A',
            Specialite__c = 'GL',
            Statut__c = 'Archivé',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = ingTeacher.Id
        );
        Sujet_PFE__c ingOwnedSubject = new Sujet_PFE__c(
            Name = 'Ingenieur Owned Subject',
            Description__c = 'Owned by Ingenieur Responsible',
            Objectifs_du_sujet__c = 'Build embedded system',
            Technologies_utilisees__c = 'C++, RTOS',
            Specialite__c = 'Artificial Intelligence',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = ingTeacher.Id,
            Etudiant_proposant__c = ingStudent.Id,
            Validation_Encadrant__c = 'Approuvé'
        );
        Sujet_PFE__c assignedSubject = new Sujet_PFE__c(
            Name = 'Assigned Master Subject',
            Description__c = 'Already assigned',
            Objectifs_du_sujet__c = 'Active project',
            Specialite__c = 'GL',
            Statut__c = 'Affecté',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = lmdTeacher.Id,
            Etudiant_proposant__c = masterStudent.Id
        );
        insert new List<Sujet_PFE__c>{
            lmdOwnedSubject,
            lmdMasterSubject,
            teacherOwnedSubject,
            teacherArchivedSubject,
            teacherRejectedSubject,
            ingActiveInScopeSubject,
            ingArchivedSubject,
            ingOwnedSubject,
            assignedSubject
        };

        Test.startTest();
        System.runAs(lmdUser) {
            ResponsibleSubjectsController.SubjectsPageDTO lmdPage =
                ResponsibleSubjectsController.getSubjects('', '', '');
            System.assertEquals('LMD', lmdPage.responsibleType);
            System.assertEquals(5, lmdPage.totalCount);
            System.assertEquals(4, lmdPage.availableCount);
            System.assertEquals(0, lmdPage.archivedCount);

            Map<Id, ResponsibleSubjectsController.SubjectItem> itemById =
                new Map<Id, ResponsibleSubjectsController.SubjectItem>();
            for (ResponsibleSubjectsController.SubjectItem item : lmdPage.subjects) {
                itemById.put(item.id, item);
            }
            System.assert(itemById.containsKey(lmdOwnedSubject.Id));
            System.assert(itemById.containsKey(lmdMasterSubject.Id));
            System.assert(itemById.containsKey(assignedSubject.Id));
            System.assert(itemById.containsKey(teacherOwnedSubject.Id), 'Active Teacher B subject must be visible');
            System.assert(itemById.containsKey(ingActiveInScopeSubject.Id), 'Active Resp B subject in scope must be visible');
            System.assert(!itemById.containsKey(ingOwnedSubject.Id), 'Out-of-track Ingenieur subject must not be visible');
            System.assert(!itemById.containsKey(teacherArchivedSubject.Id), 'Teacher B archive must not be visible');
            System.assert(!itemById.containsKey(teacherRejectedSubject.Id), 'Teacher B rejected subject must not be visible');
            System.assert(!itemById.containsKey(ingArchivedSubject.Id), 'Resp B archive must not be visible');

            // Action flags: teacher-originated owned subject is editable; student-originated & foreign subjects are not
            System.assertEquals(false, itemById.get(lmdOwnedSubject.Id).isStudentOriginated);
            System.assertEquals(true, itemById.get(lmdOwnedSubject.Id).canEdit);
            System.assertEquals(true, itemById.get(lmdMasterSubject.Id).isStudentOriginated);
            System.assertEquals(false, itemById.get(lmdMasterSubject.Id).canEdit);
            System.assertEquals(true, itemById.get(assignedSubject.Id).isStudentOriginated);
            System.assertEquals(false, itemById.get(assignedSubject.Id).canEdit);
            System.assertEquals(false, itemById.get(teacherOwnedSubject.Id).canEdit);
            System.assertEquals(false, itemById.get(teacherOwnedSubject.Id).canArchive);
            System.assertEquals(false, itemById.get(teacherOwnedSubject.Id).canRestore);
            System.assertEquals(false, itemById.get(teacherOwnedSubject.Id).canDelete);
            System.assertEquals(false, itemById.get(ingActiveInScopeSubject.Id).canEdit);
            System.assertEquals(false, itemById.get(ingActiveInScopeSubject.Id).canDelete);

            // Direct edit of confirmed student-originated subject must be rejected
            Boolean studentEditBlocked = false;
            try {
                ResponsibleSubjectsController.updateSubject(
                    lmdMasterSubject.Id,
                    'Illegal Student Subject Edit',
                    'Updated desc',
                    'Updated objectives',
                    'Python, PyTorch',
                    'IA'
                );
            } catch (AuraHandledException e) {
                studentEditBlocked = true;
            }
            System.assert(studentEditBlocked, 'Direct edit of student-originated subject must be blocked');
            Sujet_PFE__c unchangedMaster = [SELECT Name FROM Sujet_PFE__c WHERE Id = :lmdMasterSubject.Id];
            System.assertEquals('LMD Master Subject', unchangedMaster.Name);

            // Edit own teacher-originated subject remains allowed
            ResponsibleSubjectsController.SubjectItem updated =
                ResponsibleSubjectsController.updateSubject(
                    lmdOwnedSubject.Id,
                    'LMD Owned Subject Updated',
                    'Updated desc',
                    'Updated objectives',
                    'Apex, LWC',
                    'GL'
                );
            System.assertEquals('LMD Owned Subject Updated', updated.title);
            System.assertEquals(true, updated.canEdit);
            System.assertEquals(false, updated.isStudentOriginated);

            // Archive own subject -> visible in LMD archive only
            ResponsibleSubjectsController.archiveSubject(lmdMasterSubject.Id);
            ResponsibleSubjectsController.SubjectsPageDTO afterArchive =
                ResponsibleSubjectsController.getSubjects('', 'Archivé', '');
            System.assertEquals(1, afterArchive.archivedCount);
            System.assertEquals(1, afterArchive.subjects.size());
            System.assertEquals(lmdMasterSubject.Id, afterArchive.subjects[0].id);

            // Cannot manage Teacher-owned or Responsible B-owned subjects (even when visible!)
            for (Id foreignId : new List<Id>{ teacherOwnedSubject.Id, ingActiveInScopeSubject.Id, ingArchivedSubject.Id, ingOwnedSubject.Id }) {
                Boolean uDenied = false;
                try { ResponsibleSubjectsController.updateSubject(foreignId, 'Hack', 'd', 'o', 't', 'GL'); }
                catch (AuraHandledException e) { uDenied = true; }
                System.assert(uDenied);

                Boolean aDenied = false;
                try { ResponsibleSubjectsController.archiveSubject(foreignId); }
                catch (AuraHandledException e) { aDenied = true; }
                System.assert(aDenied);

                Boolean rDenied = false;
                try { ResponsibleSubjectsController.restoreSubject(foreignId); }
                catch (AuraHandledException e) { rDenied = true; }
                System.assert(rDenied);

                Boolean dDenied = false;
                try { ResponsibleSubjectsController.deleteSubject(foreignId); }
                catch (AuraHandledException e) { dDenied = true; }
                System.assert(dDenied);
            }
        }

        // Cross-user archive isolation while lmdMasterSubject is archived
        System.runAs(ingUser) {
            ResponsibleSubjectsController.SubjectsPageDTO ingArchive =
                ResponsibleSubjectsController.getSubjects('', 'Archivé', '');
            System.assertEquals(1, ingArchive.subjects.size(), 'Resp B must see only Resp B archive');
            System.assertEquals(ingArchivedSubject.Id, ingArchive.subjects[0].id);

            ResponsibleSubjectsController.SubjectsPageDTO ingPage =
                ResponsibleSubjectsController.getSubjects('', '', '');
            System.assertEquals('INGENIEUR', ingPage.responsibleType);
            Map<Id, ResponsibleSubjectsController.SubjectItem> ingMap =
                new Map<Id, ResponsibleSubjectsController.SubjectItem>();
            for (ResponsibleSubjectsController.SubjectItem it : ingPage.subjects) {
                ingMap.put(it.id, it);
            }
            System.assert(ingMap.containsKey(ingOwnedSubject.Id));
            System.assert(ingMap.containsKey(ingActiveInScopeSubject.Id));
            System.assert(!ingMap.containsKey(lmdMasterSubject.Id), 'Resp A archive must not appear for Resp B');
        }
        System.runAs(teacherOnlyUser) {
            List<Sujet_PFE__c> tArch = MyPFESubjectsController.getArchivedSubjects();
            System.assertEquals(1, tArch.size());
            System.assertEquals(teacherArchivedSubject.Id, tArch[0].Id);
            Boolean denied = false;
            try {
                ResponsibleSubjectsController.getSubjects('', '', '');
            } catch (AuraHandledException e) {
                denied = true;
            }
            System.assert(denied, 'Non-responsible teacher must be denied');
        }

        // Restore and delete own subject
        System.runAs(lmdUser) {
            ResponsibleSubjectsController.restoreSubject(lmdMasterSubject.Id);
            Sujet_PFE__c restored = [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :lmdMasterSubject.Id];
            System.assertEquals('Disponible', restored.Statut__c);

            Boolean archiveBlocked = false;
            try { ResponsibleSubjectsController.archiveSubject(assignedSubject.Id); }
            catch (AuraHandledException e) { archiveBlocked = true; }
            System.assert(archiveBlocked);

            Boolean deleteBlocked = false;
            try { ResponsibleSubjectsController.deleteSubject(assignedSubject.Id); }
            catch (AuraHandledException e) { deleteBlocked = true; }
            System.assert(deleteBlocked);

            ResponsibleSubjectsController.deleteSubject(lmdMasterSubject.Id);
            System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Id = :lmdMasterSubject.Id]);
        }
        Test.stopTest();
    }

    @IsTest
    static void testValidationEdgeCasesAndDependencies() {
        User lmdUser = createUser('EDG1');

        Academic_Year__c ay = new Academic_Year__c(
            Name = '2026-2027',
            Start_Date__c = Date.newInstance(2026, 9, 1),
            End_Date__c = Date.newInstance(2027, 6, 30),
            Status__c = 'Active'
        );
        insert ay;

        Enseignant__c teacher = new Enseignant__c(
            Nom__c = 'Edge',
            Prenom__c = 'Resp',
            Matricule__c = 'TCH-9201',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-5),
            Utilisateur_Salesforce__c = lmdUser.Id
        );
        insert teacher;

        insert new Responsable_c__c(
            Name = 'Resp Edge',
            User__c = lmdUser.Id,
            Academic_Year__c = ay.Id,
            Type_responsable__c = 'LMD'
        );

        Sp_cialit__c spec = new Sp_cialit__c(Name = 'GL');
        insert spec;

        Etudiant__c stu = new Etudiant__c(
            Prenom__c = 'Ali',
            Nom__c = 'Karim',
            Email__c = 'ali.karim@university.edu',
            Matricule__c = 'ETU-9201',
            Type_Etudiant__c = 'Master',
            Moyenne_M1__c = 14.0,
            Specialite__c = 'Software Engineering'
        );
        insert stu;

        proposition_sujet__c prop = new proposition_sujet__c(
            Name = 'Linked Proposal',
            Description__c = 'Proposal desc',
            Specialite__c = spec.Id,
            Enseignant__c = teacher.Id,
            Encadrant_Souhaite__c = teacher.Id,
            Etudiant_Propose__c = stu.Id,
            Type_Sujets__c = 'classique',
            Type_Sujet__c = 'Accepté',
            Decision_Enseignant__c = 'Acceptée',
            Date_Proposition__c = Date.today(),
            Decision_Responsable__c = 'Acceptée'
        );
        insert prop;

        Groupe_PFE__c grp = new Groupe_PFE__c(
            Name = 'GRP-9201',
            Sujet__c = prop.Id,
            Chef_equipe__c = stu.Id
        );
        insert grp;

        String refusedDecision = resolvePicklistValueByPrefix(
            Sujet_PFE__c.D_cision_responsable__c,
            'Refus'
        );
        Sujet_PFE__c archivedRejected = new Sujet_PFE__c(
            Name = 'Archived Rejected',
            Description__c = 'Rejected',
            Objectifs_du_sujet__c = 'None',
            Statut__c = 'Archivé',
            D_cision_responsable__c = refusedDecision,
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher.Id
        );
        Sujet_PFE__c reservedSubject = new Sujet_PFE__c(
            Name = 'Reserved Subject',
            Description__c = 'Reserved',
            Objectifs_du_sujet__c = 'Goal',
            Statut__c = 'Réservé',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher.Id
        );
        Sujet_PFE__c linkedSubject = new Sujet_PFE__c(
            Name = 'Linked Subject',
            Description__c = 'Has group dependency',
            Objectifs_du_sujet__c = 'Goal',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = teacher.Id,
            Etudiant_proposant__c = stu.Id,
            Validation_Encadrant__c = 'Approuvé'
        );
        Boolean hasPropLookup = Schema.SObjectType.Sujet_PFE__c.fields.getMap().containsKey('Proposition_Sujet__c');
        if (hasPropLookup) {
            linkedSubject.put('Proposition_Sujet__c', prop.Id);
        }
        Database.insert(
            new List<Sujet_PFE__c>{ archivedRejected, reservedSubject, linkedSubject },
            AccessLevel.SYSTEM_MODE
        );

        Test.startTest();
        System.runAs(lmdUser) {
            // ACTIVE filter excludes Archivé
            ResponsibleSubjectsController.SubjectsPageDTO activeOnly =
                ResponsibleSubjectsController.getSubjects('', 'ACTIVE', String.valueOf(teacher.Id));
            System.assertEquals(2, activeOnly.subjects.size());

            // Approved Catalogue also excludes Archivé
            ResponsiblePortalController.ProposalsPageDTO catalogueDto =
                ResponsiblePortalController.getProposalsAndCatalogue();
            for (ResponsiblePortalController.CatalogueSubjectItem catItem : catalogueDto.catalogueSubjects) {
                System.assertNotEquals('Archivé', catItem.status, 'Archived subjects must not appear in catalogue');
            }

            // Validation edge cases
            Boolean blankTitleBlocked = false;
            try { ResponsibleSubjectsController.updateSubject(reservedSubject.Id, '   ', 'd', 'o', 't', 'GL'); }
            catch (AuraHandledException e) { blankTitleBlocked = true; }
            System.assert(blankTitleBlocked);

            Boolean longTitleBlocked = false;
            try { ResponsibleSubjectsController.updateSubject(reservedSubject.Id, 'A'.repeat(81), 'd', 'o', 't', 'GL'); }
            catch (AuraHandledException e) { longTitleBlocked = true; }
            System.assert(longTitleBlocked);

            Boolean studentLinkedEditBlocked = false;
            try { ResponsibleSubjectsController.updateSubject(linkedSubject.Id, 'Blocked Rename', 'd', 'o', 't', 'GL'); }
            catch (AuraHandledException e) { studentLinkedEditBlocked = true; }
            System.assert(studentLinkedEditBlocked, 'Confirmed student-originated subject linked to proposal must not be editable');

            Boolean nullIdBlocked = false;
            try { ResponsibleSubjectsController.archiveSubject(null); }
            catch (AuraHandledException e) { nullIdBlocked = true; }
            System.assert(nullIdBlocked);

            Boolean editArchivedBlocked = false;
            try { ResponsibleSubjectsController.updateSubject(archivedRejected.Id, 'New Title', 'd', 'o', 't', 'GL'); }
            catch (AuraHandledException e) { editArchivedBlocked = true; }
            System.assert(editArchivedBlocked);

            Boolean doubleArchiveBlocked = false;
            try { ResponsibleSubjectsController.archiveSubject(archivedRejected.Id); }
            catch (AuraHandledException e) { doubleArchiveBlocked = true; }
            System.assert(doubleArchiveBlocked);

            Boolean restoreActiveBlocked = false;
            try { ResponsibleSubjectsController.restoreSubject(linkedSubject.Id); }
            catch (AuraHandledException e) { restoreActiveBlocked = true; }
            System.assert(restoreActiveBlocked);

            Boolean restoreRejectedBlocked = false;
            try { ResponsibleSubjectsController.restoreSubject(archivedRejected.Id); }
            catch (AuraHandledException e) { restoreRejectedBlocked = true; }
            System.assert(restoreRejectedBlocked);

            Boolean archiveReservedBlocked = false;
            try { ResponsibleSubjectsController.archiveSubject(reservedSubject.Id); }
            catch (AuraHandledException e) { archiveReservedBlocked = true; }
            System.assert(archiveReservedBlocked);

            Boolean deleteReservedBlocked = false;
            try { ResponsibleSubjectsController.deleteSubject(reservedSubject.Id); }
            catch (AuraHandledException e) { deleteReservedBlocked = true; }
            System.assert(deleteReservedBlocked);

            if (hasPropLookup) {
                Boolean deleteDepBlocked = false;
                try { ResponsibleSubjectsController.deleteSubject(linkedSubject.Id); }
                catch (AuraHandledException e) { deleteDepBlocked = true; }
                System.assert(deleteDepBlocked);
            }
        }
        Test.stopTest();
    }
}