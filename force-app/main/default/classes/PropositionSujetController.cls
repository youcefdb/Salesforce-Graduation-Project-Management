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
        PropositionSujetService.getPropositionActiveEtudiant(etu.Id)
      );
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  @AuraEnabled(cacheable=true)
  public static List<Enseignant__c> listeEnseignants() {
    try {
      return PropositionSujetService.listeEnseignants();
    } catch (Exception e) {
      throw new AuraHandledException(e.getMessage());
    }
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
      return PropositionSujetService.demandesEnseignant();
    } catch (Exception e) {
      return new List<Sujet_PFE__c>();
    }
  }

  @AuraEnabled
  public static Map<String, Object> enseignantAccepte(Id sujetId) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      PropositionSujetService.enseignantAccepte(sujetId);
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
    try {
      return PropositionSujetService.toutesPropositions(motCle);
    } catch (Exception e) {
      throw new AuraHandledException(e.getMessage());
    }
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
}
