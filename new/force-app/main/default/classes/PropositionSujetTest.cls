@isTest
private class PropositionSujetTest {
  @TestSetup
  static void setup() {
    Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

    User uEtu = new User(
      Alias = 'etu1',
      Email = 'etu1@t.com',
      EmailEncodingKey = 'UTF-8',
      LastName = 'E',
      FirstName = 'T',
      LanguageLocaleKey = 'fr',
      LocaleSidKey = 'fr_FR',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Europe/Paris',
      UserName = 'etu1.' + DateTime.now().getTime() + '@t.com'
    );
    insert uEtu;

    User uEns = new User(
      Alias = 'ens1',
      Email = 'ens1@t.com',
      EmailEncodingKey = 'UTF-8',
      LastName = 'N',
      FirstName = 'T',
      LanguageLocaleKey = 'fr',
      LocaleSidKey = 'fr_FR',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Europe/Paris',
      UserName = 'ens1.' + DateTime.now().getTime() + '@t.com'
    );
    insert uEns;

    insert new Etudiant__c(
      Nom__c = 'E',
      Prenom__c = 'T',
      Email__c = 'etu1@t.com',
      Utilisateur_Salesforce__c = uEtu.Id
    );

    insert new Enseignant__c(
      Nom__c = 'N',
      Prenom__c = 'T',
      Email__c = 'ens1@t.com',
      Grade__c = 'Maître de conférences',
      Date_Recrutement__c = Date.today().addYears(-5),
      Utilisateur_Salesforce__c = uEns.Id
    );

    insert new Sujet_PFE__c(
      Name = 'Période',
      Encadrant__c = [SELECT Id FROM Enseignant__c LIMIT 1]
      .Id,
      Statut__c = 'En attente',
      Type_de_proposition__c = 'Étudiant',
      Date_de_proposition__c = Date.today(),
      Date_debut_proposition__c = Date.today().addDays(-10),
      Date_fin_proposition__c = Date.today().addDays(10)
    );
  }

  static User u(String a) {
    return [SELECT Id FROM User WHERE Alias = :a LIMIT 1];
  }
  static Id ensId() {
    return [SELECT Id FROM Enseignant__c LIMIT 1].Id;
  }

  @isTest
  static void t01_creationPendantPeriode() {
    System.runAs(u('etu1')) {
      Test.startTest();
      Sujet_PFE__c s = PropositionSujetService.creerProposition(
        'S1',
        'D',
        'O',
        'P',
        'T',
        'Info',
        ensId()
      );
      Test.stopTest();
      System.assertNotEquals(null, s.Id);
    }
  }

  @isTest
  static void t02_avantPeriode() {
    Sujet_PFE__c p = [
      SELECT Id
      FROM Sujet_PFE__c
      WHERE Name = 'Période'
      LIMIT 1
    ];
    p.Date_debut_proposition__c = Date.today().addDays(5);
    update p;
    System.runAs(u('etu1')) {
      try {
        PropositionSujetService.creerProposition(
          'S',
          'D',
          'O',
          'P',
          'T',
          'I',
          ensId()
        );
        System.assert(false);
      } catch (PropositionSujetService.MetierException e) {
        System.assert(e.getMessage().contains('période'));
      }
    }
  }

  @isTest
  static void t03_apresPeriode() {
    Sujet_PFE__c p = [
      SELECT Id
      FROM Sujet_PFE__c
      WHERE Name = 'Période'
      LIMIT 1
    ];
    p.Date_debut_proposition__c = Date.today().addDays(-20);
    p.Date_fin_proposition__c = Date.today().addDays(-10);
    update p;
    System.runAs(u('etu1')) {
      try {
        PropositionSujetService.creerProposition(
          'S',
          'D',
          'O',
          'P',
          'T',
          'I',
          ensId()
        );
        System.assert(false);
      } catch (PropositionSujetService.MetierException e) {
        System.assert(e.getMessage().contains('période'));
      }
    }
  }

  @isTest
  static void t04_deuxiemeProposition() {
    System.runAs(u('etu1')) {
      PropositionSujetService.creerProposition(
        'S1',
        'D',
        'O',
        'P',
        'T',
        'I',
        ensId()
      );
      try {
        PropositionSujetService.creerProposition(
          'S2',
          'D',
          'O',
          'P',
          'T',
          'I',
          ensId()
        );
        System.assert(false);
      } catch (PropositionSujetService.MetierException e) {
        System.assert(e.getMessage().contains('déjà'));
      }
    }
  }

  @isTest
  static void t05_refusEtChangement() {
    System.runAs(u('etu1')) {
      PropositionSujetService.creerProposition(
        'S',
        'D',
        'O',
        'P',
        'T',
        'I',
        ensId()
      );
    }
    Sujet_PFE__c s = [SELECT Id FROM Sujet_PFE__c WHERE Name = 'S' LIMIT 1];
    System.runAs(u('ens1')) {
      PropositionSujetService.enseignantRefuse(s.Id, 'Non');
    }
    Sujet_PFE__c after = [
      SELECT Validation_Encadrant__c
      FROM Sujet_PFE__c
      WHERE Id = :s.Id
    ];
    System.assertEquals('Refusé', after.Validation_Encadrant__c);
  }

  @isTest
  static void t06_refusApresFermeture() {
    System.runAs(u('etu1')) {
      PropositionSujetService.creerProposition(
        'S',
        'D',
        'O',
        'P',
        'T',
        'I',
        ensId()
      );
    }
    Sujet_PFE__c s = [SELECT Id FROM Sujet_PFE__c WHERE Name = 'S' LIMIT 1];
    Sujet_PFE__c p = [
      SELECT Id
      FROM Sujet_PFE__c
      WHERE Name = 'Période'
      LIMIT 1
    ];
    p.Date_fin_proposition__c = Date.today().addDays(-1);
    update p;
    System.runAs(u('ens1')) {
      PropositionSujetService.enseignantRefuse(s.Id, 'Trop tard');
    }
    System.assertEquals(
      'Refusé',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :s.Id].Statut__c
    );
  }

  @isTest
  static void t07_acceptationDeuxOrdres() {
    System.runAs(u('etu1')) {
      PropositionSujetService.creerProposition(
        'S',
        'D',
        'O',
        'P',
        'T',
        'I',
        ensId()
      );
    }
    Sujet_PFE__c s = [SELECT Id FROM Sujet_PFE__c WHERE Name = 'S' LIMIT 1];
    System.runAs(u('ens1')) {
      PropositionSujetService.enseignantAccepte(s.Id, '');
    }
    PropositionSujetService.responsableAccepte(s.Id);
    System.assertEquals(
      'Disponible',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :s.Id].Statut__c
    );
  }

  @isTest
  static void t08_refusResponsableEtNouvelleProposition() {
    System.runAs(u('etu1')) {
      PropositionSujetService.creerProposition(
        'S',
        'D',
        'O',
        'P',
        'T',
        'I',
        ensId()
      );
    }
    Sujet_PFE__c s = [SELECT Id FROM Sujet_PFE__c WHERE Name = 'S' LIMIT 1];
    PropositionSujetService.responsableRefuse(s.Id, 'Motif');
    System.assertEquals(
      'Refusé',
      [SELECT Statut__c FROM Sujet_PFE__c WHERE Id = :s.Id].Statut__c
    );
    System.runAs(u('etu1')) {
      Sujet_PFE__c s2 = PropositionSujetService.creerProposition(
        'S2',
        'D',
        'O',
        'P',
        'T',
        'I',
        ensId()
      );
      System.assertNotEquals(null, s2.Id);
    }
  }

  @isTest
  static void t09_modificationDemandee() {
    System.runAs(u('etu1')) {
      PropositionSujetService.creerProposition(
        'S',
        'D',
        'O',
        'P',
        'T',
        'I',
        ensId()
      );
    }
    Sujet_PFE__c s = [SELECT Id FROM Sujet_PFE__c WHERE Name = 'S' LIMIT 1];
    PropositionSujetService.responsableDemandeModification(s.Id, 'Précisez');
    System.runAs(u('etu1')) {
      PropositionSujetService.modifierProposition(
        s.Id,
        'S modifié',
        'D2',
        'O2',
        'P2',
        'T2'
      );
    }
    Sujet_PFE__c after = [
      SELECT Name, D_cision_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :s.Id
    ];
    System.assertEquals('S modifié', after.Name);
    System.assertEquals('En attente', after.D_cision_responsable__c);
  }

  @isTest
  static void t10_securiteEtudiant() {
    System.runAs(u('etu1')) {
      PropositionSujetService.creerProposition(
        'S',
        'D',
        'O',
        'P',
        'T',
        'I',
        ensId()
      );
    }
    Sujet_PFE__c s = [SELECT Id FROM Sujet_PFE__c WHERE Name = 'S' LIMIT 1];
    Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
    User u2 = new User(
      Alias = 'etu2',
      Email = 'e2@t.com',
      EmailEncodingKey = 'UTF-8',
      LastName = 'E2',
      FirstName = 'T',
      LanguageLocaleKey = 'fr',
      LocaleSidKey = 'fr_FR',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Europe/Paris',
      UserName = 'e2.' + DateTime.now().getTime() + '@t.com'
    );
    insert u2;
    insert new Etudiant__c(
      Nom__c = 'E2',
      Prenom__c = 'T',
      Email__c = 'e2@t.com',
      Utilisateur_Salesforce__c = u2.Id
    );
    System.runAs(u2) {
      try {
        PropositionSujetService.modifierProposition(
          s.Id,
          'X',
          'D',
          'O',
          'P',
          'T'
        );
        System.assert(false);
      } catch (PropositionSujetService.MetierException e) {
        System.assert(e.getMessage().contains('appartient'));
      }
    }
  }
}
