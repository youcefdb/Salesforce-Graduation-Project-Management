public with sharing class PropositionSujetController {
  @AuraEnabled
  public static Map<String, Object> etudiantDashboard() {
    Map<String, Object> res = new Map<String, Object>();
    try {
      Etudiant__c etu = PropositionSujetService.getEtudiantCourant();
      res.put('ok', true);
      res.put('etudiant', etu);
      res.put(
        'propositionActive',
        PropositionSujetService.getPropositionActive(etu.Id)
      );
      res.put('periodeOuverte', PropositionSujetService.isPeriodeOuverte());
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static List<Enseignant__c> listeEnseignants() {
    return [
      SELECT Id, Name, Grade__c, Email__c
      FROM Enseignant__c
      ORDER BY Name
      LIMIT 200
    ];
  }

  @AuraEnabled
  public static Map<String, Object> creerProposition(
    String titre,
    String description,
    String objectifs,
    String problematique,
    String technologies,
    String specialite,
    Id enseignantId
  ) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      Sujet_PFE__c s = PropositionSujetService.creerProposition(
        titre,
        description,
        objectifs,
        problematique,
        technologies,
        specialite,
        enseignantId
      );
      res.put('ok', true);
      res.put('sujetId', s.Id);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static Map<String, Object> modifierProposition(
    Id sujetId,
    String titre,
    String description,
    String objectifs,
    String problematique,
    String technologies
  ) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      PropositionSujetService.modifierProposition(
        sujetId,
        titre,
        description,
        objectifs,
        problematique,
        technologies
      );
      res.put('ok', true);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static Map<String, Object> changerEnseignant(
    Id sujetId,
    Id nouvelEnseignantId
  ) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      PropositionSujetService.changerEnseignant(sujetId, nouvelEnseignantId);
      res.put('ok', true);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static List<Sujet_PFE__c> demandesEnseignant() {
    try {
      Enseignant__c ens = PropositionSujetService.getEnseignantCourant();
      return [
        SELECT
          Id,
          Name,
          Statut__c,
          Validation_Encadrant__c,
          D_cision_responsable__c,
          Date_de_proposition__c,
          Etudiant_proposant__r.Name,
          Etudiant_proposant__r.Specialite__c
        FROM Sujet_PFE__c
        WHERE Encadrant__c = :ens.Id AND Type_de_proposition__c = 'Étudiant'
        ORDER BY CreatedDate DESC
        LIMIT 200
      ];
    } catch (Exception e) {
      return new List<Sujet_PFE__c>();
    }
  }

  @AuraEnabled
  public static Map<String, Object> enseignantAccepte(
    Id sujetId,
    String commentaire
  ) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      PropositionSujetService.enseignantAccepte(sujetId, commentaire);
      res.put('ok', true);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static Map<String, Object> enseignantRefuse(
    Id sujetId,
    String commentaire
  ) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      PropositionSujetService.enseignantRefuse(sujetId, commentaire);
      res.put('ok', true);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static List<Sujet_PFE__c> toutesPropositions(String motCle) {
    String cle =
      '%' +
      String.escapeSingleQuotes(motCle == null ? '' : motCle) +
      '%';
    return [
      SELECT
        Id,
        Name,
        Statut__c,
        Validation_Encadrant__c,
        D_cision_responsable__c,
        Date_de_proposition__c,
        Etudiant_proposant__r.Name,
        Encadrant__r.Name
      FROM Sujet_PFE__c
      WHERE
        Type_de_proposition__c = 'Étudiant'
        AND (Name LIKE :cle
        OR Etudiant_proposant__r.Name LIKE :cle)
      ORDER BY CreatedDate DESC
      LIMIT 200
    ];
  }

  @AuraEnabled
  public static Map<String, Object> responsableAccepte(Id sujetId) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      PropositionSujetService.responsableAccepte(sujetId);
      res.put('ok', true);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static Map<String, Object> responsableRefuse(
    Id sujetId,
    String motif
  ) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      PropositionSujetService.responsableRefuse(sujetId, motif);
      res.put('ok', true);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static Map<String, Object> responsableDemandeModification(
    Id sujetId,
    String commentaire
  ) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      PropositionSujetService.responsableDemandeModification(
        sujetId,
        commentaire
      );
      res.put('ok', true);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled
  public static Boolean periodeOuverte() {
    return PropositionSujetService.isPeriodeOuverte();
  }
}
