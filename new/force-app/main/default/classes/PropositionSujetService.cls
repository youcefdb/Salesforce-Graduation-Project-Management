/**
 * Service centralisant toute la logique métier du module de proposition de sujets PFE.
 * Toutes les règles sont vérifiées ici — jamais uniquement côté LWC.
 */
public with sharing class PropositionSujetService {
  // ─── Constantes Picklist ───
  public static final String STATUT_EN_ATTENTE = 'En attente';
  public static final String STATUT_DISPONIBLE = 'Disponible';
  public static final String STATUT_ARCHIVE = 'Archivé';
  public static final String STATUT_MODIF_DEMANDEE = 'Modification demandée';
  public static final String STATUT_REFUSE = 'Refusé';

  public static final String VALIDATION_EN_ATTENTE = 'En attente';
  public static final String VALIDATION_APPROUVE = 'Approuvé';
  public static final String VALIDATION_REFUSE = 'Refusé';

  public static final String DECISION_EN_ATTENTE = 'En attente';
  public static final String DECISION_ACCEPTE = 'Accepté';
  public static final String DECISION_REFUSE = 'Refusé';
  public static final String DECISION_MODIF = 'Modification demandée';

  public static final String TYPE_ETUDIANT = 'Étudiant';

  public class MetierException extends Exception {
  }

  // ═══ Récupération utilisateur courant ═══

  public static Etudiant__c getEtudiantCourant() {
    List<Etudiant__c> lst = [
      SELECT Id, Name, Utilisateur_Salesforce__c, Specialite__c
      FROM Etudiant__c
      WHERE Utilisateur_Salesforce__c = :UserInfo.getUserId()
      LIMIT 1
    ];
    if (lst.isEmpty())
      throw new MetierException(
        'Aucun enregistrement Étudiant lié à votre utilisateur.'
      );
    return lst[0];
  }

  public static Enseignant__c getEnseignantCourant() {
    List<Enseignant__c> lst = [
      SELECT Id, Name, Utilisateur_Salesforce__c
      FROM Enseignant__c
      WHERE Utilisateur_Salesforce__c = :UserInfo.getUserId()
      LIMIT 1
    ];
    if (lst.isEmpty())
      throw new MetierException(
        'Aucun enregistrement Enseignant lié à votre utilisateur.'
      );
    return lst[0];
  }

  // ═══ Période ═══

  public static Boolean isPeriodeOuverte() {
    List<Sujet_PFE__c> lst = [
      SELECT Id, Date_debut_proposition__c, Date_fin_proposition__c
      FROM Sujet_PFE__c
      WHERE
        Date_debut_proposition__c != NULL
        AND Date_fin_proposition__c != NULL
      ORDER BY Date_debut_proposition__c DESC
      LIMIT 1
    ];
    if (lst.isEmpty())
      return true;
    Date today = Date.today();
    return today >= lst[0].Date_debut_proposition__c &&
      today <= lst[0].Date_fin_proposition__c;
  }

  public static void verifierPeriodeOuverte() {
    if (!isPeriodeOuverte())
      throw new MetierException('La période de proposition est fermée.');
  }

  // ═══ Étudiant ═══

  public static Sujet_PFE__c getPropositionActive(Id etudiantId) {
    List<Sujet_PFE__c> lst = [
      SELECT
        Id,
        Name,
        Statut__c,
        Validation_Encadrant__c,
        D_cision_responsable__c,
        Encadrant__c,
        Date_debut_proposition__c,
        Date_fin_proposition__c
      FROM Sujet_PFE__c
      WHERE
        Etudiant_proposant__c = :etudiantId
        AND Statut__c NOT IN (:STATUT_REFUSE, :STATUT_ARCHIVE)
        AND D_cision_responsable__c != :DECISION_REFUSE
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];
    return lst.isEmpty() ? null : lst[0];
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
    verifierPeriodeOuverte();
    Etudiant__c etu = getEtudiantCourant();
    if (getPropositionActive(etu.Id) != null) {
      throw new MetierException('Vous avez déjà une proposition active.');
    }
    if (String.isBlank(titre))
      throw new MetierException('Le titre est obligatoire.');
    if (enseignantId == null)
      throw new MetierException('Sélectionnez un enseignant.');

    Sujet_PFE__c s = new Sujet_PFE__c(
      Name = titre,
      Description__c = description,
      Objectifs_du_sujet__c = objectifs,
      Probl_matique_du_sujet__c = problematique,
      Technologies_utilisees__c = technologies,
      Specialite__c = specialite,
      Encadrant__c = enseignantId,
      Etudiant_proposant__c = etu.Id,
      Type_de_proposition__c = TYPE_ETUDIANT,
      Statut__c = STATUT_EN_ATTENTE,
      Validation_Encadrant__c = VALIDATION_EN_ATTENTE,
      D_cision_responsable__c = DECISION_EN_ATTENTE,
      Date_de_proposition__c = Date.today()
    );
    insert s;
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
    Etudiant__c etu = getEtudiantCourant();
    Sujet_PFE__c s = [
      SELECT Id, Etudiant_proposant__c, Statut__c, D_cision_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
      LIMIT 1
    ];
    if (s.Etudiant_proposant__c != etu.Id)
      throw new MetierException('Cette proposition ne vous appartient pas.');
    if (s.D_cision_responsable__c != DECISION_MODIF) {
      throw new MetierException(
        'La modification n\'est autorisée que si le Responsable PFE l\'a demandée.'
      );
    }
    s.Name = String.isBlank(titre) ? s.Name : titre;
    s.Description__c = description;
    s.Objectifs_du_sujet__c = objectifs;
    s.Probl_matique_du_sujet__c = problematique;
    s.Technologies_utilisees__c = technologies;
    s.D_cision_responsable__c = DECISION_EN_ATTENTE;
    s.Statut__c = STATUT_EN_ATTENTE;
    update s;
    return s;
  }

  public static Sujet_PFE__c changerEnseignant(
    Id sujetId,
    Id nouvelEnseignantId
  ) {
    verifierPeriodeOuverte();
    Etudiant__c etu = getEtudiantCourant();
    Sujet_PFE__c s = [
      SELECT Id, Etudiant_proposant__c, Validation_Encadrant__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
      LIMIT 1
    ];
    if (s.Etudiant_proposant__c != etu.Id)
      throw new MetierException('Cette proposition ne vous appartient pas.');
    if (s.Validation_Encadrant__c != VALIDATION_REFUSE) {
      throw new MetierException(
        'Le changement n\'est autorisé qu\'après un refus.'
      );
    }
    if (nouvelEnseignantId == null)
      throw new MetierException('Sélectionnez un nouvel enseignant.');

    s.Encadrant__c = nouvelEnseignantId;
    s.Validation_Encadrant__c = VALIDATION_EN_ATTENTE;
    s.D_cision_responsable__c = DECISION_EN_ATTENTE;
    s.Statut__c = STATUT_EN_ATTENTE;
    update s;
    return s;
  }

  // ═══ Enseignant ═══

  public static Sujet_PFE__c enseignantAccepte(Id sujetId, String commentaire) {
    Enseignant__c ens = getEnseignantCourant();
    Sujet_PFE__c s = chargerSujetPourEnseignant(sujetId, ens.Id);
    s.Validation_Encadrant__c = VALIDATION_APPROUVE;
    appliquerRegleFinale(s);
    update s;
    return s;
  }

  public static Sujet_PFE__c enseignantRefuse(Id sujetId, String commentaire) {
    Enseignant__c ens = getEnseignantCourant();
    Sujet_PFE__c s = chargerSujetPourEnseignant(sujetId, ens.Id);
    s.Validation_Encadrant__c = VALIDATION_REFUSE;
    s.Statut__c = isPeriodeOuverte() ? STATUT_EN_ATTENTE : STATUT_REFUSE;
    update s;
    return s;
  }

  private static Sujet_PFE__c chargerSujetPourEnseignant(
    Id sujetId,
    Id enseignantId
  ) {
    Sujet_PFE__c s = [
      SELECT
        Id,
        Encadrant__c,
        Validation_Encadrant__c,
        D_cision_responsable__c,
        Statut__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
      LIMIT 1
    ];
    if (s.Encadrant__c != enseignantId)
      throw new MetierException('Cette demande ne vous est pas adressée.');
    return s;
  }

  // ═══ Responsable PFE ═══

  public static Sujet_PFE__c responsableAccepte(Id sujetId) {
    Sujet_PFE__c s = chargerSujet(sujetId);
    s.D_cision_responsable__c = DECISION_ACCEPTE;
    s.Decision_prise_par__c = UserInfo.getUserId();
    s.Date_d_cision__c = Datetime.now();
    appliquerRegleFinale(s);
    update s;

    // ✅ Envoyer email de résultat
    envoyerEmailResultat(
      s,
      'ACCEPTÉ ✅',
      'Félicitations, votre sujet a été accepté.'
    );

    return s;
  }

  public static Sujet_PFE__c responsableRefuse(Id sujetId, String motif) {
    Sujet_PFE__c s = chargerSujet(sujetId);
    s.D_cision_responsable__c = DECISION_REFUSE;
    s.Commentaire_responsable__c = motif;
    s.Decision_prise_par__c = UserInfo.getUserId();
    s.Date_d_cision__c = Datetime.now();
    s.Statut__c = STATUT_REFUSE;
    update s;

    // ✅ Envoyer email de refus
    envoyerEmailResultat(s, 'REFUSÉ ❌', motif);

    return s;
  }

  public static Sujet_PFE__c responsableDemandeModification(
    Id sujetId,
    String commentaire
  ) {
    Sujet_PFE__c s = chargerSujet(sujetId);
    s.D_cision_responsable__c = DECISION_MODIF;
    s.Commentaire_responsable__c = commentaire;
    s.Decision_prise_par__c = UserInfo.getUserId();
    s.Date_d_cision__c = Datetime.now();
    s.Statut__c = STATUT_MODIF_DEMANDEE;
    update s;

    // ✅ Envoyer email de demande de modification
    envoyerEmailResultat(s, 'MODIFICATION DEMANDÉE 📝', commentaire);

    return s;
  }

  private static Sujet_PFE__c chargerSujet(Id sujetId) {
    return [
      SELECT
        Id,
        Encadrant__c,
        Validation_Encadrant__c,
        D_cision_responsable__c,
        Statut__c,
        Commentaire_responsable__c
      FROM Sujet_PFE__c
      WHERE Id = :sujetId
      LIMIT 1
    ];
  }

  private static void appliquerRegleFinale(Sujet_PFE__c s) {
    Boolean okEnc = (s.Validation_Encadrant__c == VALIDATION_APPROUVE);
    Boolean okRes = (s.D_cision_responsable__c == DECISION_ACCEPTE);
    if (okEnc && okRes)
      s.Statut__c = STATUT_DISPONIBLE;
    else if (s.D_cision_responsable__c == DECISION_REFUSE)
      s.Statut__c = STATUT_REFUSE;
    else
      s.Statut__c = STATUT_EN_ATTENTE;
  }

  // ═══════════════════════════════════════════════════════
  //  NOTIFICATION EMAIL À L'ÉTUDIANT
  // ═══════════════════════════════════════════════════════
  private static void envoyerEmailResultat(
    Sujet_PFE__c s,
    String resultat,
    String commentaire
  ) {
    // 1. Récupérer l'email de l'étudiant
    List<Etudiant__c> etudiants = [
      SELECT Id, Email__c, Nom__c, Prenom__c
      FROM Etudiant__c
      WHERE Id = :s.Etudiant_proposant__c
      LIMIT 1
    ];

    if (etudiants.isEmpty() || String.isBlank(etudiants[0].Email__c)) {
      System.debug('⚠️ Impossible d\'envoyer l\'email : étudiant sans email');
      return;
    }

    Etudiant__c etu = etudiants[0];

    // 2. Construire l'email avec Messaging.SingleEmailMessage
    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
    mail.setToAddresses(new List<String>{ etu.Email__c }); // Destinataire direct [citation:1]
    mail.setSubject('Résultat de votre proposition PFE : ' + s.Name);

    String body = 'Bonjour ' + etu.Prenom__c + ' ' + etu.Nom__c + ',\n\n';
    body += 'Votre proposition intitulée "' + s.Name + '" a été traitée.\n\n';
    body += 'Résultat : ' + resultat + '\n\n';

    if (String.isNotBlank(commentaire)) {
      body += 'Commentaire du Responsable PFE :\n' + commentaire + '\n\n';
    }

    body += 'Statut actuel du sujet : ' + s.Statut__c + '\n\n';
    body += 'Cordialement,\nL\'équipe PFE';

    mail.setPlainTextBody(body);
    mail.setSaveAsActivity(false); // Ne pas créer de tâche dans Salesforce

    // 3. Envoyer l'email
    try {
      Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
      System.debug('✅ Email envoyé à : ' + etu.Email__c);
    } catch (Exception e) {
      System.debug('❌ Erreur envoi email : ' + e.getMessage());
    }
  }

  // ═══════════════════════════════════════════════════════
  //  NOTIFICATION EMAIL À L'ÉTUDIANT
}
