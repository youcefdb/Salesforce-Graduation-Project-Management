/**
 * Individual PFE proposal service using ONLY Sujet_PFE__c.
 * Preserves the friend's single-active-proposal workflow and dual-approval rule:
 * Statut__c becomes 'Disponible' only when both Validation_Encadrant__c = 'Approuvé'
 * and D_cision_responsable__c = 'Accepté', without creating PFE__c records.
 */
public with sharing class PropositionSujetService {
  public static final String STATUT_EN_ATTENTE = 'En attente';
  public static final String STATUT_DISPONIBLE = 'Disponible';
  public static final String STATUT_REFUSE = 'Refusé';
  public static final String STATUT_MODIF = 'Modification demandée';

  public static final String VALIDATION_EN_ATTENTE = 'En attente';
  public static final String VALIDATION_APPROUVE = 'Approuvé';
  public static final String VALIDATION_REFUSE = 'Refusé';

  public static final String DECISION_EN_ATTENTE = 'En attente';
  public static final String DECISION_ACCEPTE = 'Accepté';
  public static final String DECISION_REFUSE = 'Refusé';
  public static final String DECISION_MODIF = 'Modification demandée';

  public static final String TYPE_ETUDIANT = 'Étudiant';
  private static final String TRACK_LMD = 'LMD';
  private static final String TRACK_INGENIEUR = 'INGENIEUR';
  private static final String STUDENT_TRACK_MASTER = 'Master';
  private static final String STUDENT_TRACK_INGENIEUR = 'Ingenieur';

  public class MetierException extends Exception {
  }

  /**
   * Narrowly scoped without sharing helper for external portal users
   * (CspLitePortal / PowerPartner) where OWD is Private.
   */
  private without sharing class ProposalAccessReader {
    public List<Etudiant__c> findStudentByUserId(Id userId) {
      return Database.queryWithBinds(
        'SELECT Id, Name, Email__c, Nom__c, Prenom__c, Type_Etudiant__c, ' +
          'Sp_cialit__c, Sp_cialit__r.Name ' +
          'FROM Etudiant__c ' +
          'WHERE Utilisateur_Salesforce__c = :userId ' +
          'ORDER BY CreatedDate DESC LIMIT 1',
        new Map<String, Object>{ 'userId' => userId },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Enseignant__c> findTeacherByUserId(Id userId) {
      return Database.queryWithBinds(
        'SELECT Id, Name, Email__c, Nom__c, Prenom__c, Grade__c ' +
          'FROM Enseignant__c ' +
          'WHERE Utilisateur_Salesforce__c = :userId ' +
          'ORDER BY CreatedDate DESC LIMIT 1',
        new Map<String, Object>{ 'userId' => userId },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Responsable_c__c> findResponsibleByUserId(Id userId) {
      return Database.queryWithBinds(
        'SELECT Id, Type_responsable__c ' +
          'FROM Responsable_c__c ' +
          'WHERE User__c = :userId ' +
          'ORDER BY CreatedDate DESC LIMIT 1',
        new Map<String, Object>{ 'userId' => userId },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Enseignant__c> listSupervisors() {
      return [
        SELECT Id, Name, Prenom__c, Nom__c, Grade__c, Email__c
        FROM Enseignant__c
        ORDER BY Name
        LIMIT 200
      ];
    }

    public List<Sujet_PFE__c> findActiveStudentProposal(Id studentId) {
      return [
        SELECT
          Id,
          Name,
          Description__c,
          Objectifs_du_sujet__c,
          Probl_matique_du_sujet__c,
          Technologies_utilisees__c,
          Specialite__c,
          Statut__c,
          Validation_Encadrant__c,
          D_cision_responsable__c,
          Commentaire_responsable__c,
          Date_de_proposition__c,
          Encadrant__c,
          Encadrant__r.Name,
          Etudiant_proposant__c
        FROM Sujet_PFE__c
        WHERE
          Etudiant_proposant__c = :studentId
          AND Type_de_proposition__c = :TYPE_ETUDIANT
          AND D_cision_responsable__c != :DECISION_REFUSE
          AND (Statut__c != :STATUT_REFUSE
          OR Validation_Encadrant__c = :VALIDATION_REFUSE)
        ORDER BY CreatedDate DESC
        LIMIT 1
      ];
    }

    public List<Sujet_PFE__c> findTeacherRequests(Id teacherId) {
      return [
        SELECT
          Id,
          Name,
          Description__c,
          Objectifs_du_sujet__c,
          Probl_matique_du_sujet__c,
          Technologies_utilisees__c,
          Specialite__c,
          Statut__c,
          Validation_Encadrant__c,
          D_cision_responsable__c,
          Commentaire_responsable__c,
          Date_de_proposition__c,
          Etudiant_proposant__c,
          Etudiant_proposant__r.Name,
          Etudiant_proposant__r.Prenom__c,
          Etudiant_proposant__r.Nom__c,
          Etudiant_proposant__r.Type_Etudiant__c
        FROM Sujet_PFE__c
        WHERE
          Encadrant__c = :teacherId
          AND Type_de_proposition__c = :TYPE_ETUDIANT
        ORDER BY CreatedDate DESC
        LIMIT 200
      ];
    }

    public List<Sujet_PFE__c> findResponsibleProposals(
      String motCle,
      String allowedTrack
    ) {
      String cle = '%' + (motCle == null ? '' : motCle.trim()) + '%';
      return [
        SELECT
          Id,
          Name,
          Description__c,
          Objectifs_du_sujet__c,
          Probl_matique_du_sujet__c,
          Technologies_utilisees__c,
          Specialite__c,
          Statut__c,
          Validation_Encadrant__c,
          D_cision_responsable__c,
          Commentaire_responsable__c,
          Date_de_proposition__c,
          Encadrant__c,
          Encadrant__r.Name,
          Etudiant_proposant__c,
          Etudiant_proposant__r.Name,
          Etudiant_proposant__r.Type_Etudiant__c
        FROM Sujet_PFE__c
        WHERE
          Type_de_proposition__c = :TYPE_ETUDIANT
          AND Etudiant_proposant__r.Type_Etudiant__c = :allowedTrack
          AND Name LIKE :cle
        ORDER BY CreatedDate DESC
        LIMIT 200
      ];
    }

    public Sujet_PFE__c findProposalForUpdate(Id sujetId) {
      List<Sujet_PFE__c> rows = [
        SELECT
          Id,
          Name,
          Description__c,
          Objectifs_du_sujet__c,
          Probl_matique_du_sujet__c,
          Technologies_utilisees__c,
          Specialite__c,
          Statut__c,
          Validation_Encadrant__c,
          D_cision_responsable__c,
          Commentaire_responsable__c,
          Type_de_proposition__c,
          Encadrant__c,
          Etudiant_proposant__c,
          Etudiant_proposant__r.Name,
          Etudiant_proposant__r.Email__c,
          Etudiant_proposant__r.Nom__c,
          Etudiant_proposant__r.Prenom__c,
          Etudiant_proposant__r.Type_Etudiant__c,
          Etudiant_proposant__r.Utilisateur_Salesforce__c
        FROM Sujet_PFE__c
        WHERE Id = :sujetId
        LIMIT 1
        FOR UPDATE
      ];
      return rows.isEmpty() ? null : rows[0];
    }

    public Id findTeacherUserId(Id teacherId) {
      if (teacherId == null) {
        return null;
      }
      List<Enseignant__c> rows = Database.queryWithBinds(
        'SELECT Utilisateur_Salesforce__c ' +
          'FROM Enseignant__c ' +
          'WHERE Id = :teacherId AND Utilisateur_Salesforce__c != null ' +
          'LIMIT 1',
        new Map<String, Object>{ 'teacherId' => teacherId },
        AccessLevel.SYSTEM_MODE
      );
      return rows.isEmpty() ? null : rows[0].Utilisateur_Salesforce__c;
    }

    public Set<Id> findResponsibleUserIdsByTrack(String respTrack) {
      Set<Id> userIds = new Set<Id>();
      if (String.isBlank(respTrack)) {
        return userIds;
      }
      List<Responsable_c__c> rows = Database.queryWithBinds(
        'SELECT User__c ' +
          'FROM Responsable_c__c ' +
          'WHERE Type_responsable__c = :respTrack AND User__c != null',
        new Map<String, Object>{ 'respTrack' => respTrack },
        AccessLevel.SYSTEM_MODE
      );
      for (Responsable_c__c resp : rows) {
        userIds.add(resp.User__c);
      }
      return userIds;
    }

    public void insertProposal(Sujet_PFE__c s) {
      insert s;
    }

    public void updateProposal(Sujet_PFE__c s) {
      update s;
    }

    public void insertNotification(Notification__c notif) {
      Database.insert(notif, AccessLevel.SYSTEM_MODE);
    }

    public void insertNotifications(List<Notification__c> notifs) {
      if (notifs != null && !notifs.isEmpty()) {
        Database.insert(notifs, AccessLevel.SYSTEM_MODE);
      }
    }
  }

  public static Etudiant__c getEtudiantCourant() {
    if (!Schema.sObjectType.Etudiant__c.isAccessible()) {
      throw new MetierException('Accès refusé aux dossiers étudiants.');
    }
    List<Etudiant__c> lst = new ProposalAccessReader()
      .findStudentByUserId(UserInfo.getUserId());
    if (lst.isEmpty()) {
      throw new MetierException('Aucun étudiant lié à votre utilisateur.');
    }
    return lst[0];
  }

  public static Enseignant__c getEnseignantCourant() {
    if (!Schema.sObjectType.Enseignant__c.isAccessible()) {
      throw new MetierException('Accès refusé aux dossiers enseignants.');
    }
    List<Enseignant__c> lst = new ProposalAccessReader()
      .findTeacherByUserId(UserInfo.getUserId());
    if (lst.isEmpty()) {
      throw new MetierException('Aucun enseignant lié à votre utilisateur.');
    }
    return lst[0];
  }

  public static String requireResponsibleTrack() {
    if (
      !Schema.sObjectType.Enseignant__c.isAccessible() ||
      !Schema.sObjectType.Responsable_c__c.isAccessible()
    ) {
      throw new MetierException('Accès refusé au contexte responsable.');
    }
    ProposalAccessReader reader = new ProposalAccessReader();
    List<Enseignant__c> teachers = reader.findTeacherByUserId(
      UserInfo.getUserId()
    );
    List<Responsable_c__c> responsables = reader.findResponsibleByUserId(
      UserInfo.getUserId()
    );
    if (teachers.isEmpty() || responsables.isEmpty()) {
      throw new MetierException(
        'Accès refusé : rôle responsable requis pour cette action.'
      );
    }
    String respType = responsables[0].Type_responsable__c;
    if (respType == TRACK_LMD) {
      return STUDENT_TRACK_MASTER;
    }
    if (respType == TRACK_INGENIEUR) {
      return STUDENT_TRACK_INGENIEUR;
    }
    throw new MetierException(
      'Filière responsable invalide (LMD ou INGENIEUR attendu).'
    );
  }

  public static List<Enseignant__c> listeEnseignants() {
    if (!Schema.sObjectType.Enseignant__c.isAccessible()) {
      throw new MetierException('Accès refusé à la liste des enseignants.');
    }
    return (List<Enseignant__c>) Security.stripInaccessible(
        AccessType.READABLE,
        new ProposalAccessReader().listSupervisors()
      )
      .getRecords();
  }

  public static Sujet_PFE__c getPropositionActiveEtudiant(Id etudiantId) {
    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      throw new MetierException('Accès refusé aux propositions de sujets.');
    }
    List<Sujet_PFE__c> lst = new ProposalAccessReader()
      .findActiveStudentProposal(etudiantId);
    if (lst.isEmpty()) {
      return null;
    }
    List<Sujet_PFE__c> stripped = (List<Sujet_PFE__c>) Security.stripInaccessible(
        AccessType.READABLE,
        lst
      )
      .getRecords();
    return stripped.isEmpty() ? null : stripped[0];
  }

  public static Sujet_PFE__c creerProposition(
    String titre,
    String description,
    String objectifs,
    String technologies,
    String specialite,
    Id enseignantId
  ) {
    return creerProposition(
      titre,
      description,
      objectifs,
      null,
      technologies,
      specialite,
      enseignantId
    );
  }

  public static Sujet_PFE__c creerProposition(
    String titre,
    String description,
    String objectifs,
    String problematique,
    String technologies,
    String specialite,
    Id enseignantId
  ) {
    if (!Schema.sObjectType.Sujet_PFE__c.isCreateable()) {
      throw new MetierException(
        'Permissions insuffisantes pour créer une proposition.'
      );
    }
    if (enseignantId == null) {
      throw new MetierException('Veuillez sélectionner un encadrant.');
    }
    Etudiant__c etu = getEtudiantCourant();
    if (getPropositionActiveEtudiant(etu.Id) != null) {
      throw new MetierException('Vous avez déjà une proposition active.');
    }

    String rawSpecialty = (etu.Sp_cialit__c != null &&
      etu.Sp_cialit__r != null)
      ? etu.Sp_cialit__r.Name
      : null;
    String resolvedSpec = SpecializationNormalizer.normalizeForStorage(
      rawSpecialty
    );
    if (String.isBlank(resolvedSpec)) {
      throw new MetierException(
        'Votre spécialité académique est introuvable dans votre profil. Veuillez contacter l\'administration.'
      );
    }

    Sujet_PFE__c s = new Sujet_PFE__c(
      Name = titre,
      Description__c = description,
      Objectifs_du_sujet__c = objectifs,
      Probl_matique_du_sujet__c = problematique,
      Technologies_utilisees__c = technologies,
      Specialite__c = resolvedSpec,
      Encadrant__c = enseignantId,
      Etudiant_proposant__c = etu.Id,
      Type_de_proposition__c = TYPE_ETUDIANT,
      Statut__c = STATUT_EN_ATTENTE,
      Validation_Encadrant__c = VALIDATION_EN_ATTENTE,
      D_cision_responsable__c = DECISION_EN_ATTENTE,
      Date_de_proposition__c = Date.today()
    );
    ProposalAccessReader reader = new ProposalAccessReader();
    try {
      reader.insertProposal(s);
    } catch (DmlException ex) {
      throw new MetierException(ex.getDmlMessage(0));
    }
    notifyTeacherAndResponsibleOnSubmission(s, etu, reader);
    return s;
  }

  public static Sujet_PFE__c modifierProposition(
    Id sujetId,
    String titre,
    String description,
    String objectifs,
    String problematique,
    String technologies
  ) {
    if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
      throw new MetierException(
        'Permissions insuffisantes pour modifier votre proposition.'
      );
    }
    Etudiant__c etu = getEtudiantCourant();
    ProposalAccessReader reader = new ProposalAccessReader();
    Sujet_PFE__c s = reader.findProposalForUpdate(sujetId);
    if (s == null || s.Type_de_proposition__c != TYPE_ETUDIANT) {
      throw new MetierException('Proposition introuvable.');
    }
    if (s.Etudiant_proposant__c != etu.Id) {
      throw new MetierException(
        'Vous ne pouvez modifier que vos propres propositions.'
      );
    }
    if (
      s.D_cision_responsable__c != DECISION_MODIF &&
      s.Statut__c != STATUT_MODIF
    ) {
      throw new MetierException(
        'La modification est autorisée uniquement lorsqu\'une modification est demandée.'
      );
    }

    s.Name = titre;
    s.Description__c = description;
    s.Objectifs_du_sujet__c = objectifs;
    s.Probl_matique_du_sujet__c = problematique;
    s.Technologies_utilisees__c = technologies;
    s.D_cision_responsable__c = DECISION_EN_ATTENTE;
    s.Statut__c = STATUT_EN_ATTENTE;

    try {
      reader.updateProposal(s);
    } catch (DmlException ex) {
      throw new MetierException(ex.getDmlMessage(0));
    }
    notifyTeacherOnAssignment(s, etu, reader);
    return s;
  }

  public static Sujet_PFE__c changerEnseignant(
    Id sujetId,
    Id nouvelEnseignantId
  ) {
    if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
      throw new MetierException(
        'Permissions insuffisantes pour changer l\'encadrant.'
      );
    }
    if (nouvelEnseignantId == null) {
      throw new MetierException('Veuillez sélectionner un nouvel encadrant.');
    }
    Etudiant__c etu = getEtudiantCourant();
    ProposalAccessReader reader = new ProposalAccessReader();
    Sujet_PFE__c s = reader.findProposalForUpdate(sujetId);
    if (s == null || s.Type_de_proposition__c != TYPE_ETUDIANT) {
      throw new MetierException('Proposition introuvable.');
    }
    if (s.Etudiant_proposant__c != etu.Id) {
      throw new MetierException(
        'Vous ne pouvez modifier que vos propres propositions.'
      );
    }
    if (s.Validation_Encadrant__c != VALIDATION_REFUSE) {
      throw new MetierException(
        'Le changement d\'encadrant est autorisé uniquement après un refus de l\'encadrant.'
      );
    }

    s.Encadrant__c = nouvelEnseignantId;
    s.Validation_Encadrant__c = VALIDATION_EN_ATTENTE;
    if (s.D_cision_responsable__c != DECISION_REFUSE) {
      s.Statut__c = STATUT_EN_ATTENTE;
    }

    try {
      reader.updateProposal(s);
    } catch (DmlException ex) {
      throw new MetierException(ex.getDmlMessage(0));
    }
    notifyTeacherOnAssignment(s, etu, reader);
    return s;
  }

  public static List<Sujet_PFE__c> demandesEnseignant() {
    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      throw new MetierException('Accès refusé aux propositions de sujets.');
    }
    Enseignant__c ens = getEnseignantCourant();
    return (List<Sujet_PFE__c>) Security.stripInaccessible(
        AccessType.READABLE,
        new ProposalAccessReader().findTeacherRequests(ens.Id)
      )
      .getRecords();
  }

  public static Sujet_PFE__c enseignantAccepte(Id sujetId) {
    if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
      throw new MetierException(
        'Permissions insuffisantes pour valider cette demande.'
      );
    }
    Enseignant__c ens = getEnseignantCourant();
    ProposalAccessReader reader = new ProposalAccessReader();
    Sujet_PFE__c s = reader.findProposalForUpdate(sujetId);
    if (s == null || s.Type_de_proposition__c != TYPE_ETUDIANT) {
      throw new MetierException('Proposition introuvable.');
    }
    if (s.Encadrant__c != ens.Id) {
      throw new MetierException('Cette demande ne vous est pas adressée.');
    }
    s.Validation_Encadrant__c = VALIDATION_APPROUVE;
    if (
      s.D_cision_responsable__c != DECISION_REFUSE &&
      s.D_cision_responsable__c != DECISION_MODIF
    ) {
      s.Statut__c = STATUT_EN_ATTENTE;
    }
    Sujet_PFE__c updated = applyFinalApprovalIfReady(s, reader);
    notifyStudentDecision(
      updated,
      'Décision encadrant : Approuvé',
      updated.Statut__c == STATUT_DISPONIBLE
        ? 'Votre proposition PFE a reçu les deux approbations et est maintenant disponible.'
        : 'Votre encadrant a approuvé votre proposition. En attente de la décision du responsable.',
      reader
    );
    return updated;
  }

  public static Sujet_PFE__c enseignantRefuse(Id sujetId, String commentaire) {
    if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
      throw new MetierException(
        'Permissions insuffisantes pour refuser cette demande.'
      );
    }
    Enseignant__c ens = getEnseignantCourant();
    ProposalAccessReader reader = new ProposalAccessReader();
    Sujet_PFE__c s = reader.findProposalForUpdate(sujetId);
    if (s == null || s.Type_de_proposition__c != TYPE_ETUDIANT) {
      throw new MetierException('Proposition introuvable.');
    }
    if (s.Encadrant__c != ens.Id) {
      throw new MetierException('Cette demande ne vous est pas adressée.');
    }
    s.Validation_Encadrant__c = VALIDATION_REFUSE;
    s.Statut__c = STATUT_REFUSE;
    try {
      reader.updateProposal(s);
    } catch (DmlException ex) {
      throw new MetierException(ex.getDmlMessage(0));
    }
    String refusalMessage = String.isBlank(commentaire)
      ? 'L\'enseignant a refusé votre demande d\'encadrement.'
      : commentaire.trim();
    notifyStudentDecision(
      s,
      'Demande d\'encadrement refusée',
      refusalMessage,
      reader
    );
    return s;
  }

  public static List<Sujet_PFE__c> toutesPropositions(String motCle) {
    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      throw new MetierException('Accès refusé aux propositions de sujets.');
    }
    String allowedTrack = requireResponsibleTrack();
    return (List<Sujet_PFE__c>) Security.stripInaccessible(
        AccessType.READABLE,
        new ProposalAccessReader()
          .findResponsibleProposals(motCle, allowedTrack)
      )
      .getRecords();
  }

  public static Sujet_PFE__c responsableAccepte(Id sujetId) {
    Sujet_PFE__c s = loadProposalForResponsible(sujetId);
    s.D_cision_responsable__c = DECISION_ACCEPTE;
    s.Date_d_cision__c = System.now();
    s.Decision_prise_par__c = UserInfo.getUserId();
    if (s.Validation_Encadrant__c != VALIDATION_REFUSE) {
      s.Statut__c = STATUT_EN_ATTENTE;
    }
    ProposalAccessReader reader = new ProposalAccessReader();
    Sujet_PFE__c updated = applyFinalApprovalIfReady(s, reader);
    notifyStudentDecision(
      updated,
      'Décision responsable : Accepté',
      updated.Statut__c == STATUT_DISPONIBLE
        ? 'Votre proposition PFE a reçu les deux approbations et est maintenant disponible.'
        : 'Le responsable a accepté votre proposition. En attente de l\'approbation de l\'encadrant.',
      reader
    );
    envoyerEmailResultat(
      updated,
      'ACCEPTÉ ✅',
      'Félicitations, votre sujet a été accepté.'
    );
    return updated;
  }

  public static Sujet_PFE__c responsableRefuse(Id sujetId, String motif) {
    Sujet_PFE__c s = loadProposalForResponsible(sujetId);
    s.D_cision_responsable__c = DECISION_REFUSE;
    s.Statut__c = STATUT_REFUSE;
    s.Commentaire_responsable__c = motif;
    s.Date_d_cision__c = System.now();
    s.Decision_prise_par__c = UserInfo.getUserId();
    ProposalAccessReader reader = new ProposalAccessReader();
    try {
      reader.updateProposal(s);
    } catch (DmlException ex) {
      throw new MetierException(ex.getDmlMessage(0));
    }
    notifyStudentDecision(s, 'Décision responsable : Refusé', motif, reader);
    envoyerEmailResultat(s, 'REFUSÉ ❌', motif);
    return s;
  }

  public static Sujet_PFE__c responsableDemandeModification(
    Id sujetId,
    String commentaire
  ) {
    Sujet_PFE__c s = loadProposalForResponsible(sujetId);
    s.D_cision_responsable__c = DECISION_MODIF;
    s.Statut__c = STATUT_MODIF;
    s.Commentaire_responsable__c = commentaire;
    s.Date_d_cision__c = System.now();
    s.Decision_prise_par__c = UserInfo.getUserId();
    ProposalAccessReader reader = new ProposalAccessReader();
    try {
      reader.updateProposal(s);
    } catch (DmlException ex) {
      throw new MetierException(ex.getDmlMessage(0));
    }
    notifyStudentDecision(
      s,
      'Modification demandée sur votre proposition PFE',
      commentaire,
      reader
    );
    envoyerEmailResultat(s, 'MODIFICATION DEMANDÉE 📝', commentaire);
    return s;
  }

  /**
   * Centralized dual-approval check:
   * Sets Statut__c = 'Disponible' ONLY when both
   * Validation_Encadrant__c == 'Approuvé' AND D_cision_responsable__c == 'Accepté'.
   */
  public static Sujet_PFE__c applyFinalApprovalIfReady(Sujet_PFE__c s) {
    return applyFinalApprovalIfReady(s, new ProposalAccessReader());
  }

  private static Sujet_PFE__c applyFinalApprovalIfReady(
    Sujet_PFE__c s,
    ProposalAccessReader reader
  ) {
    Boolean bothApproved =
      s.Validation_Encadrant__c == VALIDATION_APPROUVE &&
      s.D_cision_responsable__c == DECISION_ACCEPTE;

    if (bothApproved) {
      s.Statut__c = STATUT_DISPONIBLE;
    }

    try {
      reader.updateProposal(s);
    } catch (DmlException ex) {
      throw new MetierException(ex.getDmlMessage(0));
    }

    return s;
  }

  private static Sujet_PFE__c loadProposalForResponsible(Id sujetId) {
    if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
      throw new MetierException(
        'Permissions insuffisantes pour évaluer cette proposition.'
      );
    }
    String allowedTrack = requireResponsibleTrack();
    Sujet_PFE__c s = new ProposalAccessReader().findProposalForUpdate(sujetId);
    if (s == null || s.Type_de_proposition__c != TYPE_ETUDIANT) {
      throw new MetierException('Proposition introuvable.');
    }
    if (
      s.Etudiant_proposant__r == null ||
      s.Etudiant_proposant__r.Type_Etudiant__c != allowedTrack
    ) {
      throw new MetierException(
        'Accès refusé : cette proposition appartient à une autre filière.'
      );
    }
    return s;
  }

  private static void notifyTeacherAndResponsibleOnSubmission(
    Sujet_PFE__c s,
    Etudiant__c etu,
    ProposalAccessReader reader
  ) {
    List<Notification__c> notifs = new List<Notification__c>();
    Set<Id> notifiedUserIds = new Set<Id>();
    String studentLabel = buildStudentDisplayName(etu);

    Id teacherUserId = reader.findTeacherUserId(s.Encadrant__c);
    if (teacherUserId != null && notifiedUserIds.add(teacherUserId)) {
      notifs.add(
        new Notification__c(
          Destinataire__c = teacherUserId,
          Titre__c = 'Nouvelle demande d\'encadrement',
          Message__c = 'L\'étudiant ' +
            studentLabel +
            ' vous a proposé le sujet "' +
            s.Name +
            '".',
          Date_Notification__c = System.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet',
          Lien_Record__c = '/plateformePfe/student-supervision-requests?recordId=' +
            s.Id
        )
      );
    }

    String respTrack = etu.Type_Etudiant__c == STUDENT_TRACK_MASTER
      ? TRACK_LMD
      : (etu.Type_Etudiant__c == STUDENT_TRACK_INGENIEUR
          ? TRACK_INGENIEUR
          : null);
    for (Id respUserId : reader.findResponsibleUserIdsByTrack(respTrack)) {
      if (!notifiedUserIds.add(respUserId)) {
        continue;
      }
      notifs.add(
        new Notification__c(
          Destinataire__c = respUserId,
          Titre__c = 'Nouvelle proposition de sujet étudiant',
          Message__c = 'L\'étudiant ' +
            studentLabel +
            ' a soumis la proposition "' +
            s.Name +
            '".',
          Date_Notification__c = System.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet',
          Lien_Record__c = '/plateformePfe/responsible-proposals?recordId=' +
            s.Id
        )
      );
    }

    if (notifs.isEmpty()) {
      return;
    }
    try {
      reader.insertNotifications(notifs);
    } catch (DmlException ex) {
      System.debug(
        'Submission notification insert skipped for proposal ' +
          s.Id +
          ': ' +
          ex.getMessage()
      );
    }
  }

  private static void notifyTeacherOnAssignment(
    Sujet_PFE__c s,
    Etudiant__c etu,
    ProposalAccessReader reader
  ) {
    Id teacherUserId = reader.findTeacherUserId(s.Encadrant__c);
    if (teacherUserId == null) {
      return;
    }
    String studentLabel = buildStudentDisplayName(etu);
    try {
      reader.insertNotification(
        new Notification__c(
          Destinataire__c = teacherUserId,
          Titre__c = 'Nouvelle demande d\'encadrement',
          Message__c = 'L\'étudiant ' +
            studentLabel +
            ' vous a assigné comme encadrant pour le sujet "' +
            s.Name +
            '".',
          Date_Notification__c = System.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet',
          Lien_Record__c = '/plateformePfe/student-supervision-requests?recordId=' +
            s.Id
        )
      );
    } catch (DmlException ex) {
      System.debug(
        'Teacher assignment notification insert skipped for proposal ' +
          s.Id +
          ': ' +
          ex.getMessage()
      );
    }
  }

  private static String buildStudentDisplayName(Etudiant__c etu) {
    if (etu == null) {
      return 'Étudiant';
    }
    List<String> parts = new List<String>();
    if (String.isNotBlank(etu.Prenom__c)) {
      parts.add(etu.Prenom__c.trim());
    }
    if (String.isNotBlank(etu.Nom__c)) {
      parts.add(etu.Nom__c.trim());
    }
    if (!parts.isEmpty()) {
      return String.join(parts, ' ');
    }
    return String.isNotBlank(etu.Name) ? etu.Name : 'Étudiant';
  }

  private static void notifyStudentDecision(
    Sujet_PFE__c s,
    String title,
    String message,
    ProposalAccessReader reader
  ) {
    if (
      s.Etudiant_proposant__r == null ||
      s.Etudiant_proposant__r.Utilisateur_Salesforce__c == null
    ) {
      return;
    }
    try {
      reader.insertNotification(
        new Notification__c(
          Destinataire__c = s.Etudiant_proposant__r.Utilisateur_Salesforce__c,
          Titre__c = title,
          Message__c = String.isBlank(message) ? s.Name : message,
          Date_Notification__c = System.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet',
          Lien_Record__c = '/plateformePfe/student-proposals?recordId=' + s.Id
        )
      );
    } catch (DmlException ex) {
      System.debug(
        'Notification insert skipped for proposal ' +
          s.Id +
          ': ' +
          ex.getMessage()
      );
    }
  }

  private static void envoyerEmailResultat(
    Sujet_PFE__c s,
    String resultat,
    String commentaire
  ) {
    Etudiant__c etu = s != null ? s.Etudiant_proposant__r : null;
    if (etu == null || String.isBlank(etu.Email__c)) {
      System.debug('⚠️ Impossible d\'envoyer l\'email : étudiant sans email');
      return;
    }

    String studentName = buildStudentDisplayName(etu);
    String proposalTitle = String.isNotBlank(s.Name) ? s.Name : 'Sans titre';
    String statusLabel = String.isNotBlank(s.Statut__c)
      ? s.Statut__c
      : 'Non défini';
    Boolean hasComment = String.isNotBlank(commentaire);

    String subject;
    String body = 'Bonjour ' + studentName + ',\n\n';

    if (String.isNotBlank(resultat) && resultat.contains('ACCEPTÉ')) {
      subject =
        'Félicitations ' +
        studentName +
        ' ! Proposition PFE acceptée par le Responsable';
      body +=
        'Félicitations ! Votre proposition de sujet PFE intitulée "' +
        proposalTitle +
        '" a été approuvée par le Responsable PFE.\n\n';
      body += 'Décision du Responsable PFE : ' + resultat + '\n';
      body += 'Statut actuel : ' + statusLabel + '\n';
      if (s.Statut__c == STATUT_DISPONIBLE) {
        body += 'Les deux approbations requises (encadrant et responsable) ont été obtenues. Votre proposition est désormais validée et disponible.\n\n';
      } else {
        body += 'Le Responsable PFE a approuvé votre proposition. Celle-ci reste actuellement en attente de la validation de votre encadrant.\n\n';
      }
      if (hasComment) {
        body +=
          'Commentaire du Responsable PFE :\n' +
          commentaire.trim() +
          '\n\n';
      }
      body += 'Nous vous souhaitons beaucoup de succès pour la suite de votre projet.\n\n';
      body += 'Cordialement,\nL\'équipe PFE';
    } else if (String.isNotBlank(resultat) && resultat.contains('REFUSÉ')) {
      subject =
        'Décision du Responsable PFE : Proposition refusée - ' + proposalTitle;
      body +=
        'Nous vous informons que votre proposition de sujet PFE intitulée "' +
        proposalTitle +
        '" a été refusée par le Responsable PFE.\n\n';
      body += 'Décision du Responsable PFE : ' + resultat + '\n';
      body += 'Statut actuel : ' + statusLabel + '\n\n';
      if (hasComment) {
        body +=
          'Motif / Commentaire du Responsable PFE :\n' +
          commentaire.trim() +
          '\n\n';
      }
      body += 'Cette proposition ne peut pas être poursuivie en l\'état. Vous pouvez toutefois soumettre une nouvelle proposition depuis votre espace étudiant.\n\n';
      body += 'Nous restons à votre disposition pour toute question.\n\n';
      body += 'Cordialement,\nL\'équipe PFE';
    } else {
      subject =
        'Décision du Responsable PFE : Modifications demandées - ' +
        proposalTitle;
      body +=
        'Votre proposition de sujet PFE intitulée "' +
        proposalTitle +
        '" a été examinée par le Responsable PFE et nécessite des modifications avant validation.\n\n';
      if (String.isNotBlank(resultat)) {
        body += 'Décision du Responsable PFE : ' + resultat + '\n';
      }
      body += 'Statut actuel : ' + statusLabel + '\n\n';
      if (hasComment) {
        body +=
          'Modifications demandées / Commentaire du Responsable PFE :\n' +
          commentaire.trim() +
          '\n\n';
      }
      body += 'Nous vous invitons à consulter ces remarques et à mettre à jour votre proposition depuis votre portail étudiant.\n\n';
      body += 'Bon courage pour la révision de votre sujet.\n\n';
      body += 'Cordialement,\nL\'équipe PFE';
    }

    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
    mail.setToAddresses(new List<String>{ etu.Email__c });
    mail.setSubject(subject);
    mail.setPlainTextBody(body);
    mail.setSaveAsActivity(false);

    try {
      Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
      System.debug('✅ Email envoyé à : ' + etu.Email__c);
    } catch (Exception e) {
      System.debug('❌ Erreur envoi email : ' + e.getMessage());
    }
  }
}
