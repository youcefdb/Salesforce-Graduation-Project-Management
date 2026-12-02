@IsTest
private class ResponsiblePortalControllerTest {
    private static User createUser(String suffix) {
        String token = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Test',
            LastName = 'Resp' + suffix,
            Email = 'resp.' + token + '@university.edu',
            Username = 'resp.' + token + '@university.edu.test',
            Alias = ('rp' + suffix).left(8),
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
    static void testDashboardAndDecisionWorkflow() {
        User respUser = createUser('A1');
        User teacherUser = createUser('T1');

        Academic_Year__c ay = new Academic_Year__c(
            Name = '2026-2027',
            Start_Date__c = Date.newInstance(2026, 9, 1),
            End_Date__c = Date.newInstance(2027, 6, 30),
            Status__c = 'Active'
        );
        insert ay;

        Enseignant__c respTeacher = new Enseignant__c(
            Nom__c = 'Bey',
            Prenom__c = 'Meriem',
            Matricule__c = 'TCH-8001',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-5),
            Utilisateur_Salesforce__c = respUser.Id
        );
        Enseignant__c proposer = new Enseignant__c(
            Nom__c = 'Amrani',
            Prenom__c = 'Karim',
            Matricule__c = 'TCH-8002',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-3),
            Utilisateur_Salesforce__c = teacherUser.Id
        );
        insert new List<Enseignant__c>{ respTeacher, proposer };

        insert new Responsable_c__c(
            Name = 'Meriem Bey - 2026-2027',
            User__c = respUser.Id,
            Academic_Year__c = ay.Id,
            Type_responsable__c = 'INGENIEUR'
        );

        Sp_cialit__c spec = new Sp_cialit__c(Name = 'IA & Data');
        insert spec;

        Etudiant__c etu = new Etudiant__c(
            Prenom__c = 'Yasmine',
            Nom__c = 'Haddad',
            Email__c = 'yasmine.haddad@university.edu',
            Matricule__c = 'ETU-8001',
            Type_Etudiant__c = 'Master',
            Moyenne_M1__c = 14.0
        );
        insert etu;

        proposition_sujet__c p1 = new proposition_sujet__c(
            Name = 'AI Subject 1',
            Description__c = 'Deep learning PFE',
            Technologies__c = 'Python, PyTorch',
            Specialite__c = spec.Id,
            Etudiant_Propose__c = etu.Id,
            Encadrant_Souhaite__c = proposer.Id,
            Decision_Enseignant__c = 'En attente',
            Type_Sujets__c = 'classique',
            Type_Sujet__c = 'En attente',
            Decision_Responsable__c = 'En attente',
            Nombre_Max_Etudiants__c = 2,
            Date_Proposition__c = Date.today()
        );
        proposition_sujet__c p2 = new proposition_sujet__c(
            Name = 'Cloud Subject 2',
            Description__c = 'Cloud native PFE',
            Technologies__c = 'Kubernetes',
            Specialite__c = spec.Id,
            Enseignant__c = proposer.Id,
            Etudiant_Propose__c = etu.Id,
            Encadrant_Souhaite__c = proposer.Id,
            Decision_Enseignant__c = 'En attente',
            Type_Sujets__c = 'classique',
            Type_Sujet__c = 'En attente',
            Decision_Responsable__c = 'En attente',
            Nombre_Max_Etudiants__c = 2,
            Date_Proposition__c = Date.today()
        );
        insert new List<proposition_sujet__c>{ p1, p2 };

        Test.startTest();
        ResponsiblePortalController.ResponsibleDashboardDTO dash;
        ResponsiblePortalController.ProposalsPageDTO pageDto;
        System.runAs(respUser) {
            dash = ResponsiblePortalController.getResponsibleDashboardData();
            ResponsiblePortalController.submitProposalDecision(p1.Id, 'Acceptée', 'Approved for catalogue.');
            ResponsiblePortalController.submitProposalDecision(p2.Id, 'Modification demandée', 'Clarify scope.');
            pageDto = ResponsiblePortalController.getProposalsAndCatalogue();
        }
        Test.stopTest();

        System.assertEquals(2, dash.pendingCount);
        System.assertEquals('Professeur', dash.academicGrade);
        System.assertEquals('INGENIEUR', dash.responsibleType);
        System.assertEquals(2, pageDto.proposals.size());
        proposition_sujet__c updatedP1 = [
            SELECT Decision_Responsable__c
            FROM proposition_sujet__c
            WHERE Id = :p1.Id
        ];
        System.assertEquals('Acceptée', updatedP1.Decision_Responsable__c);
    }

    @IsTest
    static void testUnauthorizedTeacherDenied() {
        User normalTeacher = createUser('T2');
        insert new Enseignant__c(
            Nom__c = 'Normal',
            Prenom__c = 'Teacher',
            Matricule__c = 'TCH-8099',
            Grade__c = 'MA',
            Date_Recrutement__c = Date.today().addYears(-2),
            Utilisateur_Salesforce__c = normalTeacher.Id
        );

        Boolean threw = false;
        System.runAs(normalTeacher) {
            try {
                ResponsiblePortalController.getResponsibleDashboardData();
            } catch (AuraHandledException ex) {
                threw = true;
            }
        }
        System.assertEquals(true, threw, 'Normal teacher must not access Responsible portal controller');
    }
}
