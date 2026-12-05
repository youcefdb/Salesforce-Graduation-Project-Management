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
    static void testLmdAndIngenieurTrackIsolationAndCrud() {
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
            Specialite__c = 'GL'
        );
        Etudiant__c ingStudent = new Etudiant__c(
            Prenom__c = 'Yacine',
            Nom__c = 'Mansouri',
            Email__c = 'yacine.mansouri@university.edu',
            Matricule__c = 'ETU-9102',
            Type_Etudiant__c = 'Ingenieur',
            Moyenne_3eme_Annee__c = 15.0,
            Moyenne_4eme_Annee__c = 15.5,
            Specialite__c = 'IA'
        );
        insert new List<Etudiant__c>{ masterStudent, ingStudent };

        Sujet_PFE__c teacherSubject = new Sujet_PFE__c(
            Name = 'Cloud PFE Platform',
            Description__c = 'Teacher proposed subject',
            Objectifs_du_sujet__c = 'Build cloud platform',
            Technologies_utilisees__c = 'Apex, LWC',
            Specialite__c = 'GL',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Enseignant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = regularTeacher.Id
        );
        Sujet_PFE__c masterSubject = new Sujet_PFE__c(
            Name = 'LMD Master Subject',
            Description__c = 'Master student subject',
            Objectifs_du_sujet__c = 'Research ML',
            Technologies_utilisees__c = 'Python',
            Specialite__c = 'IA',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = regularTeacher.Id,
            Etudiant_proposant__c = masterStudent.Id
        );
        Sujet_PFE__c ingSubject = new Sujet_PFE__c(
            Name = 'Ingenieur Subject',
            Description__c = 'Ingenieur student subject',
            Objectifs_du_sujet__c = 'Build embedded system',
            Technologies_utilisees__c = 'C++, RTOS',
            Specialite__c = 'IoT',
            Statut__c = 'Disponible',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = regularTeacher.Id,
            Etudiant_proposant__c = ingStudent.Id
        );
        Sujet_PFE__c assignedSubject = new Sujet_PFE__c(
            Name = 'Assigned Master Subject',
            Description__c = 'Already assigned',
            Objectifs_du_sujet__c = 'Active project',
            Specialite__c = 'GL',
            Statut__c = 'Affecté',
            Type_de_proposition__c = 'Étudiant',
            Date_de_proposition__c = Date.today(),
            Encadrant__c = regularTeacher.Id,
            Etudiant_proposant__c = masterStudent.Id
        );
        insert new List<Sujet_PFE__c>{ teacherSubject, masterSubject, ingSubject, assignedSubject };

        Test.startTest();
        System.runAs(lmdUser) {
            ResponsibleSubjectsController.SubjectsPageDTO lmdPage =
                ResponsibleSubjectsController.getSubjects('', '', '');
            System.assertEquals('LMD', lmdPage.responsibleType);
            System.assertEquals(3, lmdPage.totalCount);
            System.assertEquals(2, lmdPage.availableCount);
            System.assertEquals(0, lmdPage.archivedCount);

            Set<Id> visibleIds = new Set<Id>();
            for (ResponsibleSubjectsController.SubjectItem item : lmdPage.subjects) {
                visibleIds.add(item.id);
            }
            System.assert(visibleIds.contains(teacherSubject.Id));
            System.assert(visibleIds.contains(masterSubject.Id));
            System.assert(visibleIds.contains(assignedSubject.Id));
            System.assert(!visibleIds.contains(ingSubject.Id));

            // Edit authorized subject
            ResponsibleSubjectsController.SubjectItem updated =
                ResponsibleSubjectsController.updateSubject(
                    masterSubject.Id,
                    'LMD Master Subject Updated',
                    'Updated desc',
                    'Updated objectives',
                    'Python, PyTorch',
                    'IA'
                );
            System.assertEquals('LMD Master Subject Updated', updated.title);

            // Archive and restore authorized subject
            ResponsibleSubjectsController.archiveSubject(masterSubject.Id);
            ResponsibleSubjectsController.SubjectsPageDTO afterArchive =
                ResponsibleSubjectsController.getSubjects('', 'Archivé', '');
            System.assertEquals(1, afterArchive.archivedCount);
            System.assertEquals(1, afterArchive.subjects.size());

            ResponsibleSubjectsController.restoreSubject(masterSubject.Id);
            Sujet_PFE__c restored = [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :masterSubject.Id];
            System.assertEquals('Disponible', restored.Statut__c);

            // Assigned subject cannot be archived or deleted
            Boolean archiveBlocked = false;
            try {
                ResponsibleSubjectsController.archiveSubject(assignedSubject.Id);
            } catch (AuraHandledException e) {
                archiveBlocked = true;
            }
            System.assert(archiveBlocked, 'Assigned subject should not be archivable');

            Boolean deleteBlocked = false;
            try {
                ResponsibleSubjectsController.deleteSubject(assignedSubject.Id);
            } catch (AuraHandledException e) {
                deleteBlocked = true;
            }
            System.assert(deleteBlocked, 'Assigned subject should not be deletable');

            // Cross-track modification must be blocked
            Boolean crossTrackBlocked = false;
            try {
                ResponsibleSubjectsController.archiveSubject(ingSubject.Id);
            } catch (AuraHandledException e) {
                crossTrackBlocked = true;
            }
            System.assert(crossTrackBlocked, 'LMD Responsible must not modify Ingenieur subject');

            // Delete unlinked subject succeeds
            ResponsibleSubjectsController.deleteSubject(masterSubject.Id);
            System.assertEquals(0, [SELECT COUNT() FROM Sujet_PFE__c WHERE Id = :masterSubject.Id]);
        }

        System.runAs(ingUser) {
            ResponsibleSubjectsController.SubjectsPageDTO ingPage =
                ResponsibleSubjectsController.getSubjects('Ingenieur', '', '');
            System.assertEquals('INGENIEUR', ingPage.responsibleType);
            System.assertEquals(1, ingPage.subjects.size());
            System.assertEquals(ingSubject.Id, ingPage.subjects[0].id);
        }

        System.runAs(teacherOnlyUser) {
            Boolean denied = false;
            try {
                ResponsibleSubjectsController.getSubjects('', '', '');
            } catch (AuraHandledException e) {
                denied = true;
            }
            System.assert(denied, 'Non-responsible teacher must be denied');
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
            Specialite__c = 'GL'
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
            Etudiant_proposant__c = stu.Id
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

            // Blank title rejected
            Boolean blankTitleBlocked = false;
            try {
                ResponsibleSubjectsController.updateSubject(linkedSubject.Id, '   ', 'd', 'o', 't', 'GL');
            } catch (AuraHandledException e) {
                blankTitleBlocked = true;
            }
            System.assert(blankTitleBlocked);

            // Title > 80 chars rejected
            Boolean longTitleBlocked = false;
            try {
                ResponsibleSubjectsController.updateSubject(linkedSubject.Id, 'A'.repeat(81), 'd', 'o', 't', 'GL');
            } catch (AuraHandledException e) {
                longTitleBlocked = true;
            }
            System.assert(longTitleBlocked);

            // Null subjectId rejected
            Boolean nullIdBlocked = false;
            try {
                ResponsibleSubjectsController.archiveSubject(null);
            } catch (AuraHandledException e) {
                nullIdBlocked = true;
            }
            System.assert(nullIdBlocked);

            // Already archived subject rejected
            Boolean doubleArchiveBlocked = false;
            try {
                ResponsibleSubjectsController.archiveSubject(archivedRejected.Id);
            } catch (AuraHandledException e) {
                doubleArchiveBlocked = true;
            }
            System.assert(doubleArchiveBlocked);

            // Restoring non-archived subject rejected
            Boolean restoreActiveBlocked = false;
            try {
                ResponsibleSubjectsController.restoreSubject(linkedSubject.Id);
            } catch (AuraHandledException e) {
                restoreActiveBlocked = true;
            }
            System.assert(restoreActiveBlocked);

            // Archived subject edit rejected
            Boolean editArchivedBlocked = false;
            try {
                ResponsibleSubjectsController.updateSubject(archivedRejected.Id, 'New Title', 'd', 'o', 't', 'GL');
            } catch (AuraHandledException e) {
                editArchivedBlocked = true;
            }
            System.assert(editArchivedBlocked);

            // Rejected archived subject restore rejected
            Boolean restoreRejectedBlocked = false;
            try {
                ResponsibleSubjectsController.restoreSubject(archivedRejected.Id);
            } catch (AuraHandledException e) {
                restoreRejectedBlocked = true;
            }
            System.assert(restoreRejectedBlocked);

            // Reserved subject archive rejected
            Boolean archiveReservedBlocked = false;
            try {
                ResponsibleSubjectsController.archiveSubject(reservedSubject.Id);
            } catch (AuraHandledException e) {
                archiveReservedBlocked = true;
            }
            System.assert(archiveReservedBlocked);

            // Reserved subject delete blocked
            Boolean deleteReservedBlocked = false;
            try {
                ResponsibleSubjectsController.deleteSubject(reservedSubject.Id);
            } catch (AuraHandledException e) {
                deleteReservedBlocked = true;
            }
            System.assert(deleteReservedBlocked);

            // Linked subject delete blocked by Groupe_PFE__c dependency when Proposition_Sujet__c exists
            if (hasPropLookup) {
                Boolean deleteDepBlocked = false;
                try {
                    ResponsibleSubjectsController.deleteSubject(linkedSubject.Id);
                } catch (AuraHandledException e) {
                    deleteDepBlocked = true;
                }
                System.assert(deleteDepBlocked);
            }
        }
        Test.stopTest();
    }
}
