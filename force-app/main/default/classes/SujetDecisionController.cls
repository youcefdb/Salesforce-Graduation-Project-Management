public with sharing class SujetDecisionController {
  public class MetierException extends Exception {
  }

  private static final String TYPE_ENSEIGNANT = 'Enseignant';
  private static final String STATUT_EN_ATTENTE = 'En attente';
  private static final String STATUT_DISPONIBLE = 'Disponible';
  private static final String STATUT_REFUSE = 'Refusé';
  private static final String DECISION_EN_ATTENTE = 'En attente';
  private static final String DECISION_ACCEPTE = 'Accepté';
  private static final String DECISION_REFUSE = 'Refusé';
  private static final String TRACK_LMD = 'LMD';
  private static final String TRACK_INGENIEUR = 'INGENIEUR';
  private static final String TRACK_BOTH = 'BOTH';
  private static final String FIXED_TEACHER_APPROVAL_EMAIL = 'youcefdabouz013@gmail.com';

  @TestVisible
  private static List<Messaging.SingleEmailMessage> sentEmailsInTest = new List<Messaging.SingleEmailMessage>();

  private without sharing class SubjectDecisionAccess {
    public Map<Id, String> findResponsibleTracksByUserIds(Set<Id> userIds) {
      Map<Id, String> tracksByUser = new Map<Id, String>();
      if (userIds == null || userIds.isEmpty()) {
        return tracksByUser;
      }
      List<Responsable_c__c> rows = Database.queryWithBinds(
        'SELECT User__c, Type_responsable__c ' +
          'FROM Responsable_c__c ' +
          'WHERE User__c IN :userIds ' +
          'ORDER BY CreatedDate DESC',
        new Map<String, Object>{ 'userIds' => userIds },
        AccessLevel.SYSTEM_MODE
      );
      for (Responsable_c__c resp : rows) {
        if (resp.User__c != null && !tracksByUser.containsKey(resp.User__c)) {
          tracksByUser.put(resp.User__c, resp.Type_responsable__c);
        }
      }
      return tracksByUser;
    }

    public List<Sujet_PFE__c> findPendingTeacherSubjects(String callerTrack) {
      Set<String> allowedPaths = new Set<String>{ callerTrack, TRACK_BOTH };
      return Database.queryWithBinds(
        'SELECT Id, Name, Description__c, Date_de_proposition__c, ' +
          'Statut__c, Validation_Encadrant__c, Encadrant__r.Name, ' +
          'Type_de_proposition__c, Study_Path__c, Specialites_LMD__c, ' +
          'Specialites_INGENIEUR__c, D_cision_responsable__c, ' +
          'Decision_Responsable_2__c, Date_d_cision__c, ' +
          'Decision_prise_par__c, Commentaire_responsable__c ' +
          'FROM Sujet_PFE__c ' +
          'WHERE Statut__c = :pendingStatus ' +
          'AND Type_de_proposition__c = :teacherType ' +
          'AND Study_Path__c IN :allowedPaths ' +
          'ORDER BY Date_de_proposition__c DESC, CreatedDate DESC ' +
          'LIMIT 200',
        new Map<String, Object>{
          'pendingStatus' => STATUT_EN_ATTENTE,
          'teacherType' => TYPE_ENSEIGNANT,
          'allowedPaths' => allowedPaths
        },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Sujet_PFE__c> findReviewedTeacherSubjects(String callerTrack) {
      Set<String> allowedPaths = new Set<String>{ callerTrack, TRACK_BOTH };
      Set<String> targetStatuses = new Set<String>{
        STATUT_EN_ATTENTE,
        STATUT_REFUSE
      };
      return Database.queryWithBinds(
        'SELECT Id, Name, Description__c, Date_de_proposition__c, ' +
          'Statut__c, Validation_Encadrant__c, Encadrant__r.Name, ' +
          'Type_de_proposition__c, Study_Path__c, Specialites_LMD__c, ' +
          'Specialites_INGENIEUR__c, D_cision_responsable__c, ' +
          'Decision_Responsable_2__c, Date_d_cision__c, ' +
          'Decision_prise_par__c, Commentaire_responsable__c ' +
          'FROM Sujet_PFE__c ' +
          'WHERE Statut__c IN :targetStatuses ' +
          'AND Type_de_proposition__c = :teacherType ' +
          'AND Study_Path__c IN :allowedPaths ' +
          'ORDER BY Date_d_cision__c DESC NULLS LAST, Date_de_proposition__c DESC, CreatedDate DESC ' +
          'LIMIT 200',
        new Map<String, Object>{
          'targetStatuses' => targetStatuses,
          'teacherType' => TYPE_ENSEIGNANT,
          'allowedPaths' => allowedPaths
        },
        AccessLevel.SYSTEM_MODE
      );
    }

    public Sujet_PFE__c lockSubjectForDecision(Id sujetId) {
      if (sujetId == null) {
        return null;
      }
      List<Sujet_PFE__c> rows = Database.queryWithBinds(
        'SELECT Id, Name, Statut__c, Type_de_proposition__c, Study_Path__c, ' +
          'Encadrant__c, Encadrant__r.Utilisateur_Salesforce__c, ' +
          'Encadrant__r.Prenom__c, Encadrant__r.Nom__c, Encadrant__r.Name, ' +
          'D_cision_responsable__c, Decision_Responsable_2__c, ' +
          'Date_d_cision__c, Decision_prise_par__c, Commentaire_responsable__c ' +
          'FROM Sujet_PFE__c ' +
          'WHERE Id = :sujetId ' +
          'LIMIT 1 ' +
          'FOR UPDATE',
        new Map<String, Object>{ 'sujetId' => sujetId },
        AccessLevel.SYSTEM_MODE
      );
      return rows.isEmpty() ? null : rows[0];
    }

    public void updateSubject(Sujet_PFE__c subject) {
      Database.update(subject, AccessLevel.SYSTEM_MODE);
    }

    public void insertNotification(Notification__c notif) {
      Database.insert(notif, AccessLevel.SYSTEM_MODE);
    }
  }

  @AuraEnabled
  public static List<Sujet_PFE__c> getPropositionsEnAttente() {
    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      throw new MetierException('Acces refuse aux sujets PFE.');
    }

    SubjectDecisionAccess access = new SubjectDecisionAccess();
    String callerTrack = requireResponsibleTrack(access);
    List<Sujet_PFE__c> candidates = access.findPendingTeacherSubjects(
      callerTrack
    );

    Set<Id> firstDeciderIds = new Set<Id>();
    for (Sujet_PFE__c s : candidates) {
      if (s.Decision_prise_par__c != null) {
        firstDeciderIds.add(s.Decision_prise_par__c);
      }
    }
    Map<Id, String> deciderTracks = access.findResponsibleTracksByUserIds(
      firstDeciderIds
    );

    List<Sujet_PFE__c> eligible = new List<Sujet_PFE__c>();
    Id currentUserId = UserInfo.getUserId();
    for (Sujet_PFE__c s : candidates) {
      if (s.Study_Path__c == TRACK_BOTH && s.Decision_prise_par__c != null) {
        String firstTrack = deciderTracks.get(s.Decision_prise_par__c);
        if (
          s.Decision_prise_par__c == currentUserId ||
          firstTrack == callerTrack
        ) {
          continue;
        }
      }
      eligible.add(s);
    }

    return (List<Sujet_PFE__c>) Security.stripInaccessible(
        AccessType.READABLE,
        eligible
      )
      .getRecords();
  }

  @AuraEnabled
  public static List<Sujet_PFE__c> getSujetsTraites() {
    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      throw new MetierException('Acces refuse aux sujets PFE.');
    }

    SubjectDecisionAccess access = new SubjectDecisionAccess();
    String callerTrack = requireResponsibleTrack(access);
    List<Sujet_PFE__c> candidates = access.findReviewedTeacherSubjects(
      callerTrack
    );

    Set<Id> firstDeciderIds = new Set<Id>();
    for (Sujet_PFE__c s : candidates) {
      if (s.Decision_prise_par__c != null) {
        firstDeciderIds.add(s.Decision_prise_par__c);
      }
    }
    Map<Id, String> deciderTracks = access.findResponsibleTracksByUserIds(
      firstDeciderIds
    );

    List<Sujet_PFE__c> reviewed = new List<Sujet_PFE__c>();
    Id currentUserId = UserInfo.getUserId();
    for (Sujet_PFE__c s : candidates) {
      if (s.Statut__c == STATUT_REFUSE) {
        reviewed.add(s);
      } else if (
        s.Statut__c == STATUT_EN_ATTENTE &&
        s.Study_Path__c == TRACK_BOTH &&
        s.Decision_prise_par__c != null
      ) {
        String firstTrack = deciderTracks.get(s.Decision_prise_par__c);
        if (
          s.Decision_prise_par__c == currentUserId ||
          firstTrack == callerTrack
        ) {
          reviewed.add(s);
        }
      }
    }

    return (List<Sujet_PFE__c>) Security.stripInaccessible(
        AccessType.READABLE,
        reviewed
      )
      .getRecords();
  }

  @AuraEnabled
  public static Map<String, Object> accepterSujet(
    Id sujetId,
    String commentaire
  ) {
    return processDecision(sujetId, DECISION_ACCEPTE, commentaire);
  }

  @AuraEnabled
  public static Map<String, Object> refuserSujet(
    Id sujetId,
    String commentaire
  ) {
    return processDecision(sujetId, DECISION_REFUSE, commentaire);
  }

  public static Boolean peutDecider() {
    if (!Schema.sObjectType.Responsable_c__c.isAccessible()) {
      return false;
    }
    SubjectDecisionAccess access = new SubjectDecisionAccess();
    String track = access.findResponsibleTracksByUserIds(
        new Set<Id>{ UserInfo.getUserId() }
      )
      .get(UserInfo.getUserId());
    return track == TRACK_LMD || track == TRACK_INGENIEUR;
  }

  private static Map<String, Object> processDecision(
    Id sujetId,
    String decision,
    String commentaire
  ) {
    Map<String, Object> res = new Map<String, Object>();
    try {
      if (
        !Schema.sObjectType.Sujet_PFE__c.isUpdateable() ||
        !Schema.sObjectType.Sujet_PFE__c.fields.Statut__c.isUpdateable() ||
        !Schema.sObjectType.Sujet_PFE__c.fields.D_cision_responsable__c.isUpdateable() ||
        !Schema.sObjectType.Sujet_PFE__c.fields.Decision_Responsable_2__c.isUpdateable() ||
        !Schema.sObjectType.Sujet_PFE__c.fields.Decision_prise_par__c.isUpdateable() ||
        !Schema.sObjectType.Sujet_PFE__c.fields.Date_d_cision__c.isUpdateable() ||
        !Schema.sObjectType.Sujet_PFE__c.fields.Commentaire_responsable__c.isUpdateable()
      ) {
        throw new MetierException(
          'Permissions insuffisantes pour enregistrer une decision.'
        );
      }
      SubjectDecisionAccess access = new SubjectDecisionAccess();
      String callerTrack = requireResponsibleTrack(access);

      Sujet_PFE__c s = access.lockSubjectForDecision(sujetId);
      if (s == null || s.Type_de_proposition__c != TYPE_ENSEIGNANT) {
        throw new MetierException('Sujet enseignant introuvable.');
      }
      if (s.Statut__c != STATUT_EN_ATTENTE) {
        throw new MetierException('Ce sujet a deja ete traite.');
      }
      if (s.Study_Path__c != callerTrack && s.Study_Path__c != TRACK_BOTH) {
        throw new MetierException(
          'Vous n\'etes pas autorise a decider pour ce parcours.'
        );
      }

      if (s.Study_Path__c == TRACK_BOTH) {
        applyBothTrackDecision(s, callerTrack, decision, commentaire, access);
      } else {
        applySingleTrackDecision(s, callerTrack, decision, commentaire);
      }

      access.updateSubject(s);
      notifyTeacherDecision(s, callerTrack, commentaire, access);
      if (s.Statut__c == STATUT_DISPONIBLE) {
        sendTeacherApprovalEmail(s, callerTrack);
      } else if (s.Statut__c == STATUT_REFUSE) {
        sendTeacherRejectionEmail(s, callerTrack, commentaire);
      }
      res.put('ok', true);
      res.put('statut', s.Statut__c);
    } catch (Exception e) {
      res.put('ok', false);
      res.put('message', e.getMessage());
    }
    return res;
  }

  private static void applySingleTrackDecision(
    Sujet_PFE__c s,
    String callerTrack,
    String decision,
    String commentaire
  ) {
    if (
      s.Decision_prise_par__c != null ||
      s.D_cision_responsable__c == DECISION_ACCEPTE ||
      s.D_cision_responsable__c == DECISION_REFUSE
    ) {
      throw new MetierException('Ce sujet a deja ete traite.');
    }

    s.D_cision_responsable__c = decision;
    s.Decision_prise_par__c = UserInfo.getUserId();
    s.Date_d_cision__c = System.now();
    s.Commentaire_responsable__c = appendFormattedComment(
      s.Commentaire_responsable__c,
      callerTrack,
      commentaire
    );
    s.Statut__c = decision == DECISION_ACCEPTE
      ? STATUT_DISPONIBLE
      : STATUT_REFUSE;
  }

  private static void applyBothTrackDecision(
    Sujet_PFE__c s,
    String callerTrack,
    String decision,
    String commentaire,
    SubjectDecisionAccess access
  ) {
    Boolean isFirstDecisionPending =
      s.Decision_prise_par__c == null &&
      (String.isBlank(s.D_cision_responsable__c) ||
      s.D_cision_responsable__c == DECISION_EN_ATTENTE);

    if (isFirstDecisionPending) {
      s.D_cision_responsable__c = decision;
      s.Decision_prise_par__c = UserInfo.getUserId();
      s.Date_d_cision__c = System.now();
      s.Commentaire_responsable__c = appendFormattedComment(
        s.Commentaire_responsable__c,
        callerTrack,
        commentaire
      );
      s.Statut__c = decision == DECISION_REFUSE
        ? STATUT_REFUSE
        : STATUT_EN_ATTENTE;
      return;
    }

    Id firstDeciderId = s.Decision_prise_par__c;
    String firstTrack = firstDeciderId != null
      ? access.findResponsibleTracksByUserIds(new Set<Id>{ firstDeciderId })
          .get(firstDeciderId)
      : null;

    if (firstDeciderId == UserInfo.getUserId() || firstTrack == callerTrack) {
      throw new MetierException(
        'Votre parcours a deja enregistre sa decision pour ce sujet.'
      );
    }
    if (
      String.isNotBlank(s.Decision_Responsable_2__c) &&
      s.Decision_Responsable_2__c != DECISION_EN_ATTENTE
    ) {
      throw new MetierException(
        'Les deux decisions ont deja ete enregistrees.'
      );
    }

    s.Decision_Responsable_2__c = decision;
    s.Commentaire_responsable__c = appendFormattedComment(
      s.Commentaire_responsable__c,
      callerTrack,
      commentaire
    );

    if (
      decision == DECISION_REFUSE ||
      s.D_cision_responsable__c == DECISION_REFUSE
    ) {
      s.Statut__c = STATUT_REFUSE;
    } else if (
      decision == DECISION_ACCEPTE &&
      s.D_cision_responsable__c == DECISION_ACCEPTE
    ) {
      s.Statut__c = STATUT_DISPONIBLE;
    } else {
      s.Statut__c = STATUT_EN_ATTENTE;
    }
  }

  private static String requireResponsibleTrack(SubjectDecisionAccess access) {
    if (!Schema.sObjectType.Responsable_c__c.isAccessible()) {
      throw new MetierException('Acces refuse aux profils Responsable.');
    }
    Id userId = UserInfo.getUserId();
    String track = access.findResponsibleTracksByUserIds(new Set<Id>{ userId })
      .get(userId);
    if (track != TRACK_LMD && track != TRACK_INGENIEUR) {
      throw new MetierException(
        'Aucun responsable LMD ou INGENIEUR valide associe a votre compte.'
      );
    }
    return track;
  }

  private static String appendFormattedComment(
    String existingComment,
    String authorTrack,
    String newComment
  ) {
    if (String.isBlank(newComment)) {
      return existingComment;
    }
    String block =
      '[Responsable ' +
      authorTrack +
      ']\nCommentaire : ' +
      newComment.trim();
    if (String.isBlank(existingComment)) {
      return block;
    }
    return existingComment.trim() + '\n\n' + block;
  }

  private static void notifyTeacherDecision(
    Sujet_PFE__c s,
    String callerTrack,
    String commentaire,
    SubjectDecisionAccess access
  ) {
    Id recipientUserId = (s.Encadrant__c != null &&
      s.Encadrant__r != null)
      ? s.Encadrant__r.Utilisateur_Salesforce__c
      : null;
    if (recipientUserId == null) {
      return;
    }

    String title;
    String message;
    if (s.Statut__c == STATUT_DISPONIBLE) {
      title = 'Sujet PFE approuvé et publié';
      if (s.Study_Path__c == TRACK_BOTH) {
        message =
          'Votre sujet PFE "' +
          s.Name +
          '" a reçu les deux approbations (LMD et INGENIEUR) et est désormais publié (Disponible).';
      } else {
        message =
          'Le responsable ' +
          callerTrack +
          ' a approuvé et publié votre sujet PFE "' +
          s.Name +
          '" (Disponible).';
      }
    } else if (
      s.Statut__c == STATUT_EN_ATTENTE &&
      s.Study_Path__c == TRACK_BOTH
    ) {
      String otherTrack = callerTrack == TRACK_LMD
        ? TRACK_INGENIEUR
        : TRACK_LMD;
      title = 'Première approbation enregistrée';
      message =
        'Le responsable ' +
        callerTrack +
        ' a approuvé votre sujet PFE "' +
        s.Name +
        '". Le sujet reste En attente de l\'approbation du responsable ' +
        otherTrack +
        '.';
    } else if (s.Statut__c == STATUT_REFUSE) {
      title = 'Sujet PFE refusé';
      message =
        'Le responsable ' +
        callerTrack +
        ' a refusé votre sujet PFE "' +
        s.Name +
        '".' +
        (String.isNotBlank(commentaire)
          ? ' Motif : ' + commentaire.trim()
          : '');
    } else {
      return;
    }

    try {
      access.insertNotification(
        new Notification__c(
          Destinataire__c = recipientUserId,
          Titre__c = title,
          Message__c = message,
          Date_Notification__c = System.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet',
          Lien_Record__c = '/plateformePfe/my-pfe-subjects?recordId=' + s.Id
        )
      );
    } catch (DmlException ex) {
      System.debug(
        'Notification insert skipped for subject ' +
          s.Id +
          ': ' +
          ex.getMessage()
      );
    }
  }

  private static void sendTeacherApprovalEmail(
    Sujet_PFE__c s,
    String callerTrack
  ) {
    sendEmailSafely(
      buildTeacherApprovalEmail(s, callerTrack),
      s != null ? s.Id : null,
      'Approval'
    );
  }

  private static void sendTeacherRejectionEmail(
    Sujet_PFE__c s,
    String callerTrack,
    String commentaire
  ) {
    sendEmailSafely(
      buildTeacherRejectionEmail(s, callerTrack, commentaire),
      s != null ? s.Id : null,
      'Rejection'
    );
  }

  private static void sendEmailSafely(
    Messaging.SingleEmailMessage mail,
    Id subjectId,
    String contextLabel
  ) {
    if (mail == null) {
      return;
    }
    try {
      if (Test.isRunningTest()) {
        sentEmailsInTest.add(mail);
      }
      Messaging.SendEmailResult[] results = Messaging.sendEmail(
        new List<Messaging.SingleEmailMessage>{ mail },
        false
      );
      if (results != null && !results.isEmpty() && !results[0].isSuccess()) {
        List<Messaging.SendEmailError> errs = results[0].getErrors();
        String errMsg = (errs != null && !errs.isEmpty())
          ? errs[0].getMessage()
          : 'Unknown email error';
        System.debug(
          contextLabel +
            ' email failed for subject ' +
            subjectId +
            ': ' +
            errMsg
        );
      }
    } catch (Exception ex) {
      System.debug(
        contextLabel +
          ' email exception for subject ' +
          subjectId +
          ': ' +
          ex.getMessage()
      );
    }
  }

  @TestVisible
  private static Messaging.SingleEmailMessage buildTeacherRejectionEmail(
    Sujet_PFE__c s,
    String callerTrack,
    String commentaire
  ) {
    if (s == null || s.Encadrant__c == null || s.Encadrant__r == null) {
      System.debug('Rejection email skipped: missing related teacher record.');
      return null;
    }

    String teacherName = resolveTeacherFullName(s.Encadrant__r);
    if (String.isBlank(teacherName)) {
      System.debug(
        'Rejection email skipped for subject ' +
          s.Id +
          ': missing teacher name.'
      );
      return null;
    }

    String subjectTitle = String.isNotBlank(s.Name) ? s.Name : 'Sujet PFE';
    String studyPath = String.isNotBlank(s.Study_Path__c)
      ? s.Study_Path__c
      : callerTrack;
    String otherTrack = callerTrack == TRACK_LMD ? TRACK_INGENIEUR : TRACK_LMD;

    String body = 'Bonjour ' + teacherName + ',\n\n';
    if (studyPath == TRACK_BOTH) {
      Boolean hadPriorApproval =
        s.D_cision_responsable__c == DECISION_ACCEPTE &&
        s.Decision_Responsable_2__c == DECISION_REFUSE;
      if (hadPriorApproval) {
        body +=
          'Nous vous informons que, bien que le Responsable ' +
          otherTrack +
          ' ait précédemment approuvé votre sujet PFE "' +
          subjectTitle +
          '" (parcours ciblé : BOTH), le Responsable ' +
          callerTrack +
          ' a refusé ce sujet. Le sujet est donc définitivement refusé.\n\n';
      } else {
        body +=
          'Nous vous informons que le Responsable ' +
          callerTrack +
          ' a refusé votre sujet PFE "' +
          subjectTitle +
          '" (parcours ciblé : BOTH — LMD et INGENIEUR). Ce refus entraîne le rejet global du sujet.\n\n';
      }
    } else {
      body +=
        'Nous vous informons que le Responsable ' +
        callerTrack +
        ' a refusé votre sujet PFE "' +
        subjectTitle +
        '" (parcours ciblé : ' +
        studyPath +
        ').\n\n';
    }

    body +=
      'Parcours concerné par le refus : Responsable ' +
      callerTrack +
      '\n';
    body += 'Statut final : Refusé\n\n';
    if (String.isNotBlank(commentaire)) {
      body += 'Motif du refus :\n' + commentaire.trim() + '\n\n';
    }
    body +=
      'Nous vous remercions pour votre implication et restons à votre disposition pour toute précision.\n\n' +
      'Cordialement,\nL\'équipe PFE';

    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
    mail.setToAddresses(new List<String>{ FIXED_TEACHER_APPROVAL_EMAIL });
    mail.setSubject('Résultat de votre sujet PFE : refusé - ' + subjectTitle);
    mail.setPlainTextBody(body);
    mail.setSaveAsActivity(false);
    return mail;
  }

  @TestVisible
  private static Messaging.SingleEmailMessage buildTeacherApprovalEmail(
    Sujet_PFE__c s,
    String callerTrack
  ) {
    if (s == null || s.Encadrant__c == null || s.Encadrant__r == null) {
      System.debug('Approval email skipped: missing related teacher record.');
      return null;
    }

    String teacherName = resolveTeacherFullName(s.Encadrant__r);
    if (String.isBlank(teacherName)) {
      System.debug(
        'Approval email skipped for subject ' + s.Id + ': missing teacher name.'
      );
      return null;
    }

    String subjectTitle = String.isNotBlank(s.Name) ? s.Name : 'Sujet PFE';
    String studyPath = String.isNotBlank(s.Study_Path__c)
      ? s.Study_Path__c
      : callerTrack;
    Datetime approvalDt = s.Study_Path__c == TRACK_BOTH
      ? System.now()
      : (s.Date_d_cision__c != null ? s.Date_d_cision__c : System.now());
    String formattedDate = approvalDt.format('dd/MM/yyyy HH:mm');

    String body = 'Bonjour ' + teacherName + ',\n\n';
    if (studyPath == TRACK_BOTH) {
      body +=
        'Félicitations ! Votre sujet PFE "' +
        subjectTitle +
        '" (parcours ciblé : BOTH — LMD et INGENIEUR) a reçu les deux validations requises des responsables LMD et INGENIEUR.\n\n' +
        'Parcours approuvés : LMD et INGENIEUR\n' +
        'Statut final : Disponible (publié officiellement aux étudiants des deux parcours)\n' +
        'Date d\'approbation finale : ' +
        formattedDate +
        '\n\n' +
        'Votre sujet est désormais visible et sélectionnable par les étudiants éligibles des filières LMD et INGENIEUR.\n\n';
    } else if (studyPath == TRACK_INGENIEUR) {
      body +=
        'Félicitations ! Votre sujet PFE "' +
        subjectTitle +
        '" (parcours ciblé : INGENIEUR) a été approuvé par le Responsable INGENIEUR.\n\n' +
        'Parcours approuvé : INGENIEUR\n' +
        'Statut final : Disponible (publié officiellement)\n' +
        'Date d\'approbation : ' +
        formattedDate +
        '\n\n' +
        'Votre sujet est désormais disponible pour les étudiants de la filière INGENIEUR correspondant aux spécialités ciblées.\n\n';
    } else {
      body +=
        'Félicitations ! Votre sujet PFE "' +
        subjectTitle +
        '" (parcours ciblé : LMD) a été approuvé par le Responsable LMD.\n\n' +
        'Parcours approuvé : LMD\n' +
        'Statut final : Disponible (publié officiellement)\n' +
        'Date d\'approbation : ' +
        formattedDate +
        '\n\n' +
        'Votre sujet est désormais disponible pour les étudiants de la filière LMD correspondant aux spécialités ciblées.\n\n';
    }
    body += 'Cordialement,\nL\'équipe PFE';

    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
    mail.setToAddresses(new List<String>{ FIXED_TEACHER_APPROVAL_EMAIL });
    mail.setSubject('Validation de votre sujet PFE : ' + subjectTitle);
    mail.setPlainTextBody(body);
    mail.setSaveAsActivity(false);
    return mail;
  }

  private static String resolveTeacherFullName(Enseignant__c ens) {
    if (ens == null) {
      return null;
    }
    List<String> parts = new List<String>();
    if (String.isNotBlank(ens.Prenom__c)) {
      parts.add(ens.Prenom__c.trim());
    }
    if (String.isNotBlank(ens.Nom__c)) {
      parts.add(ens.Nom__c.trim());
    }
    if (!parts.isEmpty()) {
      return String.join(parts, ' ');
    }
    return String.isNotBlank(ens.Name) ? ens.Name.trim() : null;
  }
}
