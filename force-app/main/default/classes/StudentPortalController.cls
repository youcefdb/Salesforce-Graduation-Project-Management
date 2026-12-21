public with sharing class StudentPortalController {
  public class StudentDashboardDTO {
    @AuraEnabled
    public String studentName;
    @AuraEnabled
    public String studentType;
    @AuraEnabled
    public String matricule;
    @AuraEnabled
    public String specialty;
    @AuraEnabled
    public Integer myProposalsCount;
    @AuraEnabled
    public Integer availableSubjectsCount;
    @AuraEnabled
    public Integer unreadNotificationsCount;
    @AuraEnabled
    public Boolean hasActivePfe;
    @AuraEnabled
    public String activePfeTitle;
    @AuraEnabled
    public String activePfeStatus;
    @AuraEnabled
    public String supervisorName;
    @AuraEnabled
    public List<String> warnings;

    public StudentDashboardDTO() {
      this.myProposalsCount = 0;
      this.availableSubjectsCount = 0;
      this.unreadNotificationsCount = 0;
      this.hasActivePfe = false;
      this.warnings = new List<String>();
    }
  }

  public class AvailableSubjectItem {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String title;
    @AuraEnabled
    public String description;
    @AuraEnabled
    public String objectives;
    @AuraEnabled
    public String technologies;
    @AuraEnabled
    public String specialty;
    @AuraEnabled
    public String supervisorName;
    @AuraEnabled
    public String status;
  }

  public class StudentProposalItem {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String title;
    @AuraEnabled
    public String description;
    @AuraEnabled
    public Date submissionDate;
    @AuraEnabled
    public String decision;
    @AuraEnabled
    public String comment;
  }

  public class StudentPfeDTO {
    @AuraEnabled
    public Boolean hasActivePfe;
    @AuraEnabled
    public String pfeTitle;
    @AuraEnabled
    public String pfeStatus;
    @AuraEnabled
    public String groupName;
    @AuraEnabled
    public String supervisorName;
    @AuraEnabled
    public Date startDate;
    @AuraEnabled
    public Date expectedEndDate;
    @AuraEnabled
    public List<StudentProposalItem> myProposals;
    @AuraEnabled
    public List<AvailableSubjectItem> availableSubjects;
    @AuraEnabled
    public List<String> warnings;

    public StudentPfeDTO() {
      this.hasActivePfe = false;
      this.myProposals = new List<StudentProposalItem>();
      this.availableSubjects = new List<AvailableSubjectItem>();
      this.warnings = new List<String>();
    }
  }

  public class TeacherSubjectEligibility {
    public Boolean isEligible { get; private set; }
    public Set<String> studyPaths { get; private set; }
    public String specialtyField { get; private set; }
    public String canonicalSpecialty { get; private set; }
    public String whereClause { get; private set; }
    public Map<String, Object> bindMap { get; private set; }

    public TeacherSubjectEligibility() {
      this.isEligible = false;
      this.studyPaths = new Set<String>();
      this.bindMap = new Map<String, Object>();
    }
  }

  public static TeacherSubjectEligibility buildTeacherSubjectEligibility(
    Etudiant__c student
  ) {
    TeacherSubjectEligibility eligibility = new TeacherSubjectEligibility();
    if (student == null) {
      return eligibility;
    }

    String studentPath = student.isSet('Type_Etudiant__c')
      ? student.Type_Etudiant__c
      : null;
    Sp_cialit__c spec = student.getPopulatedFieldsAsMap()
        .containsKey('Sp_cialit__r')
      ? (Sp_cialit__c) student.getSObject('Sp_cialit__r')
      : null;
    String rawSpecialty = (spec != null &&
      spec.isSet('Name') &&
      String.isNotBlank(spec.Name))
      ? spec.Name.trim()
      : null;

    if (String.isBlank(rawSpecialty)) {
      return eligibility;
    }

    String canonicalSpecialty = rawSpecialty == 'Software Engineer'
      ? 'Software Engineering'
      : rawSpecialty;

    if (studentPath == 'Master') {
      eligibility.studyPaths = new Set<String>{ 'LMD', 'BOTH' };
      eligibility.specialtyField = 'Specialites_LMD__c';
    } else if (studentPath == 'Ingenieur') {
      eligibility.studyPaths = new Set<String>{ 'INGENIEUR', 'BOTH' };
      eligibility.specialtyField = 'Specialites_INGENIEUR__c';
    } else {
      return eligibility;
    }

    eligibility.isEligible = true;
    eligibility.canonicalSpecialty = canonicalSpecialty;
    eligibility.whereClause =
      'Statut__c = :availableStatus ' +
      'AND Type_de_proposition__c = :teacherType ' +
      'AND Study_Path__c IN :studyPaths ' +
      'AND ' +
      eligibility.specialtyField +
      ' INCLUDES (:canonicalSpecialty)';
    eligibility.bindMap = new Map<String, Object>{
      'availableStatus' => 'Disponible',
      'teacherType' => 'Enseignant',
      'studyPaths' => eligibility.studyPaths,
      'canonicalSpecialty' => eligibility.canonicalSpecialty
    };
    return eligibility;
  }

  private without sharing class StudentReader {
    public List<Etudiant__c> findStudent(Id userId) {
      return Database.queryWithBinds(
        'SELECT Id, Prenom__c, Nom__c, Type_Etudiant__c, Matricule__c, ' +
          'Sp_cialit__c, Sp_cialit__r.Name ' +
          'FROM Etudiant__c ' +
          'WHERE Utilisateur_Salesforce__c = :userId ' +
          'ORDER BY CreatedDate DESC ' +
          'LIMIT 1',
        new Map<String, Object>{ 'userId' => userId },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<PFE__c> findStudentPfe(Id studentId) {
      return [
        SELECT
          Id,
          Name,
          Statut__c,
          Date_Debut__c,
          Date_Fin_Prevue__c,
          Sujet__c,
          Sujet__r.Name,
          Sujet_PFE__c,
          Sujet_PFE__r.Name,
          Groupe__c,
          Groupe__r.Name,
          Groupe__r.Name__c,
          Encadrant__c,
          Encadrant__r.Name,
          Encadrant__r.Prenom__c,
          Encadrant__r.Nom__c
        FROM PFE__c
        WHERE Etudiant__c = :studentId OR Groupe__r.Chef_equipe__c = :studentId
        ORDER BY CreatedDate DESC
        LIMIT 1
      ];
    }

    public List<proposition_sujet__c> findStudentProposals(Id studentId) {
      return [
        SELECT
          Id,
          Name,
          Description__c,
          Date_Proposition__c,
          Decision_Responsable__c,
          Commentaire_Decision__c
        FROM proposition_sujet__c
        WHERE Etudiant_Propose__c = :studentId
        ORDER BY Date_Proposition__c DESC NULLS LAST, CreatedDate DESC
        LIMIT 50
      ];
    }

    public Integer countStudentProposals(Id studentId) {
      return [
        SELECT COUNT()
        FROM proposition_sujet__c
        WHERE Etudiant_Propose__c = :studentId
      ];
    }

    public Integer countAvailableSubjects(Etudiant__c student) {
      TeacherSubjectEligibility eligibility = buildTeacherSubjectEligibility(
        student
      );
      if (!eligibility.isEligible) {
        return 0;
      }
      return Database.countQueryWithBinds(
        'SELECT COUNT() FROM Sujet_PFE__c WHERE ' + eligibility.whereClause,
        eligibility.bindMap,
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Sujet_PFE__c> findAvailableSubjects(Etudiant__c student) {
      TeacherSubjectEligibility eligibility = buildTeacherSubjectEligibility(
        student
      );
      if (!eligibility.isEligible) {
        return new List<Sujet_PFE__c>();
      }
      return Database.queryWithBinds(
        'SELECT Id, Name, Description__c, Objectifs_du_sujet__c, ' +
          'Technologies_utilisees__c, Specialite__c, Study_Path__c, ' +
          'Specialites_LMD__c, Specialites_INGENIEUR__c, Statut__c, ' +
          'Encadrant__c, Encadrant__r.Name, Encadrant__r.Prenom__c, Encadrant__r.Nom__c ' +
          'FROM Sujet_PFE__c ' +
          'WHERE ' +
          eligibility.whereClause +
          ' ' +
          'ORDER BY CreatedDate DESC ' +
          'LIMIT 50',
        eligibility.bindMap,
        AccessLevel.SYSTEM_MODE
      );
    }

    public Integer countUnreadNotifications(Id userId) {
      return [
        SELECT COUNT()
        FROM Notification__c
        WHERE Destinataire__c = :userId AND Lu__c = FALSE
      ];
    }
  }

  private static Etudiant__c requireStudent() {
    if (!Schema.sObjectType.Etudiant__c.isAccessible()) {
      throw new AuraHandledException(
        'You do not have permission to access Student records.'
      );
    }
    List<Etudiant__c> raw = new StudentReader()
      .findStudent(UserInfo.getUserId());
    SObjectAccessDecision dec = Security.stripInaccessible(
      AccessType.READABLE,
      raw
    );
    List<Etudiant__c> students = (List<Etudiant__c>) dec.getRecords();
    if (students.isEmpty()) {
      throw new AuraHandledException(
        'No Student record is linked to your account.'
      );
    }
    return students[0];
  }

  @AuraEnabled(cacheable=true)
  public static StudentDashboardDTO getStudentDashboardData() {
    Etudiant__c s = requireStudent();
    Id userId = UserInfo.getUserId();
    StudentDashboardDTO dto = new StudentDashboardDTO();
    dto.studentName = joinName(
      s.isSet('Prenom__c') ? s.Prenom__c : null,
      s.isSet('Nom__c') ? s.Nom__c : null
    );
    if (String.isBlank(dto.studentName)) {
      dto.studentName = UserInfo.getName();
    }
    dto.studentType = s.isSet('Type_Etudiant__c') ? s.Type_Etudiant__c : null;
    dto.matricule = s.isSet('Matricule__c') ? s.Matricule__c : null;
    Sp_cialit__c spec = s.getPopulatedFieldsAsMap().containsKey('Sp_cialit__r')
      ? (Sp_cialit__c) s.getSObject('Sp_cialit__r')
      : null;
    String lookupSpecialty = (spec != null &&
      spec.isSet('Name') &&
      String.isNotBlank(spec.Name))
      ? spec.Name
      : null;
    dto.specialty = lookupSpecialty;

    StudentReader reader = new StudentReader();

    if (!Schema.sObjectType.PFE__c.isAccessible()) {
      dto.warnings.add('You do not have permission to read PFE records.');
    } else {
      List<PFE__c> pfes = (List<PFE__c>) Security.stripInaccessible(
          AccessType.READABLE,
          reader.findStudentPfe(s.Id)
        )
        .getRecords();
      if (!pfes.isEmpty()) {
        PFE__c pfe = pfes[0];
        dto.hasActivePfe = true;
        dto.activePfeTitle = resolvePfeTitle(pfe);
        dto.activePfeStatus = pfe.isSet('Statut__c') ? pfe.Statut__c : null;
        Enseignant__c ens = pfe.getPopulatedFieldsAsMap()
            .containsKey('Encadrant__r')
          ? (Enseignant__c) pfe.getSObject('Encadrant__r')
          : null;
        if (ens != null) {
          dto.supervisorName = joinName(
            ens.isSet('Prenom__c') ? ens.Prenom__c : null,
            ens.isSet('Nom__c') ? ens.Nom__c : null
          );
        }
      }
    }

    if (!Schema.sObjectType.proposition_sujet__c.isAccessible()) {
      dto.warnings.add('You do not have permission to read subject proposals.');
    } else {
      dto.myProposalsCount = reader.countStudentProposals(s.Id);
    }

    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      dto.warnings.add(
        'You do not have permission to read available PFE subjects.'
      );
    } else {
      dto.availableSubjectsCount = reader.countAvailableSubjects(s);
    }

    if (!Schema.sObjectType.Notification__c.isAccessible()) {
      dto.warnings.add('You do not have permission to read Notifications.');
    } else {
      dto.unreadNotificationsCount = reader.countUnreadNotifications(userId);
    }

    return dto;
  }

  @AuraEnabled(cacheable=true)
  public static StudentPfeDTO getStudentPfeData() {
    Etudiant__c s = requireStudent();
    StudentPfeDTO dto = new StudentPfeDTO();
    StudentReader reader = new StudentReader();

    if (!Schema.sObjectType.PFE__c.isAccessible()) {
      dto.warnings.add('You do not have permission to read PFE records.');
    } else {
      List<PFE__c> pfes = (List<PFE__c>) Security.stripInaccessible(
          AccessType.READABLE,
          reader.findStudentPfe(s.Id)
        )
        .getRecords();
      if (!pfes.isEmpty()) {
        PFE__c pfe = pfes[0];
        dto.hasActivePfe = true;
        dto.pfeTitle = resolvePfeTitle(pfe);
        dto.pfeStatus = pfe.isSet('Statut__c') ? pfe.Statut__c : null;
        dto.startDate = pfe.isSet('Date_Debut__c') ? pfe.Date_Debut__c : null;
        dto.expectedEndDate = pfe.isSet('Date_Fin_Prevue__c')
          ? pfe.Date_Fin_Prevue__c
          : null;
        Groupe_PFE__c grp = pfe.getPopulatedFieldsAsMap()
            .containsKey('Groupe__r')
          ? (Groupe_PFE__c) pfe.getSObject('Groupe__r')
          : null;
        if (grp != null) {
          dto.groupName = (grp.isSet('Name__c') &&
            String.isNotBlank(grp.Name__c))
            ? grp.Name__c
            : grp.Name;
        }
        Enseignant__c ens = pfe.getPopulatedFieldsAsMap()
            .containsKey('Encadrant__r')
          ? (Enseignant__c) pfe.getSObject('Encadrant__r')
          : null;
        if (ens != null) {
          dto.supervisorName = joinName(
            ens.isSet('Prenom__c') ? ens.Prenom__c : null,
            ens.isSet('Nom__c') ? ens.Nom__c : null
          );
        }
      }
    }

    if (!Schema.sObjectType.proposition_sujet__c.isAccessible()) {
      dto.warnings.add(
        'You do not have permission to read your subject proposals.'
      );
    } else {
      List<proposition_sujet__c> props = (List<proposition_sujet__c>) Security.stripInaccessible(
          AccessType.READABLE,
          reader.findStudentProposals(s.Id)
        )
        .getRecords();
      for (proposition_sujet__c p : props) {
        StudentProposalItem item = new StudentProposalItem();
        item.id = p.Id;
        item.title = p.Name;
        item.description = p.isSet('Description__c') ? p.Description__c : null;
        item.submissionDate = p.isSet('Date_Proposition__c')
          ? p.Date_Proposition__c
          : null;
        item.decision = p.isSet('Decision_Responsable__c')
          ? p.Decision_Responsable__c
          : null;
        item.comment = p.isSet('Commentaire_Decision__c')
          ? p.Commentaire_Decision__c
          : null;
        dto.myProposals.add(item);
      }
    }

    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      dto.warnings.add(
        'You do not have permission to read available PFE subjects.'
      );
    } else {
      List<Sujet_PFE__c> subjects = (List<Sujet_PFE__c>) Security.stripInaccessible(
          AccessType.READABLE,
          reader.findAvailableSubjects(s)
        )
        .getRecords();
      for (Sujet_PFE__c subj : subjects) {
        AvailableSubjectItem item = new AvailableSubjectItem();
        item.id = subj.Id;
        item.title = subj.Name;
        item.description = subj.isSet('Description__c')
          ? subj.Description__c
          : null;
        item.objectives = subj.isSet('Objectifs_du_sujet__c')
          ? subj.Objectifs_du_sujet__c
          : null;
        item.technologies = subj.isSet('Technologies_utilisees__c')
          ? subj.Technologies_utilisees__c
          : null;
        item.specialty = subj.isSet('Specialite__c')
          ? subj.Specialite__c
          : null;
        item.status = subj.isSet('Statut__c') ? subj.Statut__c : null;
        Enseignant__c ens = (Enseignant__c) subj.getSObject('Encadrant__r');
        if (ens != null) {
          item.supervisorName = joinName(
            ens.isSet('Prenom__c') ? ens.Prenom__c : null,
            ens.isSet('Nom__c') ? ens.Nom__c : null
          );
          if (String.isBlank(item.supervisorName) && ens.isSet('Name')) {
            item.supervisorName = ens.Name;
          }
        }
        dto.availableSubjects.add(item);
      }
    }

    return dto;
  }

  private static String resolvePfeTitle(PFE__c pfe) {
    Map<String, Object> populated = pfe.getPopulatedFieldsAsMap();
    if (populated.containsKey('Sujet_PFE__r')) {
      SObject sujetPfe = pfe.getSObject('Sujet_PFE__r');
      if (
        sujetPfe != null && String.isNotBlank((String) sujetPfe.get('Name'))
      ) {
        return (String) sujetPfe.get('Name');
      }
    }
    if (populated.containsKey('Sujet__r')) {
      SObject subj = pfe.getSObject('Sujet__r');
      if (subj != null && String.isNotBlank((String) subj.get('Name'))) {
        return (String) subj.get('Name');
      }
    }
    return pfe.Name;
  }

  private static String joinName(String firstName, String lastName) {
    List<String> parts = new List<String>();
    if (String.isNotBlank(firstName)) {
      parts.add(firstName.trim());
    }
    if (String.isNotBlank(lastName)) {
      parts.add(lastName.trim());
    }
    return String.join(parts, ' ');
  }
}
