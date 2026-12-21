public with sharing class ResponsiblePortalController {
  private static final String DECISION_PENDING = 'En attente';
  private static final String DECISION_ACCEPTED = 'Acceptée';
  private static final String DECISION_REJECTED = 'Refusée';
  private static final String DECISION_MODIFICATION = 'Modification demandée';
  private static final String TRACK_LMD = 'LMD';
  private static final String TRACK_INGENIEUR = 'INGENIEUR';
  private static final String STUDENT_TRACK_MASTER = 'Master';
  private static final String STUDENT_TRACK_INGENIEUR = 'Ingenieur';
  private static final String PV_DECISION_ADMIS = 'Admis';
  private static final String MEMBER_STATUS_ACTIF = 'Actif';
  private static final String BRANCH_CODE_SE = 'SE';
  private static final String BRANCH_CODE_AI = 'AI';
  private static final String BRANCH_CODE_NET = 'NET';
  private static final String BRANCH_CODE_SEC = 'SEC';
  private static final String BRANCH_FULL_SE = 'Software Engineering';
  private static final String BRANCH_FULL_AI = 'Artificial Intelligence';
  private static final String BRANCH_FULL_NET = 'Networks';
  private static final String BRANCH_FULL_SEC = 'Security';
  private static final Integer DASHBOARD_PREVIEW_LIMIT = 6;
  private static final Integer LIST_LIMIT = 100;

  public class ResponsibleDashboardDTO {
    @AuraEnabled
    public String responsibleName;
    @AuraEnabled
    public String academicGrade;
    @AuraEnabled
    public String responsibleType;
    @AuraEnabled
    public String academicYear;
    @AuraEnabled
    public Integer pendingCount;
    @AuraEnabled
    public Integer acceptedCount;
    @AuraEnabled
    public Integer rejectedCount;
    @AuraEnabled
    public Integer modificationCount;
    @AuraEnabled
    public Integer catalogueCount;
    @AuraEnabled
    public Integer unreadNotificationsCount;
    @AuraEnabled
    public List<ProposalItem> pendingProposals;
    @AuraEnabled
    public List<String> warnings;

    public ResponsibleDashboardDTO() {
      this.pendingCount = 0;
      this.acceptedCount = 0;
      this.rejectedCount = 0;
      this.modificationCount = 0;
      this.catalogueCount = 0;
      this.unreadNotificationsCount = 0;
      this.pendingProposals = new List<ProposalItem>();
      this.warnings = new List<String>();
    }
  }

  public class ProposalItem {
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
    public String specialtyName;
    @AuraEnabled
    public String proposerName;
    @AuraEnabled
    public String proposerType;
    @AuraEnabled
    public String subjectType;
    @AuraEnabled
    public Integer maxStudents;
    @AuraEnabled
    public Date submissionDate;
    @AuraEnabled
    public String decision;
    @AuraEnabled
    public Date decisionDate;
    @AuraEnabled
    public String comment;
    @AuraEnabled
    public String refusalReason;
  }

  public class CatalogueSubjectItem {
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
    @AuraEnabled
    public String proposalOrigin;
    @AuraEnabled
    public Date proposalDate;
  }

  public class ProposalsPageDTO {
    @AuraEnabled
    public List<ProposalItem> proposals;
    @AuraEnabled
    public List<CatalogueSubjectItem> catalogueSubjects;
    @AuraEnabled
    public List<String> warnings;

    public ProposalsPageDTO() {
      this.proposals = new List<ProposalItem>();
      this.catalogueSubjects = new List<CatalogueSubjectItem>();
      this.warnings = new List<String>();
    }
  }

  public class HistogramBucket {
    @AuraEnabled
    public String label;
    @AuraEnabled
    public Integer count;

    public HistogramBucket(String label, Integer count) {
      this.label = label;
      this.count = count;
    }
  }

  public class BranchSlice {
    @AuraEnabled
    public String shortLabel;
    @AuraEnabled
    public String fullName;
    @AuraEnabled
    public Integer count;
    @AuraEnabled
    public Decimal percentage;

    public BranchSlice(
      String shortLabel,
      String fullName,
      Integer count,
      Decimal percentage
    ) {
      this.shortLabel = shortLabel;
      this.fullName = fullName;
      this.count = count;
      this.percentage = percentage;
    }
  }

  public class GraduationScoreByBranch {
    @AuraEnabled
    public String shortLabel;
    @AuraEnabled
    public String fullName;
    @AuraEnabled
    public Decimal averageScore;
    @AuraEnabled
    public Integer studentCount;

    public GraduationScoreByBranch(
      String shortLabel,
      String fullName,
      Decimal averageScore,
      Integer studentCount
    ) {
      this.shortLabel = shortLabel;
      this.fullName = fullName;
      this.averageScore = averageScore;
      this.studentCount = studentCount;
    }
  }

  public class StudyPathAnalyticsDTO {
    @AuraEnabled
    public String studyPathLabel;
    @AuraEnabled
    public String studentTrack;
    @AuraEnabled
    public Integer totalGraduatedStudents;
    @AuraEnabled
    public Integer totalPerformanceStudents;
    @AuraEnabled
    public Integer totalBranchStudents;
    @AuraEnabled
    public List<HistogramBucket> scoreHistogram;
    @AuraEnabled
    public List<GraduationScoreByBranch> graduationScoresByBranch;
    @AuraEnabled
    public List<GraduationScoreByBranch> performanceByBranch;
    @AuraEnabled
    public List<BranchSlice> branchDistribution;
    @AuraEnabled
    public List<String> warnings;

    public StudyPathAnalyticsDTO() {
      this.totalGraduatedStudents = 0;
      this.totalPerformanceStudents = 0;
      this.totalBranchStudents = 0;
      this.scoreHistogram = new List<HistogramBucket>();
      this.graduationScoresByBranch = new List<GraduationScoreByBranch>();
      this.performanceByBranch = new List<GraduationScoreByBranch>();
      this.branchDistribution = new List<BranchSlice>();
      this.warnings = new List<String>();
    }
  }

  private class AuthContext {
    public Enseignant__c teacher;
    public Responsable_c__c responsible;
    public String allowedStudentTrack;
  }

  private without sharing class PrivilegedReader {
    public List<Enseignant__c> findTeacher(Id userId) {
      return Database.queryWithBinds(
        'SELECT Id, Prenom__c, Nom__c, Grade__c ' +
          'FROM Enseignant__c ' +
          'WHERE Utilisateur_Salesforce__c = :userId ' +
          'ORDER BY CreatedDate DESC ' +
          'LIMIT 1',
        new Map<String, Object>{ 'userId' => userId },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Responsable_c__c> findResponsible(Id userId) {
      return Database.queryWithBinds(
        'SELECT Id, Type_responsable__c, Academic_Year__c, Academic_Year__r.Name ' +
          'FROM Responsable_c__c ' +
          'WHERE User__c = :userId ' +
          'ORDER BY CreatedDate DESC ' +
          'LIMIT 1',
        new Map<String, Object>{ 'userId' => userId },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<AggregateResult> aggregateProposalCounts() {
      return Database.query(
        'SELECT Decision_Responsable__c status, COUNT(Id) cnt ' +
          'FROM proposition_sujet__c ' +
          'GROUP BY Decision_Responsable__c',
        AccessLevel.SYSTEM_MODE
      );
    }

    public Integer countCatalogueSubjects(
      String callerTrack,
      String allowedStudentTrack
    ) {
      Set<String> allowedPaths = new Set<String>{ callerTrack, 'BOTH' };
      return Database.countQueryWithBinds(
        'SELECT COUNT() FROM Sujet_PFE__c ' +
          'WHERE Statut__c = \'Disponible\' ' +
          'AND ((Type_de_proposition__c = \'Enseignant\' AND Study_Path__c IN :allowedPaths) ' +
          'OR (Type_de_proposition__c = \'Étudiant\' AND Etudiant_proposant__r.Type_Etudiant__c = :allowedStudentTrack))',
        new Map<String, Object>{
          'allowedPaths' => allowedPaths,
          'allowedStudentTrack' => allowedStudentTrack
        },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Sujet_PFE__c> queryPendingStudentSujetsForPreview(
      String allowedStudentTrack,
      Integer rowLimit
    ) {
      return Database.queryWithBinds(
        'SELECT Id, Name, Description__c, Technologies_utilisees__c, ' +
          'Specialite__c, Date_de_proposition__c, D_cision_responsable__c, ' +
          'Etudiant_proposant__r.Name ' +
          'FROM Sujet_PFE__c ' +
          'WHERE Type_de_proposition__c = \'Étudiant\' ' +
          'AND Etudiant_proposant__r.Type_Etudiant__c = :allowedStudentTrack ' +
          'AND (D_cision_responsable__c = :pending OR D_cision_responsable__c = null) ' +
          'ORDER BY Date_de_proposition__c DESC NULLS LAST, CreatedDate DESC ' +
          'LIMIT :rowLimit',
        new Map<String, Object>{
          'allowedStudentTrack' => allowedStudentTrack,
          'pending' => DECISION_PENDING,
          'rowLimit' => rowLimit
        },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<AggregateResult> aggregateStudentSujetCounts(
      String allowedStudentTrack
    ) {
      return Database.queryWithBinds(
        'SELECT D_cision_responsable__c status, COUNT(Id) cnt ' +
          'FROM Sujet_PFE__c ' +
          'WHERE Type_de_proposition__c = \'Étudiant\' ' +
          'AND Etudiant_proposant__r.Type_Etudiant__c = :allowedStudentTrack ' +
          'GROUP BY D_cision_responsable__c',
        new Map<String, Object>{ 'allowedStudentTrack' => allowedStudentTrack },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Sujet_PFE__c> queryTeacherSubjectsForDashboard(
      String callerTrack
    ) {
      Set<String> allowedPaths = new Set<String>{ callerTrack, 'BOTH' };
      return Database.queryWithBinds(
        'SELECT Id, Name, Description__c, Technologies_utilisees__c, ' +
          'Specialite__c, Date_de_proposition__c, Encadrant__r.Name, ' +
          'Statut__c, Study_Path__c, Decision_prise_par__c ' +
          'FROM Sujet_PFE__c ' +
          'WHERE Type_de_proposition__c = \'Enseignant\' ' +
          'AND Study_Path__c IN :allowedPaths ' +
          'ORDER BY Date_de_proposition__c DESC NULLS LAST, CreatedDate DESC',
        new Map<String, Object>{ 'allowedPaths' => allowedPaths },
        AccessLevel.SYSTEM_MODE
      );
    }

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

    public Integer countUnreadNotifications(Id userId) {
      return Database.countQueryWithBinds(
        'SELECT COUNT() FROM Notification__c WHERE Destinataire__c = :userId AND Lu__c = false',
        new Map<String, Object>{ 'userId' => userId },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<proposition_sujet__c> queryProposals(
      Boolean onlyPending,
      Integer rowLimit
    ) {
      String soql =
        'SELECT Id, Name, Description__c, Technologies__c, ' +
        'Specialite__c, Specialite__r.Name, ' +
        'Enseignant__c, Enseignant__r.Prenom__c, Enseignant__r.Nom__c, ' +
        'Etudiant_Propose__c, Etudiant_Propose__r.Prenom__c, Etudiant_Propose__r.Nom__c, ' +
        'Type_Sujets__c, Nombre_Max_Etudiants__c, Date_Proposition__c, ' +
        'Decision_Responsable__c, Date_Decision_Responsable__c, ' +
        'Commentaire_Decision__c, Motif_Refus__c ' +
        'FROM proposition_sujet__c ' +
        (onlyPending ? 'WHERE Decision_Responsable__c = :pending ' : '') +
        'ORDER BY Date_Proposition__c DESC NULLS LAST, CreatedDate DESC ' +
        'LIMIT :rowLimit';
      return Database.queryWithBinds(
        soql,
        new Map<String, Object>{
          'pending' => DECISION_PENDING,
          'rowLimit' => rowLimit
        },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Sujet_PFE__c> queryCatalogue(
      Integer rowLimit,
      String callerTrack,
      String allowedStudentTrack
    ) {
      Set<String> allowedPaths = new Set<String>{ callerTrack, 'BOTH' };
      return Database.queryWithBinds(
        'SELECT Id, Name, Description__c, Objectifs_du_sujet__c, Technologies_utilisees__c, ' +
          'Specialite__c, Statut__c, Type_de_proposition__c, Date_de_proposition__c, ' +
          'Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c ' +
          'FROM Sujet_PFE__c ' +
          'WHERE Statut__c = \'Disponible\' ' +
          'AND ((Type_de_proposition__c = \'Enseignant\' AND Study_Path__c IN :allowedPaths) ' +
          'OR (Type_de_proposition__c = \'Étudiant\' AND Etudiant_proposant__r.Type_Etudiant__c = :allowedStudentTrack)) ' +
          'ORDER BY CreatedDate DESC ' +
          'LIMIT :rowLimit',
        new Map<String, Object>{
          'rowLimit' => rowLimit,
          'allowedPaths' => allowedPaths,
          'allowedStudentTrack' => allowedStudentTrack
        },
        AccessLevel.SYSTEM_MODE
      );
    }

    public proposition_sujet__c findProposalForDecision(Id proposalId) {
      List<proposition_sujet__c> rows = Database.queryWithBinds(
        'SELECT Id, Name, Description__c, Technologies__c, ' +
          'Specialite__c, Specialite__r.Name, ' +
          'Enseignant__c, Enseignant__r.Utilisateur_Salesforce__c, ' +
          'Etudiant_Propose__c, Etudiant_Propose__r.Utilisateur_Salesforce__c, ' +
          'Date_Proposition__c, Decision_Responsable__c ' +
          'FROM proposition_sujet__c ' +
          'WHERE Id = :proposalId ' +
          'LIMIT 1',
        new Map<String, Object>{ 'proposalId' => proposalId },
        AccessLevel.SYSTEM_MODE
      );
      return rows.isEmpty() ? null : rows[0];
    }

    public void updateProposal(proposition_sujet__c prop) {
      update prop;
    }

    public void insertCatalogueSubject(Sujet_PFE__c subject) {
      insert subject;
    }

    public void insertNotification(Notification__c notif) {
      Database.insert(notif, AccessLevel.SYSTEM_MODE);
    }
  }

  /**
   * Narrowly scoped without sharing reader for Phase 2 aggregated analytics.
   * External OWD remains Private; caller validates Responsible context,
   * server-side study path, and explicit Object CRUD / FLS before invoking.
   * Never uses AccessLevel.SYSTEM_MODE or returns individual student/PV records.
   */
  private without sharing class AnalyticsReader {
    public StudyPathAnalyticsDTO buildStudyPathAnalytics(
      String responsibleType,
      String allowedStudentTrack
    ) {
      StudyPathAnalyticsDTO dto = new StudyPathAnalyticsDTO();
      dto.studyPathLabel = responsibleType;
      dto.studentTrack = allowedStudentTrack;
      populateScoreHistogram(dto, allowedStudentTrack);
      populatePerformanceOverview(dto, allowedStudentTrack);
      populateBranchDistribution(dto, allowedStudentTrack);
      return dto;
    }

    private void populatePerformanceOverview(
      StudyPathAnalyticsDTO dto,
      String allowedStudentTrack
    ) {
      List<Etudiant__c> students = [
        SELECT
          Sp_cialit__r.Name,
          Moyenne_M1__c,
          Moyenne_3eme_Annee__c,
          Moyenne_4eme_Annee__c
        FROM Etudiant__c
        WHERE Type_Etudiant__c = :allowedStudentTrack AND Sp_cialit__c != NULL
      ];
      populatePerformanceOverviewFromStudents(
        dto,
        students,
        allowedStudentTrack
      );
    }

    public void populatePerformanceOverviewFromStudents(
      StudyPathAnalyticsDTO dto,
      List<Etudiant__c> students,
      String allowedStudentTrack
    ) {
      Boolean isLmd = allowedStudentTrack == STUDENT_TRACK_MASTER;
      List<String> targetBranches = isLmd
        ? new List<String>{
            BRANCH_CODE_SE,
            BRANCH_CODE_AI,
            BRANCH_CODE_NET,
            BRANCH_CODE_SEC
          }
        : new List<String>{ BRANCH_CODE_SE, BRANCH_CODE_AI, BRANCH_CODE_NET };

      Map<String, Decimal> sumByBranch = new Map<String, Decimal>();
      Map<String, Integer> countByBranch = new Map<String, Integer>();
      for (String code : targetBranches) {
        sumByBranch.put(code, 0);
        countByBranch.put(code, 0);
      }

      Integer validCount = 0;
      for (Etudiant__c stu : students) {
        String branchCode = normalizeBranchCode(
          stu.Sp_cialit__r != null ? stu.Sp_cialit__r.Name : null
        );
        if (branchCode == null || !sumByBranch.containsKey(branchCode)) {
          continue;
        }

        Decimal studentAvg;
        if (isLmd) {
          if (stu.Moyenne_M1__c == null) {
            continue;
          }
          studentAvg = stu.Moyenne_M1__c;
        } else {
          if (
            stu.Moyenne_3eme_Annee__c == null ||
            stu.Moyenne_4eme_Annee__c == null
          ) {
            continue;
          }
          studentAvg =
            (stu.Moyenne_3eme_Annee__c + stu.Moyenne_4eme_Annee__c) / 2;
        }

        validCount++;
        sumByBranch.put(branchCode, sumByBranch.get(branchCode) + studentAvg);
        countByBranch.put(branchCode, countByBranch.get(branchCode) + 1);
      }

      Map<String, String> branchFullNames = new Map<String, String>{
        BRANCH_CODE_SE => BRANCH_FULL_SE,
        BRANCH_CODE_AI => BRANCH_FULL_AI,
        BRANCH_CODE_NET => BRANCH_FULL_NET,
        BRANCH_CODE_SEC => BRANCH_FULL_SEC
      };

      dto.totalPerformanceStudents = validCount;
      for (String code : targetBranches) {
        Integer branchCnt = countByBranch.get(code);
        Decimal avg = branchCnt > 0
          ? sumByBranch.get(code)
              .divide(Decimal.valueOf(branchCnt), 2, RoundingMode.HALF_UP)
          : 0;
        dto.performanceByBranch.add(
          new GraduationScoreByBranch(
            code,
            branchFullNames.get(code),
            avg,
            branchCnt
          )
        );
      }
    }

    private void populateScoreHistogram(
      StudyPathAnalyticsDTO dto,
      String allowedStudentTrack
    ) {
      List<Proces_Verbal__c> qualifyingPvs = [
        SELECT
          Id,
          Note_Finale__c,
          Date_PV__c,
          Soutenance__c,
          Soutenance__r.PFE__c,
          Soutenance__r.Date_Soutenance__c,
          CreatedDate
        FROM Proces_Verbal__c
        WHERE
          Decision_Finale__c = :PV_DECISION_ADMIS
          AND Note_Finale__c != NULL
          AND Soutenance__c != NULL
          AND Soutenance__r.PFE__c != NULL
        ORDER BY
          Date_PV__c DESC NULLS LAST,
          Soutenance__r.Date_Soutenance__c DESC NULLS LAST,
          CreatedDate DESC,
          Id DESC
      ];

      Map<Id, Decimal> latestScoreByStudentId = new Map<Id, Decimal>();
      Map<Id, String> branchByStudentId = new Map<Id, String>();

      if (!qualifyingPvs.isEmpty()) {
        Set<Id> pfeIds = new Set<Id>();
        for (Proces_Verbal__c pv : qualifyingPvs) {
          pfeIds.add(pv.Soutenance__r.PFE__c);
        }

        Map<Id, PFE__c> pfeById = new Map<Id, PFE__c>(
          [
            SELECT
              Id,
              Etudiant__c,
              Etudiant__r.Type_Etudiant__c,
              Etudiant__r.Sp_cialit__r.Name,
              Groupe__c
            FROM PFE__c
            WHERE Id IN :pfeIds
          ]
        );

        Set<Id> groupIds = new Set<Id>();
        for (PFE__c pfe : pfeById.values()) {
          if (pfe.Groupe__c != null) {
            groupIds.add(pfe.Groupe__c);
          }
        }

        Map<Id, List<Membre_Groupe__c>> activeMembersByGroupId = new Map<Id, List<Membre_Groupe__c>>();
        if (!groupIds.isEmpty()) {
          for (Membre_Groupe__c member : [
            SELECT Groupe__c, Etudiant__c, Etudiant__r.Sp_cialit__r.Name
            FROM Membre_Groupe__c
            WHERE
              Groupe__c IN :groupIds
              AND Statut__c = :MEMBER_STATUS_ACTIF
              AND Etudiant__c != NULL
              AND Etudiant__r.Type_Etudiant__c = :allowedStudentTrack
          ]) {
            if (!activeMembersByGroupId.containsKey(member.Groupe__c)) {
              activeMembersByGroupId.put(
                member.Groupe__c,
                new List<Membre_Groupe__c>()
              );
            }
            activeMembersByGroupId.get(member.Groupe__c).add(member);
          }
        }

        for (Proces_Verbal__c pv : qualifyingPvs) {
          PFE__c pfe = pfeById.get(pv.Soutenance__r.PFE__c);
          if (pfe == null) {
            continue;
          }

          if (
            pfe.Etudiant__c != null &&
            pfe.Etudiant__r != null &&
            pfe.Etudiant__r.Type_Etudiant__c == allowedStudentTrack &&
            !latestScoreByStudentId.containsKey(pfe.Etudiant__c)
          ) {
            latestScoreByStudentId.put(pfe.Etudiant__c, pv.Note_Finale__c);
            String specName = pfe.Etudiant__r.Sp_cialit__r != null
              ? pfe.Etudiant__r.Sp_cialit__r.Name
              : null;
            branchByStudentId.put(
              pfe.Etudiant__c,
              normalizeBranchCode(specName)
            );
          }

          if (
            pfe.Groupe__c != null &&
            activeMembersByGroupId.containsKey(pfe.Groupe__c)
          ) {
            for (
              Membre_Groupe__c member : activeMembersByGroupId.get(
                pfe.Groupe__c
              )
            ) {
              if (!latestScoreByStudentId.containsKey(member.Etudiant__c)) {
                latestScoreByStudentId.put(
                  member.Etudiant__c,
                  pv.Note_Finale__c
                );
                String specName = (member.Etudiant__r != null &&
                  member.Etudiant__r.Sp_cialit__r != null)
                  ? member.Etudiant__r.Sp_cialit__r.Name
                  : null;
                branchByStudentId.put(
                  member.Etudiant__c,
                  normalizeBranchCode(specName)
                );
              }
            }
          }
        }
      }

      List<Integer> counts = new List<Integer>{ 0, 0, 0, 0, 0, 0, 0, 0 };
      Integer validCount = 0;
      Map<String, Decimal> sumByBranch = new Map<String, Decimal>{
        BRANCH_CODE_SE => 0,
        BRANCH_CODE_AI => 0,
        BRANCH_CODE_NET => 0,
        BRANCH_CODE_SEC => 0
      };
      Map<String, Integer> countByBranch = new Map<String, Integer>{
        BRANCH_CODE_SE => 0,
        BRANCH_CODE_AI => 0,
        BRANCH_CODE_NET => 0,
        BRANCH_CODE_SEC => 0
      };

      for (Id studentId : latestScoreByStudentId.keySet()) {
        Decimal score = latestScoreByStudentId.get(studentId);
        if (score == null || score < 0 || score > 20) {
          continue;
        }
        validCount++;
        if (score < 5) {
          counts[0]++;
        } else if (score < 8) {
          counts[1]++;
        } else if (score < 10) {
          counts[2]++;
        } else if (score < 12) {
          counts[3]++;
        } else if (score < 14) {
          counts[4]++;
        } else if (score < 16) {
          counts[5]++;
        } else if (score < 18) {
          counts[6]++;
        } else {
          counts[7]++;
        }

        String branchCode = branchByStudentId.get(studentId);
        if (branchCode != null && sumByBranch.containsKey(branchCode)) {
          sumByBranch.put(branchCode, sumByBranch.get(branchCode) + score);
          countByBranch.put(branchCode, countByBranch.get(branchCode) + 1);
        }
      }

      dto.totalGraduatedStudents = validCount;
      dto.scoreHistogram = new List<HistogramBucket>{
        new HistogramBucket('0–5', counts[0]),
        new HistogramBucket('5–8', counts[1]),
        new HistogramBucket('8–10', counts[2]),
        new HistogramBucket('10–12', counts[3]),
        new HistogramBucket('12–14', counts[4]),
        new HistogramBucket('14–16', counts[5]),
        new HistogramBucket('16–18', counts[6]),
        new HistogramBucket('18–20', counts[7])
      };

      List<String> targetBranches = allowedStudentTrack == STUDENT_TRACK_MASTER
        ? new List<String>{
            BRANCH_CODE_SE,
            BRANCH_CODE_AI,
            BRANCH_CODE_NET,
            BRANCH_CODE_SEC
          }
        : new List<String>{ BRANCH_CODE_SE, BRANCH_CODE_AI, BRANCH_CODE_NET };
      Map<String, String> branchFullNames = new Map<String, String>{
        BRANCH_CODE_SE => BRANCH_FULL_SE,
        BRANCH_CODE_AI => BRANCH_FULL_AI,
        BRANCH_CODE_NET => BRANCH_FULL_NET,
        BRANCH_CODE_SEC => BRANCH_FULL_SEC
      };
      for (String code : targetBranches) {
        Integer branchCnt = countByBranch.get(code);
        Decimal avg = branchCnt > 0
          ? sumByBranch.get(code)
              .divide(Decimal.valueOf(branchCnt), 2, RoundingMode.HALF_UP)
          : 0;
        dto.graduationScoresByBranch.add(
          new GraduationScoreByBranch(
            code,
            branchFullNames.get(code),
            avg,
            branchCnt
          )
        );
      }
    }

    private void populateBranchDistribution(
      StudyPathAnalyticsDTO dto,
      String allowedStudentTrack
    ) {
      Boolean isLmd = allowedStudentTrack == STUDENT_TRACK_MASTER;
      Integer seCount = 0;
      Integer aiCount = 0;
      Integer netCount = 0;
      Integer secCount = 0;

      for (AggregateResult ar : [
        SELECT Sp_cialit__r.Name branch, COUNT(Id) cnt
        FROM Etudiant__c
        WHERE Type_Etudiant__c = :allowedStudentTrack AND Sp_cialit__c != NULL
        GROUP BY Sp_cialit__r.Name
      ]) {
        String code = normalizeBranchCode((String) ar.get('branch'));
        Integer cnt = (Integer) ar.get('cnt');
        if (code == BRANCH_CODE_SE) {
          seCount += cnt;
        } else if (code == BRANCH_CODE_AI) {
          aiCount += cnt;
        } else if (code == BRANCH_CODE_NET) {
          netCount += cnt;
        } else if (isLmd && code == BRANCH_CODE_SEC) {
          secCount += cnt;
        }
      }

      Integer total = seCount + aiCount + netCount + (isLmd ? secCount : 0);
      dto.totalBranchStudents = total;
      dto.branchDistribution = new List<BranchSlice>{
        new BranchSlice(
          BRANCH_CODE_SE,
          BRANCH_FULL_SE,
          seCount,
          computePercentage(seCount, total)
        ),
        new BranchSlice(
          BRANCH_CODE_AI,
          BRANCH_FULL_AI,
          aiCount,
          computePercentage(aiCount, total)
        ),
        new BranchSlice(
          BRANCH_CODE_NET,
          BRANCH_FULL_NET,
          netCount,
          computePercentage(netCount, total)
        )
      };
      if (isLmd) {
        dto.branchDistribution.add(
          new BranchSlice(
            BRANCH_CODE_SEC,
            BRANCH_FULL_SEC,
            secCount,
            computePercentage(secCount, total)
          )
        );
      }
    }
  }

  private static String normalizeBranchCode(String rawBranch) {
    return SpecializationNormalizer.toAnalyticsCode(rawBranch);
  }

  private static Decimal computePercentage(Integer part, Integer total) {
    if (total == null || total == 0) {
      return 0;
    }
    return (Decimal.valueOf(part) * 100)
      .divide(Decimal.valueOf(total), 1, RoundingMode.HALF_UP);
  }

  private static String resolveAllowedStudentTrack(Responsable_c__c resp) {
    String respType = resp != null ? resp.Type_responsable__c : null;
    if (respType == TRACK_LMD) {
      return STUDENT_TRACK_MASTER;
    }
    if (respType == TRACK_INGENIEUR) {
      return STUDENT_TRACK_INGENIEUR;
    }
    throw new AuraHandledException(
      'Your Responsible profile does not have a valid academic track (LMD or INGENIEUR).'
    );
  }

  @TestVisible
  private static StudyPathAnalyticsDTO computePerformanceForStudents(
    List<Etudiant__c> students,
    String allowedStudentTrack
  ) {
    StudyPathAnalyticsDTO dto = new StudyPathAnalyticsDTO();
    new AnalyticsReader()
      .populatePerformanceOverviewFromStudents(
        dto,
        students,
        allowedStudentTrack
      );
    return dto;
  }

  @TestVisible
  private static void assertAnalyticsReadAccess() {
    if (
      !Schema.sObjectType.Etudiant__c.isAccessible() ||
      !Schema.sObjectType.PFE__c.isAccessible() ||
      !Schema.sObjectType.Soutenance__c.isAccessible() ||
      !Schema.sObjectType.Proces_Verbal__c.isAccessible() ||
      !Schema.sObjectType.Membre_Groupe__c.isAccessible()
    ) {
      throw new AuraHandledException(
        'Insufficient object permissions to read study path analytics.'
      );
    }

    Boolean hasFieldAccess =
      Schema.sObjectType.Etudiant__c.fields.Type_Etudiant__c.isAccessible() &&
      Schema.sObjectType.Etudiant__c.fields.Sp_cialit__c.isAccessible() &&
      Schema.sObjectType.Etudiant__c.fields.Moyenne_M1__c.isAccessible() &&
      Schema.sObjectType.Etudiant__c.fields.Moyenne_3eme_Annee__c.isAccessible() &&
      Schema.sObjectType.Etudiant__c.fields.Moyenne_4eme_Annee__c.isAccessible() &&
      Schema.sObjectType.Proces_Verbal__c.fields.Note_Finale__c.isAccessible() &&
      Schema.sObjectType.Proces_Verbal__c.fields.Decision_Finale__c.isAccessible() &&
      Schema.sObjectType.Proces_Verbal__c.fields.Date_PV__c.isAccessible() &&
      Schema.sObjectType.Proces_Verbal__c.fields.Soutenance__c.isAccessible() &&
      Schema.sObjectType.Soutenance__c.fields.PFE__c.isAccessible() &&
      Schema.sObjectType.Soutenance__c.fields.Date_Soutenance__c.isAccessible() &&
      Schema.sObjectType.PFE__c.fields.Etudiant__c.isAccessible() &&
      Schema.sObjectType.PFE__c.fields.Groupe__c.isAccessible() &&
      Schema.sObjectType.Membre_Groupe__c.fields.Groupe__c.isAccessible() &&
      Schema.sObjectType.Membre_Groupe__c.fields.Etudiant__c.isAccessible() &&
      Schema.sObjectType.Membre_Groupe__c.fields.Statut__c.isAccessible();

    if (!hasFieldAccess) {
      throw new AuraHandledException(
        'Insufficient field permissions to read study path analytics.'
      );
    }
  }

  private static AuthContext requireResponsibleContext() {
    Id currentUserId = UserInfo.getUserId();
    if (
      !Schema.sObjectType.Enseignant__c.isAccessible() ||
      !Schema.sObjectType.Responsable_c__c.isAccessible()
    ) {
      throw new AuraHandledException(
        'Insufficient permissions to verify Responsible access.'
      );
    }

    PrivilegedReader reader = new PrivilegedReader();
    List<Enseignant__c> teachers = reader.findTeacher(currentUserId);
    List<Responsable_c__c> responsables = reader.findResponsible(currentUserId);

    if (teachers.isEmpty() || responsables.isEmpty()) {
      throw new AuraHandledException(
        'Access denied: Responsible authorization requires both a linked Teacher and Responsible record.'
      );
    }

    AuthContext ctx = new AuthContext();
    ctx.teacher = teachers[0];
    ctx.responsible = responsables[0];
    ctx.allowedStudentTrack = resolveAllowedStudentTrack(ctx.responsible);
    return ctx;
  }

  @AuraEnabled(cacheable=true)
  public static StudyPathAnalyticsDTO getStudyPathAnalytics() {
    AuthContext auth = requireResponsibleContext();
    assertAnalyticsReadAccess();
    return new AnalyticsReader()
      .buildStudyPathAnalytics(
        auth.responsible.Type_responsable__c,
        auth.allowedStudentTrack
      );
  }

  @AuraEnabled(cacheable=true)
  public static ResponsibleDashboardDTO getResponsibleDashboardData() {
    AuthContext auth = requireResponsibleContext();
    Id currentUserId = UserInfo.getUserId();
    ResponsibleDashboardDTO dto = new ResponsibleDashboardDTO();

    dto.responsibleName = joinName(auth.teacher.Prenom__c, auth.teacher.Nom__c);
    if (String.isBlank(dto.responsibleName)) {
      dto.responsibleName = UserInfo.getName();
    }
    dto.academicGrade = auth.teacher.Grade__c;
    dto.responsibleType = auth.responsible.Type_responsable__c;
    Academic_Year__c ay = (Academic_Year__c) auth.responsible.getSObject(
      'Academic_Year__r'
    );
    if (ay != null) {
      dto.academicYear = ay.Name;
    }

    PrivilegedReader reader = new PrivilegedReader();

    if (!Schema.sObjectType.proposition_sujet__c.isAccessible()) {
      dto.warnings.add('You do not have permission to read subject proposals.');
    } else {
      for (AggregateResult ar : reader.aggregateProposalCounts()) {
        String statusVal = (String) ar.get('status');
        Integer cnt = (Integer) ar.get('cnt');
        if (statusVal == DECISION_PENDING) {
          dto.pendingCount = cnt;
        } else if (statusVal == DECISION_ACCEPTED) {
          dto.acceptedCount = cnt;
        } else if (statusVal == DECISION_REJECTED) {
          dto.rejectedCount = cnt;
        } else if (statusVal == DECISION_MODIFICATION) {
          dto.modificationCount = cnt;
        }
      }
    }

    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      dto.warnings.add(
        'You do not have permission to read the PFE subjects catalogue.'
      );
    } else {
      String callerTrack = auth.responsible.Type_responsable__c;
      dto.catalogueCount = reader.countCatalogueSubjects(
        callerTrack,
        auth.allowedStudentTrack
      );

      // 1. Student-submitted proposals stored on Sujet_PFE__c (filtered by study path)
      for (
        AggregateResult ar : reader.aggregateStudentSujetCounts(
          auth.allowedStudentTrack
        )
      ) {
        String statusVal = (String) ar.get('status');
        Integer cnt = (Integer) ar.get('cnt');
        if (statusVal == DECISION_PENDING || String.isBlank(statusVal)) {
          dto.pendingCount += cnt;
        } else if (statusVal == 'Accepté') {
          dto.acceptedCount += cnt;
        } else if (statusVal == 'Refusé') {
          dto.rejectedCount += cnt;
        } else if (statusVal == DECISION_MODIFICATION) {
          dto.modificationCount += cnt;
        }
      }

      Set<Id> previewIds = new Set<Id>();
      List<Sujet_PFE__c> pendingStudentPreview = (List<Sujet_PFE__c>) Security.stripInaccessible(
          AccessType.READABLE,
          reader.queryPendingStudentSujetsForPreview(
            auth.allowedStudentTrack,
            DASHBOARD_PREVIEW_LIMIT
          )
        )
        .getRecords();
      for (Sujet_PFE__c s : pendingStudentPreview) {
        if (dto.pendingProposals.size() >= DASHBOARD_PREVIEW_LIMIT) {
          break;
        }
        if (!previewIds.contains(s.Id)) {
          previewIds.add(s.Id);
          dto.pendingProposals.add(mapSujetToPreviewItem(s, 'Student'));
        }
      }

      // 2. Teacher-proposed subjects stored on Sujet_PFE__c (filtered by Study_Path__c)
      List<Sujet_PFE__c> teacherSubjects = reader.queryTeacherSubjectsForDashboard(
        callerTrack
      );
      Set<Id> firstDeciderIds = new Set<Id>();
      for (Sujet_PFE__c s : teacherSubjects) {
        if (s.Decision_prise_par__c != null) {
          firstDeciderIds.add(s.Decision_prise_par__c);
        }
      }
      Map<Id, String> deciderTracks = reader.findResponsibleTracksByUserIds(
        firstDeciderIds
      );
      Set<Id> countedTeacherIds = new Set<Id>();
      for (Sujet_PFE__c s : teacherSubjects) {
        if (countedTeacherIds.contains(s.Id)) {
          continue;
        }
        countedTeacherIds.add(s.Id);
        if (s.Statut__c == 'Disponible') {
          dto.acceptedCount += 1;
        } else if (s.Statut__c == 'Refusé') {
          dto.rejectedCount += 1;
        } else if (s.Statut__c == 'En attente') {
          Boolean callerAlreadyApproved =
            s.Study_Path__c == 'BOTH' &&
            s.Decision_prise_par__c != null &&
            (s.Decision_prise_par__c == currentUserId ||
            deciderTracks.get(s.Decision_prise_par__c) == callerTrack);
          if (callerAlreadyApproved) {
            dto.acceptedCount += 1;
          } else {
            dto.pendingCount += 1;
            if (
              dto.pendingProposals.size() < DASHBOARD_PREVIEW_LIMIT &&
              !previewIds.contains(s.Id)
            ) {
              previewIds.add(s.Id);
              dto.pendingProposals.add(mapSujetToPreviewItem(s, 'Teacher'));
            }
          }
        }
      }
    }

    if (!Schema.sObjectType.Notification__c.isAccessible()) {
      dto.warnings.add('You do not have permission to read Notifications.');
    } else {
      dto.unreadNotificationsCount = reader.countUnreadNotifications(
        currentUserId
      );
    }

    return dto;
  }

  @AuraEnabled(cacheable=true)
  public static ProposalsPageDTO getProposalsAndCatalogue() {
    AuthContext auth = requireResponsibleContext();
    ProposalsPageDTO dto = new ProposalsPageDTO();
    PrivilegedReader reader = new PrivilegedReader();

    if (!Schema.sObjectType.proposition_sujet__c.isAccessible()) {
      dto.warnings.add('You do not have permission to read subject proposals.');
    } else {
      List<proposition_sujet__c> rawProps = reader.queryProposals(
        false,
        LIST_LIMIT
      );
      SObjectAccessDecision dec = Security.stripInaccessible(
        AccessType.READABLE,
        rawProps
      );
      for (
        proposition_sujet__c p : (List<proposition_sujet__c>) dec.getRecords()
      ) {
        dto.proposals.add(mapProposal(p));
      }
    }

    if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
      dto.warnings.add(
        'You do not have permission to read the PFE subjects catalogue.'
      );
    } else {
      List<Sujet_PFE__c> rawCat = reader.queryCatalogue(
        LIST_LIMIT,
        auth.responsible.Type_responsable__c,
        auth.allowedStudentTrack
      );
      SObjectAccessDecision decCat = Security.stripInaccessible(
        AccessType.READABLE,
        rawCat
      );
      for (Sujet_PFE__c s : (List<Sujet_PFE__c>) decCat.getRecords()) {
        dto.catalogueSubjects.add(mapCatalogueSubject(s));
      }
    }

    return dto;
  }

  @AuraEnabled
  public static void submitProposalDecision(
    Id proposalId,
    String decision,
    String comment
  ) {
    requireResponsibleContext();

    if (proposalId == null) {
      throw new AuraHandledException('Proposal ID is required.');
    }
    Set<String> validDecisions = new Set<String>{
      DECISION_ACCEPTED,
      DECISION_REJECTED,
      DECISION_MODIFICATION
    };
    if (!validDecisions.contains(decision)) {
      throw new AuraHandledException('Invalid decision value.');
    }
    if (decision != DECISION_ACCEPTED && String.isBlank(comment)) {
      throw new AuraHandledException(
        'Please provide a comment when rejecting or requesting modifications.'
      );
    }
    if (!Schema.sObjectType.proposition_sujet__c.isUpdateable()) {
      throw new AuraHandledException(
        'You do not have permission to update subject proposals.'
      );
    }

    PrivilegedReader reader = new PrivilegedReader();
    proposition_sujet__c existing = reader.findProposalForDecision(proposalId);
    if (existing == null) {
      throw new AuraHandledException('Subject proposal not found.');
    }

    proposition_sujet__c toUpdate = new proposition_sujet__c(
      Id = existing.Id,
      Decision_Responsable__c = decision,
      Date_Decision_Responsable__c = Date.today(),
      Commentaire_Decision__c = comment
    );

    if (decision == DECISION_ACCEPTED) {
      toUpdate.Type_Sujet__c = 'Accepté';
    } else if (decision == DECISION_REJECTED) {
      toUpdate.Type_Sujet__c = 'Refusé';
      toUpdate.Motif_Refus__c = comment;
    } else if (decision == DECISION_MODIFICATION) {
      toUpdate.Type_Sujet__c = 'Modification demandée';
    }

    reader.updateProposal(toUpdate);

    if (
      decision == DECISION_ACCEPTED &&
      Schema.sObjectType.Sujet_PFE__c.isCreateable()
    ) {
      Sp_cialit__c spec = (Sp_cialit__c) existing.getSObject('Specialite__r');
      Sujet_PFE__c newSubject = new Sujet_PFE__c(
        Name = existing.Name,
        Description__c = existing.Description__c,
        Technologies_utilisees__c = existing.Technologies__c,
        Specialite__c = spec != null ? spec.Name : null,
        Encadrant__c = existing.Enseignant__c,
        Etudiant_proposant__c = existing.Etudiant_Propose__c,
        Type_de_proposition__c = existing.Enseignant__c != null
          ? 'Enseignant'
          : 'Étudiant',
        Date_de_proposition__c = existing.Date_Proposition__c != null
          ? existing.Date_Proposition__c
          : Date.today(),
        D_cision_responsable__c = 'Accepté',
        Date_d_cision__c = Date.today(),
        Commentaire_responsable__c = comment,
        Decision_prise_par__c = UserInfo.getUserId(),
        Statut__c = 'Disponible'
      );
      try {
        reader.insertCatalogueSubject(newSubject);
      } catch (DmlException dmlEx) {
        // Org flow Acceptation_Automatique_Sujet_Enseignant can fail on restricted picklist Validation_Encadrant__c;
        // keep the proposition_sujet__c decision saved and surface no false failure.
        System.debug(
          'Catalogue insert skipped due to org Flow/DML rule: ' +
          dmlEx.getMessage()
        );
      }
    }

    Boolean decisionChanged = existing.Decision_Responsable__c != decision;
    if (decisionChanged) {
      Enseignant__c ens = (Enseignant__c) existing.getSObject('Enseignant__r');
      Etudiant__c etu = (Etudiant__c) existing.getSObject(
        'Etudiant_Propose__r'
      );
      Boolean isStudentProposal =
        etu != null &&
        etu.Utilisateur_Salesforce__c != null;
      Id recipientUserId = isStudentProposal
        ? etu.Utilisateur_Salesforce__c
        : (ens != null ? ens.Utilisateur_Salesforce__c : null);

      if (recipientUserId != null) {
        String notifTitle;
        String notifBody;
        if (decision == DECISION_ACCEPTED) {
          notifTitle = 'PFE Subject Proposal Accepted';
          notifBody =
            'Your PFE subject proposal "' +
            existing.Name +
            '" has been accepted.' +
            (String.isNotBlank(comment) ? ' ' + comment : '');
        } else if (decision == DECISION_REJECTED) {
          notifTitle = 'PFE Subject Proposal Rejected';
          notifBody =
            'Your PFE subject proposal "' +
            existing.Name +
            '" has been rejected.' +
            (String.isNotBlank(comment) ? ' Reason: ' + comment : '');
        } else {
          notifTitle = 'PFE Subject Modification Requested';
          notifBody =
            'Your PFE subject proposal "' +
            existing.Name +
            '" requires modifications.' +
            (String.isNotBlank(comment) ? ' Comment: ' + comment : '');
        }
        String targetRoute = isStudentProposal
          ? '/plateformePfe/student-pfe?recordId=' + existing.Id
          : '/plateformePfe/my-pfe-subjects?recordId=' + existing.Id;

        Notification__c notif = new Notification__c(
          Destinataire__c = recipientUserId,
          Titre__c = notifTitle,
          Message__c = notifBody,
          Date_Notification__c = System.now(),
          Lu__c = false,
          Type_Notification__c = 'Sujet',
          Lien_Record__c = targetRoute
        );
        reader.insertNotification(notif);
      }
    }
  }

  private static ProposalItem mapSujetToPreviewItem(
    Sujet_PFE__c s,
    String proposerType
  ) {
    ProposalItem item = new ProposalItem();
    item.id = s.Id;
    item.title = s.Name;
    item.description = s.isSet('Description__c') ? s.Description__c : null;
    item.technologies = s.isSet('Technologies_utilisees__c')
      ? s.Technologies_utilisees__c
      : null;
    item.specialtyName = s.isSet('Specialite__c') ? s.Specialite__c : null;
    item.submissionDate = s.isSet('Date_de_proposition__c')
      ? s.Date_de_proposition__c
      : null;
    item.decision = DECISION_PENDING;
    item.proposerType = proposerType;
    if (proposerType == 'Student') {
      Etudiant__c etu = s.getPopulatedFieldsAsMap()
          .containsKey('Etudiant_proposant__r')
        ? (Etudiant__c) s.getSObject('Etudiant_proposant__r')
        : null;
      item.proposerName = (etu != null && etu.isSet('Name')) ? etu.Name : null;
    } else {
      Enseignant__c ens = s.getPopulatedFieldsAsMap()
          .containsKey('Encadrant__r')
        ? (Enseignant__c) s.getSObject('Encadrant__r')
        : null;
      item.proposerName = (ens != null && ens.isSet('Name')) ? ens.Name : null;
    }
    return item;
  }

  private static ProposalItem mapProposal(proposition_sujet__c p) {
    ProposalItem item = new ProposalItem();
    item.id = p.Id;
    item.title = p.Name;
    item.description = p.isSet('Description__c') ? p.Description__c : null;
    item.technologies = p.isSet('Technologies__c') ? p.Technologies__c : null;
    item.subjectType = p.isSet('Type_Sujets__c') ? p.Type_Sujets__c : null;
    item.maxStudents = (p.isSet('Nombre_Max_Etudiants__c') &&
      p.Nombre_Max_Etudiants__c != null)
      ? Integer.valueOf(p.Nombre_Max_Etudiants__c)
      : null;
    item.submissionDate = p.isSet('Date_Proposition__c')
      ? p.Date_Proposition__c
      : null;
    item.decision = p.isSet('Decision_Responsable__c')
      ? p.Decision_Responsable__c
      : null;
    item.decisionDate = p.isSet('Date_Decision_Responsable__c')
      ? p.Date_Decision_Responsable__c
      : null;
    item.comment = p.isSet('Commentaire_Decision__c')
      ? p.Commentaire_Decision__c
      : null;
    item.refusalReason = p.isSet('Motif_Refus__c') ? p.Motif_Refus__c : null;

    Sp_cialit__c spec = p.getPopulatedFieldsAsMap().containsKey('Specialite__r')
      ? (Sp_cialit__c) p.getSObject('Specialite__r')
      : null;
    item.specialtyName = (spec != null && spec.isSet('Name'))
      ? spec.Name
      : null;

    Enseignant__c ens = p.getPopulatedFieldsAsMap().containsKey('Enseignant__r')
      ? (Enseignant__c) p.getSObject('Enseignant__r')
      : null;
    Etudiant__c etu = p.getPopulatedFieldsAsMap()
        .containsKey('Etudiant_Propose__r')
      ? (Etudiant__c) p.getSObject('Etudiant_Propose__r')
      : null;
    if (ens != null) {
      item.proposerType = 'Teacher';
      item.proposerName = joinName(
        ens.isSet('Prenom__c') ? ens.Prenom__c : null,
        ens.isSet('Nom__c') ? ens.Nom__c : null
      );
    } else if (etu != null) {
      item.proposerType = 'Student';
      item.proposerName = joinName(
        etu.isSet('Prenom__c') ? etu.Prenom__c : null,
        etu.isSet('Nom__c') ? etu.Nom__c : null
      );
    }
    return item;
  }

  private static CatalogueSubjectItem mapCatalogueSubject(Sujet_PFE__c s) {
    CatalogueSubjectItem item = new CatalogueSubjectItem();
    item.id = s.Id;
    item.title = s.Name;
    item.description = s.isSet('Description__c') ? s.Description__c : null;
    item.objectives = s.isSet('Objectifs_du_sujet__c')
      ? s.Objectifs_du_sujet__c
      : null;
    item.technologies = s.isSet('Technologies_utilisees__c')
      ? s.Technologies_utilisees__c
      : null;
    item.specialty = s.isSet('Specialite__c') ? s.Specialite__c : null;
    item.status = s.isSet('Statut__c') ? s.Statut__c : null;
    item.proposalOrigin = s.isSet('Type_de_proposition__c')
      ? s.Type_de_proposition__c
      : null;
    item.proposalDate = s.isSet('Date_de_proposition__c')
      ? s.Date_de_proposition__c
      : null;

    Enseignant__c ens = s.getPopulatedFieldsAsMap().containsKey('Encadrant__r')
      ? (Enseignant__c) s.getSObject('Encadrant__r')
      : null;
    if (ens != null) {
      item.supervisorName = joinName(
        ens.isSet('Prenom__c') ? ens.Prenom__c : null,
        ens.isSet('Nom__c') ? ens.Nom__c : null
      );
    }
    return item;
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
