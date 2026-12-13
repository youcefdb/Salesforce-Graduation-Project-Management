@IsTest
private class StudentPortalControllerTest {
    @IsTest
    static void testStudentDashboardAndPfeData() {
        Etudiant__c student = new Etudiant__c(
            Prenom__c = 'Lina',
            Nom__c = 'Mansouri',
            Email__c = 'lina.mansouri@university.edu',
            Matricule__c = 'ETU-6001',
            Type_Etudiant__c = 'Ingenieur',
            Moyenne_3eme_Annee__c = 15.0,
            Moyenne_4eme_Annee__c = 15.5,
            Utilisateur_Salesforce__c = UserInfo.getUserId()
        );
        insert student;

        Enseignant__c ens = new Enseignant__c(
            Nom__c = 'Supervisor',
            Prenom__c = 'Karim',
            Matricule__c = 'TCH-6001',
            Grade__c = 'MCA',
            Date_Recrutement__c = Date.today().addYears(-4)
        );
        Enseignant__c ens2 = new Enseignant__c(
            Nom__c = 'Responsible',
            Prenom__c = 'Nadia',
            Matricule__c = 'TCH-6002',
            Grade__c = 'Professeur',
            Date_Recrutement__c = Date.today().addYears(-6)
        );
        insert new List<Enseignant__c>{ ens, ens2 };

        insert new List<Sujet_PFE__c>{
            new Sujet_PFE__c(
                Name = 'Available PFE Topic',
                Description__c = 'Cloud security',
                Type_de_proposition__c = 'Étudiant',
                Etudiant_proposant__c = student.Id,
                Encadrant__c = ens.Id,
                Date_de_proposition__c = Date.today(),
                Validation_Encadrant__c = 'Approuvé',
                D_cision_responsable__c = 'Accepté',
                Statut__c = 'Disponible'
            ),
            new Sujet_PFE__c(
                Name = 'Second Active Topic',
                Description__c = 'AI analytics',
                Type_de_proposition__c = 'Enseignant',
                Encadrant__c = ens2.Id,
                Date_de_proposition__c = Date.today(),
                Statut__c = 'Disponible'
            ),
            new Sujet_PFE__c(
                Name = 'Archived Hidden Topic',
                Description__c = 'Archived',
                Type_de_proposition__c = 'Enseignant',
                Encadrant__c = ens2.Id,
                Date_de_proposition__c = Date.today(),
                Statut__c = 'Archivé'
            )
        };

        Groupe_PFE__c grp = new Groupe_PFE__c(Chef_equipe__c = student.Id);
        insert grp;

        insert new PFE__c(
            Groupe__c = grp.Id,
            Statut__c = 'En cours',
            Date_Debut__c = Date.today().addDays(-10)
        );

        Test.startTest();
        StudentPortalController.StudentDashboardDTO dash = StudentPortalController.getStudentDashboardData();
        StudentPortalController.StudentPfeDTO pfe = StudentPortalController.getStudentPfeData();
        Test.stopTest();

        System.assertEquals('Lina Mansouri', dash.studentName);
        System.assertEquals('Ingenieur', dash.studentType);
        System.assertEquals(1, dash.availableSubjectsCount);
        System.assertEquals(1, pfe.availableSubjects.size());
        System.assertEquals('Second Active Topic', pfe.availableSubjects[0].title);
        System.assertEquals(true, pfe.hasActivePfe);
    }
}