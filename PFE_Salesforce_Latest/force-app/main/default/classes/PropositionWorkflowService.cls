public with sharing class PropositionWorkflowService {
    public static final String DECISION_PENDING = 'En attente';
    public static final String DECISION_ACCEPTED = 'Acceptée';
    public static final String DECISION_REJECTED = 'Refusée';
    public static final String DECISION_MODIFICATION = 'Modification demandée';

    public static final String TYPE_SUJET_PENDING = 'En attente';
    public static final String TYPE_SUJET_IN_REVIEW = 'En cours de validation';
    public static final String TYPE_SUJET_ACCEPTED = 'Accepté';
    public static final String TYPE_SUJET_REFUSED = 'Refusé';
    public static final String TYPE_SUJET_MODIFICATION = 'Modification demandée';

    public static final String PHASE_TYPE_PROPOSITION = 'Proposition_des_sujets';
    public static final String PHASE_STATUS_OPEN = 'Ouverte';

    @TestVisible
    private static Boolean allowWorkflowFieldUpdates = false;

    private static final List<String> WORKFLOW_PROTECTED_FIELDS = new List<String>{
        'Decision_Enseignant__c',
        'Date_Decision_Enseignant__c',
        'Decision_Responsable__c',
        'Date_Decision_Responsable__c',
        'Type_Sujet__c',
        'Enseignant__c',
        'Commentaire_Decision__c',
        'Motif_Refus__c'
    };

    public static void enforceWorkflowOnlyDecisionUpdates(
        List<proposition_sujet__c> newList,
        Map<Id, proposition_sujet__c> oldMap
    ) {
        if (allowWorkflowFieldUpdates || newList == null || oldMap == null) {
            return;
        }
        for (proposition_sujet__c rec : newList) {
            proposition_sujet__c oldRec = oldMap.get(rec.Id);
            if (oldRec == null) {
                continue;
            }
            for (String fieldName : WORKFLOW_PROTECTED_FIELDS) {
                if (rec.get(fieldName) != oldRec.get(fieldName)) {
                    rec.addError(
                        'Workflow decision fields (' + fieldName + ') cannot be modified directly. ' +
                        'Use the PFE Portal review workflow so approvals, dates, notifications, and subject publishing remain consistent.'
                    );
                    break;
                }
            }
        }
    }

    public static void validatePfeSubjectLinks(List<PFE__c> newList, Map<Id, PFE__c> oldMap) {
        if (newList == null || newList.isEmpty()) {
            return;
        }
        Set<Id> legacyProposalIds = new Set<Id>();
        for (PFE__c pfe : newList) {
            if (pfe.Sujet_PFE__c == null && pfe.Sujet__c != null) {
                Boolean isNewOrChanged = (oldMap == null || !oldMap.containsKey(pfe.Id) || oldMap.get(pfe.Id).Sujet__c != pfe.Sujet__c);
                if (isNewOrChanged) {
                    legacyProposalIds.add(pfe.Sujet__c);
                }
            }
        }
        if (legacyProposalIds.isEmpty()) {
            return;
        }
        Map<Id, proposition_sujet__c> proposals = new WorkflowRepo().findProposalsByIds(legacyProposalIds);
        for (PFE__c pfe : newList) {
            if (pfe.Sujet_PFE__c == null && pfe.Sujet__c != null && proposals.containsKey(pfe.Sujet__c)) {
                proposition_sujet__c prop = proposals.get(pfe.Sujet__c);
                Boolean isStudentProp = prop.Etudiant_Propose__c != null;
                Boolean isFullyAccepted =
                    prop.Decision_Enseignant__c == DECISION_ACCEPTED &&
                    prop.Decision_Responsable__c == DECISION_ACCEPTED;
                if (isStudentProp && !isFullyAccepted) {
                    pfe.addError(
                        'A final PFE project cannot be linked directly to an unconfirmed student proposal. ' +
                        'Complete both Teacher and Responsible approvals and link PFE__c.Sujet_PFE__c to the confirmed Sujet_PFE__c.'
                    );
                }
            }
        }
    }

    public class PeriodStatusDTO {
        @AuraEnabled public Boolean isOpen;
        @AuraEnabled public String message;
    }

    public class LookupOptionDTO {
        @AuraEnabled public Id value;
        @AuraEnabled public String label;
        @AuraEnabled public String meta;
    }

    private without sharing class WorkflowRepo {
        public List<Phase_PFE__c> findOpenPropositionPhases() {
            return Database.queryWithBinds(
                'SELECT Id, Name, Type_Phase__c, Statut__c, Date_Debut__c, Date_Fin__c ' +
                'FROM Phase_PFE__c ' +
                'WHERE Type_Phase__c = :phaseType AND Statut__c = :phaseStatus ' +
                'ORDER BY CreatedDate DESC LIMIT 5',
                new Map<String, Object>{
                    'phaseType' => PHASE_TYPE_PROPOSITION,
                    'phaseStatus' => PHASE_STATUS_OPEN
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Membre_Groupe__c> findActiveStudentMemberships(Id studentId) {
            return [
                SELECT Groupe__c, Groupe__r.Sujet__c
                FROM Membre_Groupe__c
                WHERE Etudiant__c = :studentId
                  AND Statut__c = 'Actif'
                  AND Groupe__c != null
            ];
        }

        public List<PFE__c> findActiveStudentPfes(Id studentId) {
            Set<Id> activeGroupIds = new Set<Id>();
            for (Membre_Groupe__c mg : findActiveStudentMemberships(studentId)) {
                activeGroupIds.add(mg.Groupe__c);
            }
            return findActiveStudentPfes(studentId, activeGroupIds);
        }

        public List<PFE__c> findActiveStudentPfes(Id studentId, Set<Id> activeGroupIds) {
            if (activeGroupIds == null || activeGroupIds.isEmpty()) {
                return Database.queryWithBinds(
                    'SELECT Id, Name, Statut__c, Date_Debut__c, Date_Fin_Prevue__c, ' +
                    'Sujet_PFE__c, Sujet_PFE__r.Name, Sujet_PFE__r.Description__c, ' +
                    'Sujet_PFE__r.Technologies_utilisees__c, Sujet_PFE__r.Specialite__c, ' +
                    'Sujet__c, Sujet__r.Name, Sujet__r.Description__c, Sujet__r.Technologies__c, ' +
                    'Groupe__c, Groupe__r.Name, Groupe__r.Name__c, ' +
                    'Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c ' +
                    'FROM PFE__c ' +
                    'WHERE (Etudiant__c = :studentId OR Groupe__r.Chef_equipe__c = :studentId) ' +
                    'AND (Statut__c = null OR Statut__c != \'Annulé\') ' +
                    'ORDER BY CreatedDate DESC LIMIT 1',
                    new Map<String, Object>{ 'studentId' => studentId },
                    AccessLevel.SYSTEM_MODE
                );
            }

            return Database.queryWithBinds(
                'SELECT Id, Name, Statut__c, Date_Debut__c, Date_Fin_Prevue__c, ' +
                'Sujet_PFE__c, Sujet_PFE__r.Name, Sujet_PFE__r.Description__c, ' +
                'Sujet_PFE__r.Technologies_utilisees__c, Sujet_PFE__r.Specialite__c, ' +
                'Sujet__c, Sujet__r.Name, Sujet__r.Description__c, Sujet__r.Technologies__c, ' +
                'Groupe__c, Groupe__r.Name, Groupe__r.Name__c, ' +
                'Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c ' +
                'FROM PFE__c ' +
                'WHERE (Etudiant__c = :studentId OR Groupe__r.Chef_equipe__c = :studentId OR Groupe__c IN :groupIds) ' +
                'AND (Statut__c = null OR Statut__c != \'Annulé\') ' +
                'ORDER BY CreatedDate DESC LIMIT 1',
                new Map<String, Object>{
                    'studentId' => studentId,
                    'groupIds' => activeGroupIds
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Map<Id, proposition_sujet__c> findProposalsByIds(Set<Id> proposalIds) {
            if (proposalIds == null || proposalIds.isEmpty()) {
                return new Map<Id, proposition_sujet__c>();
            }
            List<proposition_sujet__c> rows = Database.queryWithBinds(
                'SELECT Id, Etudiant_Propose__c, Decision_Enseignant__c, Decision_Responsable__c ' +
                'FROM proposition_sujet__c WHERE Id IN :proposalIds',
                new Map<String, Object>{ 'proposalIds' => proposalIds },
                AccessLevel.SYSTEM_MODE
            );
            return new Map<Id, proposition_sujet__c>(rows);
        }

        public List<Sujet_PFE__c> findConfirmedStudentSubjects(Id studentId, Id excludeProposalId) {
            Set<Id> groupProposalIds = new Set<Id>();
            for (Membre_Groupe__c mg : findActiveStudentMemberships(studentId)) {
                if (mg.Groupe__r != null && mg.Groupe__r.Sujet__c != null) {
                    groupProposalIds.add(mg.Groupe__r.Sujet__c);
                }
            }
            return findConfirmedStudentSubjects(studentId, excludeProposalId, groupProposalIds);
        }

        public List<Sujet_PFE__c> findConfirmedStudentSubjects(
            Id studentId,
            Id excludeProposalId,
            Set<Id> groupProposalIds
        ) {
            String ownerFilter = (groupProposalIds == null || groupProposalIds.isEmpty())
                ? 'Etudiant_proposant__c = :studentId '
                : '(Etudiant_proposant__c = :studentId OR Proposition_Sujet__c IN :groupProposalIds) ';
            String soql =
                'SELECT Id, Name, Description__c, Technologies_utilisees__c, Specialite__c, ' +
                'Statut__c, Proposition_Sujet__c, Proposition_Sujet__r.Nombre_Max_Etudiants__c, ' +
                'Validation_Encadrant__c, D_cision_responsable__c, ' +
                'Etudiant_proposant__c, Etudiant_proposant__r.Prenom__c, Etudiant_proposant__r.Nom__c, ' +
                'Etudiant_proposant__r.Matricule__c, ' +
                'Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE ' + ownerFilter +
                'AND Statut__c NOT IN (\'Archivé\', \'Refusé\') ' +
                (excludeProposalId != null ? 'AND (Proposition_Sujet__c = null OR Proposition_Sujet__c != :excludeId) ' : '') +
                'ORDER BY CreatedDate DESC LIMIT 1';
            return Database.queryWithBinds(
                soql,
                new Map<String, Object>{
                    'studentId' => studentId,
                    'excludeId' => excludeProposalId,
                    'groupProposalIds' => groupProposalIds
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Boolean hasConfirmedStudentSubject(Id studentId, Id excludeProposalId) {
            return !findConfirmedStudentSubjects(studentId, excludeProposalId).isEmpty();
        }

        public List<Sp_cialit__c> findAllSpecialties() {
            return Database.query(
                'SELECT Id, Name FROM Sp_cialit__c ORDER BY Name ASC LIMIT 200',
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Enseignant__c> findAllTeachers() {
            return Database.query(
                'SELECT Id, Name, Prenom__c, Nom__c, Grade__c, Email__c, Utilisateur_Salesforce__c ' +
                'FROM Enseignant__c ORDER BY Prenom__c ASC NULLS LAST, Nom__c ASC NULLS LAST, Name ASC LIMIT 200',
                AccessLevel.SYSTEM_MODE
            );
        }

        public Sp_cialit__c findSpecialtyByName(String specName) {
            if (String.isBlank(specName)) {
                return null;
            }
            String trimmed = specName.trim();
            List<Sp_cialit__c> rows = Database.queryWithBinds(
                'SELECT Id, Name FROM Sp_cialit__c WHERE Name = :specName LIMIT 1',
                new Map<String, Object>{ 'specName' => trimmed },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public Sp_cialit__c findSpecialtyById(Id specId) {
            if (specId == null) {
                return null;
            }
            List<Sp_cialit__c> rows = Database.queryWithBinds(
                'SELECT Id, Name FROM Sp_cialit__c WHERE Id = :specId LIMIT 1',
                new Map<String, Object>{ 'specId' => specId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public Enseignant__c findTeacherById(Id teacherId) {
            if (teacherId == null) {
                return null;
            }
            List<Enseignant__c> rows = Database.queryWithBinds(
                'SELECT Id, Name, Prenom__c, Nom__c, Email__c, Utilisateur_Salesforce__c, Utilisateur_Salesforce__r.Email ' +
                'FROM Enseignant__c WHERE Id = :teacherId LIMIT 1',
                new Map<String, Object>{ 'teacherId' => teacherId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public Etudiant__c findStudentWithUser(Id studentId) {
            List<Etudiant__c> rows = Database.queryWithBinds(
                'SELECT Id, Name, Prenom__c, Nom__c, Email__c, Type_Etudiant__c, ' +
                'Utilisateur_Salesforce__c, Utilisateur_Salesforce__r.Email ' +
                'FROM Etudiant__c WHERE Id = :studentId LIMIT 1',
                new Map<String, Object>{ 'studentId' => studentId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public proposition_sujet__c lockProposition(Id proposalId) {
            List<proposition_sujet__c> rows = Database.queryWithBinds(
                'SELECT Id, Name, Description__c, Technologies__c, Type_Sujet__c, Type_Sujets__c, ' +
                'Nombre_Max_Etudiants__c, Date_Proposition__c, ' +
                'Specialite__c, Specialite__r.Name, ' +
                'Etudiant_Propose__c, Etudiant_Propose__r.Prenom__c, Etudiant_Propose__r.Nom__c, ' +
                'Etudiant_Propose__r.Email__c, Etudiant_Propose__r.Type_Etudiant__c, ' +
                'Etudiant_Propose__r.Utilisateur_Salesforce__c, Etudiant_Propose__r.Utilisateur_Salesforce__r.Email, ' +
                'Encadrant_Souhaite__c, Encadrant_Souhaite__r.Prenom__c, Encadrant_Souhaite__r.Nom__c, ' +
                'Encadrant_Souhaite__r.Email__c, Encadrant_Souhaite__r.Utilisateur_Salesforce__c, ' +
                'Encadrant_Souhaite__r.Utilisateur_Salesforce__r.Email, ' +
                'Enseignant__c, Enseignant__r.Prenom__c, Enseignant__r.Nom__c, ' +
                'Enseignant__r.Email__c, Enseignant__r.Utilisateur_Salesforce__c, ' +
                'Enseignant__r.Utilisateur_Salesforce__r.Email, ' +
                'Decision_Enseignant__c, Date_Decision_Enseignant__c, ' +
                'Decision_Responsable__c, Date_Decision_Responsable__c, ' +
                'Commentaire_Decision__c, Motif_Refus__c ' +
                'FROM proposition_sujet__c ' +
                'WHERE Id = :proposalId ' +
                'LIMIT 1 FOR UPDATE',
                new Map<String, Object>{ 'proposalId' => proposalId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public List<proposition_sujet__c> findTeacherIncomingRequests(Id teacherId, Integer rowLimit) {
            return Database.queryWithBinds(
                'SELECT Id, Name, Description__c, Technologies__c, Type_Sujet__c, Type_Sujets__c, ' +
                'Nombre_Max_Etudiants__c, Date_Proposition__c, ' +
                'Specialite__c, Specialite__r.Name, ' +
                'Etudiant_Propose__c, Etudiant_Propose__r.Prenom__c, Etudiant_Propose__r.Nom__c, ' +
                'Etudiant_Propose__r.Matricule__c, Etudiant_Propose__r.Type_Etudiant__c, Etudiant_Propose__r.Specialite__c, ' +
                'Encadrant_Souhaite__c, Encadrant_Souhaite__r.Prenom__c, Encadrant_Souhaite__r.Nom__c, ' +
                'Enseignant__c, Decision_Enseignant__c, Date_Decision_Enseignant__c, ' +
                'Decision_Responsable__c, Date_Decision_Responsable__c, Commentaire_Decision__c ' +
                'FROM proposition_sujet__c ' +
                'WHERE Etudiant_Propose__c != null ' +
                'AND (Encadrant_Souhaite__c = :teacherId OR Enseignant__c = :teacherId) ' +
                'ORDER BY Date_Proposition__c DESC NULLS LAST, CreatedDate DESC ' +
                'LIMIT :rowLimit',
                new Map<String, Object>{ 'teacherId' => teacherId, 'rowLimit' => rowLimit },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Boolean subjectExistsForProposal(Id proposalId) {
            List<Sujet_PFE__c> existing = Database.queryWithBinds(
                'SELECT Id FROM Sujet_PFE__c WHERE Proposition_Sujet__c = :proposalId LIMIT 1',
                new Map<String, Object>{ 'proposalId' => proposalId },
                AccessLevel.SYSTEM_MODE
            );
            return !existing.isEmpty();
        }

        public Map<Id, Groupe_PFE__c> findGroupsByProposalIds(Set<Id> proposalIds) {
            Map<Id, Groupe_PFE__c> result = new Map<Id, Groupe_PFE__c>();
            if (proposalIds == null || proposalIds.isEmpty()) {
                return result;
            }
            for (Groupe_PFE__c grp : (List<Groupe_PFE__c>) Database.queryWithBinds(
                'SELECT Id, Name, Name__c, Sujet__c, Chef_equipe__c, Nb_Max_Membres__c ' +
                'FROM Groupe_PFE__c ' +
                'WHERE Sujet__c IN :proposalIds ' +
                'ORDER BY CreatedDate DESC',
                new Map<String, Object>{ 'proposalIds' => proposalIds },
                AccessLevel.SYSTEM_MODE
            )) {
                if (!result.containsKey(grp.Sujet__c)) {
                    result.put(grp.Sujet__c, grp);
                }
            }
            return result;
        }

        public List<Membre_Groupe__c> findMembersByGroupIds(Set<Id> groupIds) {
            if (groupIds == null || groupIds.isEmpty()) {
                return new List<Membre_Groupe__c>();
            }
            return Database.queryWithBinds(
                'SELECT Id, Groupe__c, Etudiant__c, Etudiant__r.Prenom__c, Etudiant__r.Nom__c, ' +
                'Etudiant__r.Type_Etudiant__c, Statut__c, Est_Chef__c, Date_Adhesion__c, Date_Sortie__c ' +
                'FROM Membre_Groupe__c ' +
                'WHERE Groupe__c IN :groupIds ' +
                'ORDER BY Est_Chef__c DESC, CreatedDate ASC',
                new Map<String, Object>{ 'groupIds' => groupIds },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Etudiant__c> findFellowStudents(Id excludeStudentId, String studentType) {
            if (String.isNotBlank(studentType)) {
                return Database.queryWithBinds(
                    'SELECT Id, Name, Prenom__c, Nom__c, Matricule__c, Specialite__c, Type_Etudiant__c ' +
                    'FROM Etudiant__c ' +
                    'WHERE Id != :excludeId AND Type_Etudiant__c = :studentType ' +
                    'ORDER BY Prenom__c ASC NULLS LAST, Nom__c ASC NULLS LAST, Name ASC ' +
                    'LIMIT 200',
                    new Map<String, Object>{
                        'excludeId' => excludeStudentId,
                        'studentType' => studentType
                    },
                    AccessLevel.SYSTEM_MODE
                );
            }
            return Database.queryWithBinds(
                'SELECT Id, Name, Prenom__c, Nom__c, Matricule__c, Specialite__c, Type_Etudiant__c ' +
                'FROM Etudiant__c ' +
                'WHERE Id != :excludeId ' +
                'ORDER BY Prenom__c ASC NULLS LAST, Nom__c ASC NULLS LAST, Name ASC ' +
                'LIMIT 200',
                new Map<String, Object>{ 'excludeId' => excludeStudentId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Map<Id, Etudiant__c> findStudentsByIds(Set<Id> studentIds) {
            Map<Id, Etudiant__c> found = new Map<Id, Etudiant__c>();
            if (studentIds == null || studentIds.isEmpty()) {
                return found;
            }
            for (Etudiant__c e : (List<Etudiant__c>) Database.queryWithBinds(
                'SELECT Id, Type_Etudiant__c FROM Etudiant__c WHERE Id IN :studentIds',
                new Map<String, Object>{ 'studentIds' => studentIds },
                AccessLevel.SYSTEM_MODE
            )) {
                found.put(e.Id, e);
            }
            return found;
        }

        public void insertGroup(Groupe_PFE__c grp) {
            Database.insert(grp, AccessLevel.SYSTEM_MODE);
        }

        public void updateGroup(Groupe_PFE__c grp) {
            Database.update(grp, AccessLevel.SYSTEM_MODE);
        }

        public void insertMembers(List<Membre_Groupe__c> members) {
            if (members != null && !members.isEmpty()) {
                Database.insert(members, AccessLevel.SYSTEM_MODE);
            }
        }

        public void updateMembers(List<Membre_Groupe__c> members) {
            if (members != null && !members.isEmpty()) {
                Database.update(members, AccessLevel.SYSTEM_MODE);
            }
        }

        public void insertProposal(proposition_sujet__c prop) {
            Database.insert(prop, AccessLevel.SYSTEM_MODE);
        }

        public void updateProposal(proposition_sujet__c prop) {
            Boolean prevFlag = allowWorkflowFieldUpdates;
            allowWorkflowFieldUpdates = true;
            try {
                Database.update(prop, AccessLevel.SYSTEM_MODE);
            } finally {
                allowWorkflowFieldUpdates = prevFlag;
            }
        }

        public Boolean pfeExistsForSubject(Id subjectId) {
            List<PFE__c> existing = Database.queryWithBinds(
                'SELECT Id FROM PFE__c ' +
                'WHERE Sujet_PFE__c = :subjectId ' +
                'AND (Statut__c = null OR Statut__c != \'Annulé\') ' +
                'LIMIT 1',
                new Map<String, Object>{ 'subjectId' => subjectId },
                AccessLevel.SYSTEM_MODE
            );
            return !existing.isEmpty();
        }

        public Boolean lockSubjectForPfe(Id subjectId) {
            List<Sujet_PFE__c> rows = Database.queryWithBinds(
                'SELECT Id FROM Sujet_PFE__c WHERE Id = :subjectId LIMIT 1 FOR UPDATE',
                new Map<String, Object>{ 'subjectId' => subjectId },
                AccessLevel.SYSTEM_MODE
            );
            return !rows.isEmpty();
        }

        public void insertPfe(PFE__c pfe) {
            Database.insert(pfe, AccessLevel.SYSTEM_MODE);
        }

        public void insertSubject(Sujet_PFE__c subject) {
            Database.insert(subject, AccessLevel.SYSTEM_MODE);
        }
    }

    public static PeriodStatusDTO getSubmissionPeriodStatus() {
        PeriodStatusDTO status = new PeriodStatusDTO();
        List<Phase_PFE__c> phases = new WorkflowRepo().findOpenPropositionPhases();
        if (phases.isEmpty()) {
            status.isOpen = false;
            status.message = 'The PFE subject proposition period is currently closed.';
            return status;
        }

        Date today = Date.today();
        for (Phase_PFE__c ph : phases) {
            Boolean afterStart = (ph.Date_Debut__c == null || today >= ph.Date_Debut__c);
            Boolean beforeEnd = (ph.Date_Fin__c == null || today <= ph.Date_Fin__c);
            if (afterStart && beforeEnd) {
                status.isOpen = true;
                status.message = 'Submission period is open.';
                return status;
            }
        }
        status.isOpen = false;
        status.message = 'The PFE subject proposition period is outside the official submission dates.';
        return status;
    }

    public static void requireOpenSubmissionPeriod() {
        PeriodStatusDTO status = getSubmissionPeriodStatus();
        if (!status.isOpen) {
            throw new AuraHandledException(status.message);
        }
    }

    public static Boolean hasActiveStudentPfe(Id studentId) {
        if (studentId == null) {
            return false;
        }
        return !new WorkflowRepo().findActiveStudentPfes(studentId).isEmpty();
    }

    public static List<Membre_Groupe__c> getActiveStudentMemberships(Id studentId) {
        if (studentId == null) {
            return new List<Membre_Groupe__c>();
        }
        return new WorkflowRepo().findActiveStudentMemberships(studentId);
    }

    public static List<PFE__c> getActiveStudentPfes(Id studentId) {
        if (studentId == null) {
            return new List<PFE__c>();
        }
        return new WorkflowRepo().findActiveStudentPfes(studentId);
    }

    public static List<PFE__c> getActiveStudentPfes(Id studentId, Set<Id> activeGroupIds) {
        if (studentId == null) {
            return new List<PFE__c>();
        }
        return new WorkflowRepo().findActiveStudentPfes(studentId, activeGroupIds);
    }

    public static List<Sujet_PFE__c> getConfirmedStudentSubjects(Id studentId) {
        if (studentId == null) {
            return new List<Sujet_PFE__c>();
        }
        return new WorkflowRepo().findConfirmedStudentSubjects(studentId, null);
    }

    public static List<Sujet_PFE__c> getConfirmedStudentSubjects(Id studentId, Set<Id> groupProposalIds) {
        if (studentId == null) {
            return new List<Sujet_PFE__c>();
        }
        return new WorkflowRepo().findConfirmedStudentSubjects(studentId, null, groupProposalIds);
    }

    public static Boolean hasAcceptedPfeOrProposition(Id studentId, Id excludeProposalId) {
        if (studentId == null) {
            return false;
        }
        WorkflowRepo repo = new WorkflowRepo();
        if (!repo.findActiveStudentPfes(studentId).isEmpty()) {
            return true;
        }
        return repo.hasConfirmedStudentSubject(studentId, excludeProposalId);
    }

    public static List<LookupOptionDTO> getSpecialties() {
        if (!Schema.sObjectType.Sp_cialit__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to read specialties.');
        }
        List<LookupOptionDTO> options = new List<LookupOptionDTO>();
        for (Sp_cialit__c sp : new WorkflowRepo().findAllSpecialties()) {
            LookupOptionDTO opt = new LookupOptionDTO();
            opt.value = sp.Id;
            opt.label = sp.Name;
            options.add(opt);
        }
        return options;
    }

    public class LookupOptionComparator implements Comparator<LookupOptionDTO> {
        public Integer compare(LookupOptionDTO a, LookupOptionDTO b) {
            String la = a != null && a.label != null ? a.label.toLowerCase() : '';
            String lb = b != null && b.label != null ? b.label.toLowerCase() : '';
            return la.compareTo(lb);
        }
    }

    public static List<LookupOptionDTO> getTeachers() {
        if (!Schema.sObjectType.Enseignant__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to read teachers.');
        }
        List<LookupOptionDTO> options = new List<LookupOptionDTO>();
        for (Enseignant__c ens : new WorkflowRepo().findAllTeachers()) {
            LookupOptionDTO opt = new LookupOptionDTO();
            opt.value = ens.Id;
            String fullName = joinName(ens.Prenom__c, ens.Nom__c);
            opt.label = String.isNotBlank(fullName) ? fullName : ens.Name;
            opt.meta = ens.Grade__c;
            options.add(opt);
        }
        options.sort(new LookupOptionComparator());
        return options;
    }

    public static Sp_cialit__c resolveStudentSpecialty(Etudiant__c student) {
        if (student == null) {
            throw new AuraHandledException('No Student record is linked to your account.');
        }
        String rawSpec = student.isSet('Specialite__c') ? student.Specialite__c : null;
        if (String.isBlank(rawSpec)) {
            throw new AuraHandledException(
                'Your student profile does not have a speciality assigned. Please contact your academic administrator.'
            );
        }
        Sp_cialit__c spec = new WorkflowRepo().findSpecialtyByName(rawSpec);
        if (spec == null) {
            throw new AuraHandledException(
                'Your student profile speciality ("' + rawSpec.trim() + '") is not configured in the system. Please contact your academic administrator.'
            );
        }
        return spec;
    }

    public static Id createStudentProposition(
        Etudiant__c student,
        String title,
        String description,
        String technologies,
        Id specialiteId,
        Id requestedTeacherId,
        String subjectType,
        Integer maxStudents
    ) {
        if (student == null) {
            throw new AuraHandledException('No Student record is linked to your account.');
        }
        if (!Schema.sObjectType.proposition_sujet__c.isCreateable()) {
            throw new AuraHandledException('You do not have permission to create subject propositions.');
        }
        requireOpenSubmissionPeriod();

        if (hasAcceptedPfeOrProposition(student.Id, null)) {
            throw new AuraHandledException(
                'You already have an accepted PFE project or proposition and cannot submit another.'
            );
        }
        if (String.isBlank(title)) {
            throw new AuraHandledException('Subject title is required.');
        }
        String trimmedTitle = title.trim();
        if (trimmedTitle.length() > 80) {
            throw new AuraHandledException('Subject title cannot exceed 80 characters.');
        }
        if (String.isBlank(description)) {
            throw new AuraHandledException('Subject description is required.');
        }
        if (requestedTeacherId == null) {
            throw new AuraHandledException('Please select a requested supervisor.');
        }

        WorkflowRepo repo = new WorkflowRepo();
        Sp_cialit__c spec = resolveStudentSpecialty(student);
        Enseignant__c teacher = repo.findTeacherById(requestedTeacherId);
        if (teacher == null) {
            throw new AuraHandledException('The selected teacher is invalid.');
        }

        String resolvedType = String.isNotBlank(subjectType) ? subjectType.trim() : 'classique';
        Integer resolvedMax = (maxStudents != null && maxStudents > 0) ? maxStudents : 1;

        proposition_sujet__c prop = new proposition_sujet__c(
            Name = trimmedTitle,
            Description__c = description.trim(),
            Technologies__c = String.isNotBlank(technologies) ? technologies.trim() : null,
            Specialite__c = spec.Id,
            Etudiant_Propose__c = student.Id,
            Encadrant_Souhaite__c = teacher.Id,
            Enseignant__c = null,
            Decision_Enseignant__c = DECISION_PENDING,
            Decision_Responsable__c = DECISION_PENDING,
            Type_Sujet__c = TYPE_SUJET_PENDING,
            Type_Sujets__c = resolvedType,
            Nombre_Max_Etudiants__c = resolvedMax,
            Date_Proposition__c = Date.today()
        );
        repo.insertProposal(prop);

        Etudiant__c fullStudent = repo.findStudentWithUser(student.Id);
        PortalNotificationService.notifyTeacherNewRequest(prop, fullStudent, teacher);
        return prop.Id;
    }

    public static Map<Id, Groupe_PFE__c> getGroupsByProposalIds(Set<Id> proposalIds) {
        return new WorkflowRepo().findGroupsByProposalIds(proposalIds);
    }

    public static List<Membre_Groupe__c> getMembersByGroupIds(Set<Id> groupIds) {
        return new WorkflowRepo().findMembersByGroupIds(groupIds);
    }

    public static List<LookupOptionDTO> getFellowStudentOptions(Id excludeStudentId) {
        return getFellowStudentOptions(excludeStudentId, null);
    }

    public static List<LookupOptionDTO> getFellowStudentOptions(Id excludeStudentId, String studentType) {
        if (!Schema.sObjectType.Etudiant__c.isAccessible()) {
            return new List<LookupOptionDTO>();
        }
        List<LookupOptionDTO> options = new List<LookupOptionDTO>();
        for (Etudiant__c etu : new WorkflowRepo().findFellowStudents(excludeStudentId, studentType)) {
            LookupOptionDTO opt = new LookupOptionDTO();
            opt.value = etu.Id;
            String fullName = joinName(etu.Prenom__c, etu.Nom__c);
            opt.label = String.isNotBlank(fullName) ? fullName : etu.Name;
            opt.meta = etu.Matricule__c;
            options.add(opt);
        }
        options.sort(new LookupOptionComparator());
        return options;
    }

    public static void updateAndResubmitProposition(
        Etudiant__c student,
        Id proposalId,
        String title,
        String description,
        String technologies,
        Id specialiteId
    ) {
        updateAndResubmitProposition(
            student,
            proposalId,
            title,
            description,
            technologies,
            specialiteId,
            null,
            null
        );
    }

    public static void updateAndResubmitProposition(
        Etudiant__c student,
        Id proposalId,
        String title,
        String description,
        String technologies,
        Id specialiteId,
        Integer maxStudents,
        List<Id> memberStudentIds
    ) {
        if (student == null) {
            throw new AuraHandledException('No Student record is linked to your account.');
        }
        if (proposalId == null) {
            throw new AuraHandledException('Proposition ID is required.');
        }
        if (!Schema.sObjectType.proposition_sujet__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to update subject propositions.');
        }
        requireOpenSubmissionPeriod();

        WorkflowRepo repo = new WorkflowRepo();
        proposition_sujet__c existing = repo.lockProposition(proposalId);
        if (existing == null || existing.Etudiant_Propose__c != student.Id) {
            throw new AuraHandledException('You are not authorized to modify this proposition.');
        }
        if (existing.Decision_Responsable__c == DECISION_REJECTED) {
            throw new AuraHandledException('This proposition has been permanently rejected by the Responsible.');
        }
        if (existing.Decision_Responsable__c != DECISION_MODIFICATION) {
            throw new AuraHandledException('Modifications are allowed only when requested by the Responsible.');
        }
        if (hasAcceptedPfeOrProposition(student.Id, existing.Id)) {
            throw new AuraHandledException(
                'You already have an accepted PFE project or proposition and cannot resubmit another.'
            );
        }
        if (String.isBlank(title)) {
            throw new AuraHandledException('Subject title is required.');
        }
        String trimmedTitle = title.trim();
        if (trimmedTitle.length() > 80) {
            throw new AuraHandledException('Subject title cannot exceed 80 characters.');
        }
        if (String.isBlank(description)) {
            throw new AuraHandledException('Subject description is required.');
        }

        Integer existingMax = (existing.Nombre_Max_Etudiants__c != null && existing.Nombre_Max_Etudiants__c > 0)
            ? Integer.valueOf(existing.Nombre_Max_Etudiants__c)
            : 1;
        Integer resolvedMax = (maxStudents != null) ? maxStudents : existingMax;
        if (resolvedMax < 1 || resolvedMax > 2) {
            throw new AuraHandledException('Group size must be 1 (Monôme) or 2 (Binôme).');
        }

        // Validate and synchronize group composition if caller provided memberStudentIds
        if (memberStudentIds != null) {
            Set<Id> teammateIds = new Set<Id>();
            for (Id mId : memberStudentIds) {
                if (mId == null || mId == student.Id) {
                    continue;
                }
                teammateIds.add(mId);
            }
            if (teammateIds.size() + 1 > resolvedMax) {
                throw new AuraHandledException(
                    'Selected group members (' + (teammateIds.size() + 1) +
                    ') exceed the maximum allowed group size (' + resolvedMax + ').'
                );
            }
            if (!teammateIds.isEmpty()) {
                Map<Id, Etudiant__c> validStudents = repo.findStudentsByIds(teammateIds);
                if (validStudents.size() != teammateIds.size()) {
                    throw new AuraHandledException('One or more selected group members are invalid.');
                }
                String ownerTrack = student.isSet('Type_Etudiant__c') ? student.Type_Etudiant__c : null;
                if (String.isNotBlank(ownerTrack)) {
                    for (Etudiant__c memberStu : validStudents.values()) {
                        if (memberStu.Type_Etudiant__c != ownerTrack) {
                            throw new AuraHandledException(
                                'All group members must belong to the same study path (' + ownerTrack + ').'
                            );
                        }
                    }
                }
            }
            syncProposalGroup(existing.Id, student.Id, teammateIds, repo);
        } else if (maxStudents != null && maxStudents < existingMax) {
            // If reducing maxStudents without sending memberStudentIds, ensure existing active members still fit
            Map<Id, Groupe_PFE__c> existingGroups = repo.findGroupsByProposalIds(new Set<Id>{ existing.Id });
            if (existingGroups.containsKey(existing.Id)) {
                Groupe_PFE__c grp = existingGroups.get(existing.Id);
                Integer activeCount = 0;
                for (Membre_Groupe__c mg : repo.findMembersByGroupIds(new Set<Id>{ grp.Id })) {
                    if (mg.Statut__c == 'Actif') {
                        activeCount++;
                    }
                }
                if (activeCount > resolvedMax) {
                    throw new AuraHandledException(
                        'Cannot reduce max students to ' + resolvedMax +
                        ' while ' + activeCount + ' active group members are assigned.'
                    );
                }
            }
        }

        Sp_cialit__c spec = resolveStudentSpecialty(student);

        proposition_sujet__c toUpdate = new proposition_sujet__c(
            Id = existing.Id,
            Name = trimmedTitle,
            Description__c = description.trim(),
            Technologies__c = String.isNotBlank(technologies) ? technologies.trim() : null,
            Specialite__c = spec.Id,
            Nombre_Max_Etudiants__c = resolvedMax,
            Enseignant__c = null,
            Decision_Enseignant__c = DECISION_PENDING,
            Date_Decision_Enseignant__c = null,
            Decision_Responsable__c = DECISION_PENDING,
            Date_Decision_Responsable__c = null,
            Commentaire_Decision__c = null,
            Type_Sujet__c = TYPE_SUJET_PENDING,
            Date_Proposition__c = Date.today()
        );
        repo.updateProposal(toUpdate);

        existing.Name = trimmedTitle;
        Etudiant__c etu = (Etudiant__c) existing.getSObject('Etudiant_Propose__r');
        Enseignant__c requestedTeacher = (Enseignant__c) existing.getSObject('Encadrant_Souhaite__r');
        PortalNotificationService.notifyStudentResubmitted(existing, etu, requestedTeacher);
    }

    private static void syncProposalGroup(
        Id proposalId,
        Id ownerStudentId,
        Set<Id> teammateIds,
        WorkflowRepo repo
    ) {
        Map<Id, Groupe_PFE__c> existingGroups = repo.findGroupsByProposalIds(new Set<Id>{ proposalId });
        Groupe_PFE__c grp = existingGroups.get(proposalId);

        if (grp == null) {
            if (teammateIds.isEmpty()) {
                return;
            }
            grp = new Groupe_PFE__c(
                Sujet__c = proposalId,
                Chef_equipe__c = ownerStudentId
            );
            repo.insertGroup(grp);
        }

        List<Membre_Groupe__c> existingMembers = repo.findMembersByGroupIds(new Set<Id>{ grp.Id });
        Map<Id, Membre_Groupe__c> activeByStudent = new Map<Id, Membre_Groupe__c>();
        List<Membre_Groupe__c> toUpdate = new List<Membre_Groupe__c>();
        List<Membre_Groupe__c> toInsert = new List<Membre_Groupe__c>();

        for (Membre_Groupe__c mg : existingMembers) {
            if (mg.Statut__c == 'Actif' && mg.Etudiant__c != null) {
                activeByStudent.put(mg.Etudiant__c, mg);
            }
        }

        // Ensure owner is always an active team leader
        if (!activeByStudent.containsKey(ownerStudentId)) {
            toInsert.add(new Membre_Groupe__c(
                Groupe__c = grp.Id,
                Etudiant__c = ownerStudentId,
                Statut__c = 'Actif',
                Est_Chef__c = true,
                Date_Adhesion__c = Date.today()
            ));
        }

        // Remove teammates no longer selected (mark Sorti to preserve history)
        for (Id activeStuId : activeByStudent.keySet()) {
            if (activeStuId == ownerStudentId) {
                continue;
            }
            if (!teammateIds.contains(activeStuId)) {
                Membre_Groupe__c removed = activeByStudent.get(activeStuId);
                removed.Statut__c = 'Sorti';
                removed.Date_Sortie__c = Date.today();
                toUpdate.add(removed);
            }
        }

        // Add newly selected teammates
        for (Id newStuId : teammateIds) {
            if (!activeByStudent.containsKey(newStuId)) {
                toInsert.add(new Membre_Groupe__c(
                    Groupe__c = grp.Id,
                    Etudiant__c = newStuId,
                    Statut__c = 'Actif',
                    Est_Chef__c = false,
                    Date_Adhesion__c = Date.today()
                ));
            }
        }

        if (!toUpdate.isEmpty()) {
            repo.updateMembers(toUpdate);
        }
        if (!toInsert.isEmpty()) {
            repo.insertMembers(toInsert);
        }
    }

    public static void changeRequestedTeacher(
        Etudiant__c student,
        Id proposalId,
        Id newTeacherId
    ) {
        if (student == null) {
            throw new AuraHandledException('No Student record is linked to your account.');
        }
        if (proposalId == null || newTeacherId == null) {
            throw new AuraHandledException('Proposition ID and new teacher are required.');
        }
        if (!Schema.sObjectType.proposition_sujet__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to update subject propositions.');
        }
        requireOpenSubmissionPeriod();

        WorkflowRepo repo = new WorkflowRepo();
        proposition_sujet__c existing = repo.lockProposition(proposalId);
        if (existing == null || existing.Etudiant_Propose__c != student.Id) {
            throw new AuraHandledException('You are not authorized to modify this proposition.');
        }
        if (existing.Decision_Responsable__c == DECISION_REJECTED) {
            throw new AuraHandledException('Cannot change supervisor after the Responsible has rejected the proposition.');
        }
        if (existing.Decision_Enseignant__c != DECISION_REJECTED) {
            throw new AuraHandledException('Changing supervisor is permitted only after a teacher refusal.');
        }
        if (repo.subjectExistsForProposal(existing.Id)) {
            throw new AuraHandledException('An approved subject has already been created from this proposition.');
        }
        if (hasAcceptedPfeOrProposition(student.Id, existing.Id)) {
            throw new AuraHandledException('You already have an accepted PFE project.');
        }

        Enseignant__c newTeacher = repo.findTeacherById(newTeacherId);
        if (newTeacher == null) {
            throw new AuraHandledException('The selected teacher is invalid.');
        }

        String nextTypeSujet = (existing.Decision_Responsable__c == DECISION_ACCEPTED)
            ? TYPE_SUJET_IN_REVIEW
            : TYPE_SUJET_PENDING;

        proposition_sujet__c toUpdate = new proposition_sujet__c(
            Id = existing.Id,
            Encadrant_Souhaite__c = newTeacher.Id,
            Enseignant__c = null,
            Decision_Enseignant__c = DECISION_PENDING,
            Date_Decision_Enseignant__c = null,
            Type_Sujet__c = nextTypeSujet
        );
        repo.updateProposal(toUpdate);

        Etudiant__c etu = (Etudiant__c) existing.getSObject('Etudiant_Propose__r');
        PortalNotificationService.notifyTeacherChanged(existing, etu, newTeacher);
    }

    public static List<proposition_sujet__c> getTeacherIncomingRequests(Id teacherId, Integer rowLimit) {
        return new WorkflowRepo().findTeacherIncomingRequests(teacherId, rowLimit);
    }

    public static void submitTeacherDecision(
        Id teacherId,
        Id proposalId,
        String decision,
        String comment
    ) {
        if (teacherId == null) {
            throw new AuraHandledException('No Teacher record is linked to your account.');
        }
        if (proposalId == null) {
            throw new AuraHandledException('Proposition ID is required.');
        }
        if (decision != DECISION_ACCEPTED && decision != DECISION_REJECTED) {
            throw new AuraHandledException('Invalid teacher decision.');
        }
        if (!Schema.sObjectType.proposition_sujet__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to update subject propositions.');
        }

        WorkflowRepo repo = new WorkflowRepo();
        proposition_sujet__c existing = repo.lockProposition(proposalId);
        if (existing == null || existing.Etudiant_Propose__c == null) {
            throw new AuraHandledException('Supervision request not found.');
        }
        if (existing.Encadrant_Souhaite__c != teacherId && existing.Enseignant__c != teacherId) {
            throw new AuraHandledException('You are not the requested supervisor for this proposition.');
        }
        if (existing.Decision_Responsable__c == DECISION_REJECTED) {
            throw new AuraHandledException('This proposition has been permanently rejected by the Responsible.');
        }
        if (existing.Decision_Enseignant__c == decision) {
            return;
        }

        proposition_sujet__c toUpdate = new proposition_sujet__c(
            Id = existing.Id,
            Decision_Enseignant__c = decision,
            Date_Decision_Enseignant__c = Date.today()
        );

        Boolean accepted = (decision == DECISION_ACCEPTED);
        if (accepted) {
            if (hasAcceptedPfeOrProposition(existing.Etudiant_Propose__c, existing.Id)) {
                throw new AuraHandledException('This student already has an accepted PFE project.');
            }
            toUpdate.Enseignant__c = teacherId;
            existing.Enseignant__c = teacherId;
            existing.Decision_Enseignant__c = DECISION_ACCEPTED;

            if (existing.Decision_Responsable__c == DECISION_ACCEPTED) {
                toUpdate.Type_Sujet__c = TYPE_SUJET_ACCEPTED;
            } else {
                toUpdate.Type_Sujet__c = TYPE_SUJET_IN_REVIEW;
            }
        } else {
            toUpdate.Enseignant__c = null;
            existing.Enseignant__c = null;
            existing.Decision_Enseignant__c = DECISION_REJECTED;
            if (String.isNotBlank(comment)) {
                toUpdate.Commentaire_Decision__c = comment.trim();
            }
        }

        Savepoint sp = Database.setSavepoint();
        try {
            repo.updateProposal(toUpdate);

            if (accepted && existing.Decision_Responsable__c == DECISION_ACCEPTED) {
                createFinalSubjectOnce(existing, repo);
            }
        } catch (Exception ex) {
            Database.rollback(sp);
            throw ex;
        }

        Etudiant__c etu = (Etudiant__c) existing.getSObject('Etudiant_Propose__r');
        Enseignant__c teacher = repo.findTeacherById(teacherId);
        PortalNotificationService.notifyTeacherDecision(existing, etu, teacher, accepted, comment);
    }

    public static void processResponsibleDecision(
        proposition_sujet__c lockedProposal,
        String decision,
        String comment
    ) {
        if (lockedProposal == null) {
            throw new AuraHandledException('Subject proposal not found.');
        }
        Boolean isStudentProposal = lockedProposal.Etudiant_Propose__c != null;
        if (lockedProposal.Decision_Responsable__c == decision &&
            String.valueOf(lockedProposal.Commentaire_Decision__c) == String.valueOf(comment)) {
            return;
        }
        if (String.isNotBlank(lockedProposal.Decision_Responsable__c) &&
            lockedProposal.Decision_Responsable__c != DECISION_PENDING) {
            throw new AuraHandledException(
                'A Responsible decision has already been recorded for this proposition.'
            );
        }

        WorkflowRepo repo = new WorkflowRepo();
        if (decision == DECISION_ACCEPTED && isStudentProposal) {
            if (hasAcceptedPfeOrProposition(lockedProposal.Etudiant_Propose__c, lockedProposal.Id)) {
                throw new AuraHandledException('This student already has an accepted PFE project.');
            }
        }

        proposition_sujet__c toUpdate = new proposition_sujet__c(
            Id = lockedProposal.Id,
            Decision_Responsable__c = decision,
            Date_Decision_Responsable__c = Date.today(),
            Commentaire_Decision__c = comment
        );

        Boolean isFullyApproved = false;
        if (decision == DECISION_ACCEPTED) {
            if (!isStudentProposal || lockedProposal.Decision_Enseignant__c == DECISION_ACCEPTED) {
                toUpdate.Type_Sujet__c = TYPE_SUJET_ACCEPTED;
                isFullyApproved = true;
            } else {
                toUpdate.Type_Sujet__c = TYPE_SUJET_IN_REVIEW;
            }
        } else if (decision == DECISION_REJECTED) {
            toUpdate.Type_Sujet__c = TYPE_SUJET_REFUSED;
            toUpdate.Motif_Refus__c = comment;
        } else if (decision == DECISION_MODIFICATION) {
            toUpdate.Type_Sujet__c = TYPE_SUJET_MODIFICATION;
        }

        Boolean decisionChanged = lockedProposal.Decision_Responsable__c != decision;
        String previousDecision = lockedProposal.Decision_Responsable__c;
        Savepoint sp = Database.setSavepoint();
        try {
            lockedProposal.Decision_Responsable__c = decision;
            repo.updateProposal(toUpdate);

            if (isFullyApproved) {
                createFinalSubjectOnce(lockedProposal, repo);
            }
        } catch (Exception ex) {
            lockedProposal.Decision_Responsable__c = previousDecision;
            Database.rollback(sp);
            throw ex;
        }

        if (decisionChanged) {
            Etudiant__c etu = (Etudiant__c) lockedProposal.getSObject('Etudiant_Propose__r');
            Enseignant__c ens = (Enseignant__c) lockedProposal.getSObject('Enseignant__r');
            if (ens == null) {
                ens = (Enseignant__c) lockedProposal.getSObject('Encadrant_Souhaite__r');
            }
            PortalNotificationService.notifyResponsibleDecision(
                lockedProposal,
                etu,
                ens,
                decision,
                comment,
                isFullyApproved
            );
        }
    }

    public static proposition_sujet__c lockPropositionForResponsible(Id proposalId) {
        return new WorkflowRepo().lockProposition(proposalId);
    }

    private static void createFinalSubjectOnce(proposition_sujet__c prop, WorkflowRepo repo) {
        if (prop == null || repo.subjectExistsForProposal(prop.Id)) {
            return;
        }
        Savepoint sp = Database.setSavepoint();
        try {
            Sp_cialit__c spec = (Sp_cialit__c) prop.getSObject('Specialite__r');
            Id supervisorId = prop.Enseignant__c != null ? prop.Enseignant__c : prop.Encadrant_Souhaite__c;
            Boolean isStudentProp = prop.Etudiant_Propose__c != null;

            Sujet_PFE__c newSubject = new Sujet_PFE__c(
                Name = prop.Name,
                Description__c = prop.Description__c,
                Technologies_utilisees__c = prop.Technologies__c,
                Specialite__c = spec != null ? spec.Name : null,
                Encadrant__c = supervisorId,
                Etudiant_proposant__c = prop.Etudiant_Propose__c,
                Proposition_Sujet__c = prop.Id,
                Type_de_proposition__c = isStudentProp ? 'Étudiant' : 'Enseignant',
                Date_de_proposition__c = prop.Date_Proposition__c != null ? prop.Date_Proposition__c : Date.today(),
                Validation_Encadrant__c = 'Approuvé',
                D_cision_responsable__c = 'Accepté',
                Date_d_cision__c = Date.today(),
                Commentaire_responsable__c = prop.Commentaire_Decision__c,
                Decision_prise_par__c = UserInfo.getUserId(),
                Statut__c = isStudentProp ? 'Réservé' : 'Disponible'
            );
            repo.insertSubject(newSubject);

            Integer maxStudents = (prop.Nombre_Max_Etudiants__c != null && prop.Nombre_Max_Etudiants__c > 0)
                ? Integer.valueOf(prop.Nombre_Max_Etudiants__c)
                : 1;
            if (isStudentProp && maxStudents == 1) {
                createMonomeProjectOnce(prop, newSubject, supervisorId, repo);
            } else if (isStudentProp && maxStudents > 1) {
                createPreFormedBinomeProjectOnce(prop, newSubject, supervisorId, maxStudents, repo);
            }
        } catch (Exception ex) {
            Database.rollback(sp);
            throw ex;
        }
    }

    public static Boolean createAssignedPfeOnce(
        Id subjectId,
        Id groupId,
        Id supervisorId,
        Id leaderId
    ) {
        return insertAssignedPfeOnce(subjectId, groupId, supervisorId, leaderId, new WorkflowRepo());
    }

    private static Boolean insertAssignedPfeOnce(
        Id subjectId,
        Id groupId,
        Id supervisorId,
        Id leaderId,
        WorkflowRepo repo
    ) {
        if (subjectId == null || !repo.lockSubjectForPfe(subjectId) || repo.pfeExistsForSubject(subjectId)) {
            return false;
        }
        repo.insertPfe(new PFE__c(
            Sujet_PFE__c = subjectId,
            Groupe__c = groupId,
            Encadrant__c = supervisorId,
            Etudiant__c = leaderId,
            Statut__c = 'Affecté',
            Date_Debut__c = Date.today()
        ));
        return true;
    }

    private static void createPreFormedBinomeProjectOnce(
        proposition_sujet__c prop,
        Sujet_PFE__c confirmedSubject,
        Id supervisorId,
        Integer maxStudents,
        WorkflowRepo repo
    ) {
        Map<Id, Groupe_PFE__c> existingGroups = repo.findGroupsByProposalIds(new Set<Id>{ prop.Id });
        Groupe_PFE__c grp = existingGroups.get(prop.Id);
        if (grp == null) {
            return;
        }

        List<Membre_Groupe__c> activeMembers = new List<Membre_Groupe__c>();
        Set<Id> activeStudentIds = new Set<Id>();
        Boolean hasActiveLeader = false;
        for (Membre_Groupe__c mg : repo.findMembersByGroupIds(new Set<Id>{ grp.Id })) {
            if (mg.Statut__c == 'Actif' && mg.Etudiant__c != null) {
                activeMembers.add(mg);
                activeStudentIds.add(mg.Etudiant__c);
                if (mg.Etudiant__c == prop.Etudiant_Propose__c) {
                    hasActiveLeader = true;
                }
            }
        }

        if (activeMembers.size() < maxStudents) {
            return;
        }
        if (activeMembers.size() > maxStudents) {
            throw new AuraHandledException(
                'Active group members exceed the approved team size (' + maxStudents + ').'
            );
        }
        if (grp.Chef_equipe__c != prop.Etudiant_Propose__c || !hasActiveLeader) {
            throw new AuraHandledException('Pre-formed Binôme group must retain the proposing student as active leader.');
        }

        Etudiant__c ownerStu = (Etudiant__c) prop.getSObject('Etudiant_Propose__r');
        String expectedTrack = (ownerStu != null && ownerStu.isSet('Type_Etudiant__c')) ? ownerStu.Type_Etudiant__c : null;
        if (String.isBlank(expectedTrack)) {
            throw new AuraHandledException('Proposing student academic track could not be verified.');
        }
        for (Membre_Groupe__c mg : activeMembers) {
            String memberTrack = (mg.Etudiant__r != null && mg.Etudiant__r.isSet('Type_Etudiant__c'))
                ? mg.Etudiant__r.Type_Etudiant__c
                : null;
            if (memberTrack != expectedTrack) {
                throw new AuraHandledException(
                    'All active Binôme group members must belong to the same study path (' + expectedTrack + ').'
                );
            }
        }

        TeamFormationService.assertStudentsEligibleForNewPfe(activeStudentIds, grp.Id);

        if (grp.Nb_Max_Membres__c != maxStudents) {
            repo.updateGroup(new Groupe_PFE__c(Id = grp.Id, Nb_Max_Membres__c = maxStudents));
        }

        insertAssignedPfeOnce(confirmedSubject.Id, grp.Id, supervisorId, prop.Etudiant_Propose__c, repo);
    }

    private static void createMonomeProjectOnce(
        proposition_sujet__c prop,
        Sujet_PFE__c confirmedSubject,
        Id supervisorId,
        WorkflowRepo repo
    ) {
        if (repo.pfeExistsForSubject(confirmedSubject.Id)) {
            return;
        }
        Id studentId = prop.Etudiant_Propose__c;
        Map<Id, Groupe_PFE__c> existingGroups = repo.findGroupsByProposalIds(new Set<Id>{ prop.Id });
        Groupe_PFE__c grp = existingGroups.get(prop.Id);
        if (grp == null) {
            grp = new Groupe_PFE__c(
                Sujet__c = prop.Id,
                Chef_equipe__c = studentId,
                Nb_Max_Membres__c = 1
            );
            repo.insertGroup(grp);
        }

        Boolean hasActiveOwnerMember = false;
        for (Membre_Groupe__c mg : repo.findMembersByGroupIds(new Set<Id>{ grp.Id })) {
            if (mg.Statut__c == 'Actif' && mg.Etudiant__c == studentId) {
                hasActiveOwnerMember = true;
                break;
            }
        }
        if (!hasActiveOwnerMember) {
            repo.insertMembers(new List<Membre_Groupe__c>{
                new Membre_Groupe__c(
                    Groupe__c = grp.Id,
                    Etudiant__c = studentId,
                    Statut__c = 'Actif',
                    Est_Chef__c = true,
                    Date_Adhesion__c = Date.today()
                )
            });
        }

        insertAssignedPfeOnce(confirmedSubject.Id, grp.Id, supervisorId, studentId, repo);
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