public with sharing class TeacherPortalController {
    private static final Integer MAX_ROWS = 100;

    public class SupervisedProjectsDTO {
        @AuraEnabled public Integer totalCount;
        @AuraEnabled public Integer activeCount;
        @AuraEnabled public Integer completedCount;
        @AuraEnabled public List<ProjectRow> projects;

        public SupervisedProjectsDTO() {
            this.totalCount = 0;
            this.activeCount = 0;
            this.completedCount = 0;
            this.projects = new List<ProjectRow>();
        }
    }

    public class TeamMemberRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String fullName;
        @AuraEnabled public String matricule;
        @AuraEnabled public String studentTrack;
        @AuraEnabled public String specialty;
        @AuraEnabled public Boolean isLeader;
        @AuraEnabled public String membershipStatus;
    }

    public class ProjectRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String itemType;
        @AuraEnabled public String projectNumber;
        @AuraEnabled public String title;
        @AuraEnabled public String description;
        @AuraEnabled public String objectives;
        @AuraEnabled public String technologies;
        @AuraEnabled public String specialty;
        @AuraEnabled public String subjectType;
        @AuraEnabled public Date confirmationDate;
        @AuraEnabled public String supervisorName;
        @AuraEnabled public String groupName;
        @AuraEnabled public String teamLeaderName;
        @AuraEnabled public String studentName;
        @AuraEnabled public String studentMatricule;
        @AuraEnabled public String studentTrack;
        @AuraEnabled public String studentSpecialty;
        @AuraEnabled public String studentEmail;
        @AuraEnabled public Integer requestedGroupSize;
        @AuraEnabled public String requestedGroupSizeLabel;
        @AuraEnabled public String groupSelectionStatus;
        @AuraEnabled public Integer activeMembersCount;
        @AuraEnabled public List<String> memberNames;
        @AuraEnabled public List<TeamMemberRow> members;
        @AuraEnabled public String status;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date expectedEndDate;
    }

    public class MyProposalsDTO {
        @AuraEnabled public Integer totalCount;
        @AuraEnabled public Integer acceptedCount;
        @AuraEnabled public Integer pendingCount;
        @AuraEnabled public Integer attentionCount;
        @AuraEnabled public List<ProposalRow> proposals;

        public MyProposalsDTO() {
            this.totalCount = 0;
            this.acceptedCount = 0;
            this.pendingCount = 0;
            this.attentionCount = 0;
            this.proposals = new List<ProposalRow>();
        }
    }

    public class ProposalRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String title;
        @AuraEnabled public String description;
        @AuraEnabled public String technologies;
        @AuraEnabled public String specialtyName;
        @AuraEnabled public Date submissionDate;
        @AuraEnabled public String reviewStatus;
        @AuraEnabled public String responsibleComment;
    }

    public class IncomingRequestsDTO {
        @AuraEnabled public Integer totalCount;
        @AuraEnabled public Integer pendingCount;
        @AuraEnabled public Integer acceptedCount;
        @AuraEnabled public Integer refusedCount;
        @AuraEnabled public List<IncomingRequestItem> requests;

        public IncomingRequestsDTO() {
            this.totalCount = 0;
            this.pendingCount = 0;
            this.acceptedCount = 0;
            this.refusedCount = 0;
            this.requests = new List<IncomingRequestItem>();
        }
    }

    public class IncomingRequestItem {
        @AuraEnabled public Id id;
        @AuraEnabled public String title;
        @AuraEnabled public String description;
        @AuraEnabled public String technologies;
        @AuraEnabled public String specialtyName;
        @AuraEnabled public String subjectType;
        @AuraEnabled public Integer maxStudents;
        @AuraEnabled public Date submissionDate;
        @AuraEnabled public String studentName;
        @AuraEnabled public String studentMatricule;
        @AuraEnabled public String studentType;
        @AuraEnabled public String studentSpecialty;
        @AuraEnabled public String requestedTeacherName;
        @AuraEnabled public String teacherDecision;
        @AuraEnabled public Date teacherDecisionDate;
        @AuraEnabled public String responsibleDecision;
        @AuraEnabled public Date responsibleDecisionDate;
        @AuraEnabled public String comment;
        @AuraEnabled public Boolean canDecide;
    }

    private without sharing class TeacherReader {
        public Id findTeacherId(Id userId) {
            List<Enseignant__c> rows = Database.queryWithBinds(
                'SELECT Id ' +
                'FROM Enseignant__c ' +
                'WHERE Utilisateur_Salesforce__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 1',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0].Id;
        }

        public List<PFE__c> findProjects(Id teacherId) {
            return Database.queryWithBinds(
                'SELECT Id, Name, Statut__c, Date_Debut__c, Date_Fin_Prevue__c, ' +
                'Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c, ' +
                'Sujet_PFE__c, Sujet_PFE__r.Name, Sujet_PFE__r.Description__c, Sujet_PFE__r.Objectifs_du_sujet__c, ' +
                'Sujet_PFE__r.Technologies_utilisees__c, Sujet_PFE__r.Specialite__c, ' +
                'Sujet_PFE__r.Date_d_cision__c, Sujet_PFE__r.Type_de_proposition__c, ' +
                'Sujet_PFE__r.Etudiant_proposant__r.Prenom__c, Sujet_PFE__r.Etudiant_proposant__r.Nom__c, ' +
                'Sujet_PFE__r.Etudiant_proposant__r.Matricule__c, Sujet_PFE__r.Etudiant_proposant__r.Type_Etudiant__c, ' +
                'Sujet_PFE__r.Etudiant_proposant__r.Specialite__c, Sujet_PFE__r.Etudiant_proposant__r.Email__c, ' +
                'Sujet_PFE__r.Proposition_Sujet__r.Type_Sujets__c, Sujet_PFE__r.Proposition_Sujet__r.Nombre_Max_Etudiants__c, ' +
                'Sujet__c, Sujet__r.Name, ' +
                'Groupe__c, Groupe__r.Name, Groupe__r.Name__c, ' +
                'Groupe__r.Chef_equipe__c, Groupe__r.Chef_equipe__r.Prenom__c, Groupe__r.Chef_equipe__r.Nom__c ' +
                'FROM PFE__c ' +
                'WHERE Encadrant__c = :teacherId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT :rowLimit',
                new Map<String, Object>{
                    'teacherId' => teacherId,
                    'rowLimit' => MAX_ROWS
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Sujet_PFE__c> findConfirmedStudentSubjects(Id teacherId) {
            return Database.queryWithBinds(
                'SELECT Id, Name, Description__c, Objectifs_du_sujet__c, Technologies_utilisees__c, ' +
                'Specialite__c, Statut__c, Date_de_proposition__c, Date_d_cision__c, Type_de_proposition__c, ' +
                'Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c, ' +
                'Proposition_Sujet__c, Proposition_Sujet__r.Type_Sujets__c, Proposition_Sujet__r.Nombre_Max_Etudiants__c, ' +
                'Etudiant_proposant__c, Etudiant_proposant__r.Prenom__c, Etudiant_proposant__r.Nom__c, ' +
                'Etudiant_proposant__r.Matricule__c, Etudiant_proposant__r.Type_Etudiant__c, ' +
                'Etudiant_proposant__r.Specialite__c, Etudiant_proposant__r.Email__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Encadrant__c = :teacherId ' +
                'AND Statut__c NOT IN (\'Archivé\', \'Refusé\') ' +
                'AND (Proposition_Sujet__c != null OR Etudiant_proposant__c != null OR Type_de_proposition__c = \'Étudiant\') ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT :rowLimit',
                new Map<String, Object>{
                    'teacherId' => teacherId,
                    'rowLimit' => MAX_ROWS
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Membre_Groupe__c> findActiveMembersByGroupIds(Set<Id> groupIds) {
            if (groupIds == null || groupIds.isEmpty()) {
                return new List<Membre_Groupe__c>();
            }
            return Database.queryWithBinds(
                'SELECT Id, Groupe__c, Est_Chef__c, Statut__c, ' +
                'Etudiant__c, Etudiant__r.Prenom__c, Etudiant__r.Nom__c, ' +
                'Etudiant__r.Matricule__c, Etudiant__r.Type_Etudiant__c, Etudiant__r.Specialite__c ' +
                'FROM Membre_Groupe__c ' +
                'WHERE Groupe__c IN :groupIds AND Statut__c = \'Actif\' ' +
                'ORDER BY Est_Chef__c DESC, CreatedDate ASC',
                new Map<String, Object>{ 'groupIds' => groupIds },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<proposition_sujet__c> findProposals(Id teacherId) {
            return [
                SELECT
                    Id, Name, Description__c, Technologies__c,
                    Specialite__c, Specialite__r.Name,
                    Date_Proposition__c, Decision_Responsable__c, Commentaire_Decision__c
                FROM proposition_sujet__c
                WHERE Enseignant__c = :teacherId
                ORDER BY Date_Proposition__c DESC NULLS LAST, CreatedDate DESC
                LIMIT :MAX_ROWS
            ];
        }
    }

    private static Id requireTeacherId() {
        if (!Schema.sObjectType.Enseignant__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to access Teacher records.');
        }
        Id teacherId = new TeacherReader().findTeacherId(UserInfo.getUserId());
        if (teacherId == null) {
            throw new AuraHandledException('No Teacher record is linked to your account.');
        }
        return teacherId;
    }

    @AuraEnabled(cacheable=true)
    public static SupervisedProjectsDTO getSupervisedProjects() {
        Id teacherId = requireTeacherId();
        if (!Schema.sObjectType.PFE__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to access PFE project records.');
        }

        SupervisedProjectsDTO dto = new SupervisedProjectsDTO();
        TeacherReader reader = new TeacherReader();
        List<PFE__c> raw = reader.findProjects(teacherId);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.READABLE, raw);
        List<PFE__c> readablePfes = (List<PFE__c>) dec.getRecords();

        Set<Id> linkedSubjectIds = new Set<Id>();
        Set<Id> linkedProposalIds = new Set<Id>();
        Set<Id> groupIds = new Set<Id>();
        // Read link IDs from raw list so FLS stripping never causes double-counting
        for (PFE__c pfe : raw) {
            if (pfe.isSet('Sujet_PFE__c') && pfe.Sujet_PFE__c != null) {
                linkedSubjectIds.add(pfe.Sujet_PFE__c);
            }
            if (pfe.isSet('Sujet__c') && pfe.Sujet__c != null) {
                linkedProposalIds.add(pfe.Sujet__c);
            }
            if (pfe.isSet('Groupe__c') && pfe.Groupe__c != null) {
                groupIds.add(pfe.Groupe__c);
            }
        }

        Map<Id, List<TeamMemberRow>> membersByGroup = new Map<Id, List<TeamMemberRow>>();
        for (Membre_Groupe__c mg : reader.findActiveMembersByGroupIds(groupIds)) {
            Etudiant__c mEtu = (Etudiant__c) mg.getSObject('Etudiant__r');
            if (mEtu == null) {
                continue;
            }
            String fullName = joinName(mEtu.Prenom__c, mEtu.Nom__c);
            if (String.isBlank(fullName)) {
                continue;
            }
            TeamMemberRow mRow = new TeamMemberRow();
            mRow.id = mg.Id;
            mRow.fullName = fullName;
            mRow.matricule = mEtu.isSet('Matricule__c') ? mEtu.Matricule__c : null;
            mRow.studentTrack = mEtu.isSet('Type_Etudiant__c') ? mEtu.Type_Etudiant__c : null;
            mRow.specialty = mEtu.isSet('Specialite__c') ? mEtu.Specialite__c : null;
            mRow.isLeader = mg.isSet('Est_Chef__c') && mg.Est_Chef__c == true;
            mRow.membershipStatus = mg.isSet('Statut__c') ? mg.Statut__c : 'Actif';
            if (!membersByGroup.containsKey(mg.Groupe__c)) {
                membersByGroup.put(mg.Groupe__c, new List<TeamMemberRow>());
            }
            membersByGroup.get(mg.Groupe__c).add(mRow);
        }

        for (PFE__c pfe : readablePfes) {
            ProjectRow row = new ProjectRow();
            row.id = pfe.Id;
            row.itemType = 'PFE';
            row.projectNumber = pfe.Name;
            row.memberNames = new List<String>();
            row.members = new List<TeamMemberRow>();
            row.activeMembersCount = 0;

            Sujet_PFE__c confirmedSubj = (Sujet_PFE__c) pfe.getSObject('Sujet_PFE__r');
            SObject legacySubj = pfe.getSObject('Sujet__r');
            if (confirmedSubj != null && String.isNotBlank(confirmedSubj.Name)) {
                row.title = confirmedSubj.Name;
                populateSubjectFields(row, confirmedSubj);
            } else if (legacySubj != null && String.isNotBlank((String) legacySubj.get('Name'))) {
                row.title = (String) legacySubj.get('Name');
            } else {
                row.title = pfe.Name;
            }
            Enseignant__c pfeSup = (Enseignant__c) pfe.getSObject('Encadrant__r');
            if (pfeSup != null) {
                row.supervisorName = joinName(
                    pfeSup.isSet('Prenom__c') ? pfeSup.Prenom__c : null,
                    pfeSup.isSet('Nom__c') ? pfeSup.Nom__c : null
                );
            }
            row.status = pfe.isSet('Statut__c') ? pfe.Statut__c : null;
            row.startDate = pfe.isSet('Date_Debut__c') ? pfe.Date_Debut__c : null;
            row.expectedEndDate = pfe.isSet('Date_Fin_Prevue__c') ? pfe.Date_Fin_Prevue__c : null;

            Groupe_PFE__c grp = (Groupe_PFE__c) pfe.getSObject('Groupe__r');
            if (grp != null) {
                row.groupName = (grp.isSet('Name__c') && String.isNotBlank(grp.Name__c)) ? grp.Name__c : grp.Name;
                Etudiant__c leader = (Etudiant__c) grp.getSObject('Chef_equipe__r');
                if (leader != null) {
                    row.teamLeaderName = joinName(
                        leader.isSet('Prenom__c') ? leader.Prenom__c : null,
                        leader.isSet('Nom__c') ? leader.Nom__c : null
                    );
                }
                if (membersByGroup.containsKey(grp.Id)) {
                    row.members = membersByGroup.get(grp.Id);
                    row.activeMembersCount = row.members.size();
                    for (TeamMemberRow mRow : row.members) {
                        row.memberNames.add(mRow.fullName);
                        if (mRow.isLeader && String.isBlank(row.teamLeaderName)) {
                            row.teamLeaderName = mRow.fullName;
                        }
                    }
                }
            }

            dto.totalCount++;
            if (row.status == 'En cours') {
                dto.activeCount++;
            } else if (row.status == 'Terminé' || row.status == 'Soutenu') {
                dto.completedCount++;
            }
            dto.projects.add(row);
        }

        // Also include confirmed student-originated subjects awaiting group selection / PFE__c creation
        if (Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
            List<Sujet_PFE__c> confirmedSubjects = (List<Sujet_PFE__c>) Security.stripInaccessible(
                AccessType.READABLE,
                reader.findConfirmedStudentSubjects(teacherId)
            ).getRecords();
            for (Sujet_PFE__c subj : confirmedSubjects) {
                if (linkedSubjectIds.contains(subj.Id)) {
                    continue;
                }
                if (subj.isSet('Proposition_Sujet__c') && subj.Proposition_Sujet__c != null &&
                    linkedProposalIds.contains(subj.Proposition_Sujet__c)) {
                    continue;
                }
                ProjectRow row = new ProjectRow();
                row.id = subj.Id;
                row.itemType = 'Confirmed Subject';
                row.title = subj.Name;
                row.status = subj.isSet('Statut__c') ? subj.Statut__c : 'Réservé';
                row.startDate = subj.isSet('Date_de_proposition__c') ? subj.Date_de_proposition__c : null;
                row.groupSelectionStatus = 'Awaiting Group Selection';
                row.activeMembersCount = 0;
                row.memberNames = new List<String>();
                row.members = new List<TeamMemberRow>();
                populateSubjectFields(row, subj);
                Enseignant__c subjSup = (Enseignant__c) subj.getSObject('Encadrant__r');
                if (subjSup != null) {
                    row.supervisorName = joinName(
                        subjSup.isSet('Prenom__c') ? subjSup.Prenom__c : null,
                        subjSup.isSet('Nom__c') ? subjSup.Nom__c : null
                    );
                }
                dto.totalCount++;
                dto.activeCount++;
                dto.projects.add(row);
            }
        }

        return dto;
    }

    private static void populateSubjectFields(ProjectRow row, Sujet_PFE__c subj) {
        row.description = subj.isSet('Description__c') ? subj.Description__c : null;
        row.objectives = subj.isSet('Objectifs_du_sujet__c') ? subj.Objectifs_du_sujet__c : null;
        row.technologies = subj.isSet('Technologies_utilisees__c') ? subj.Technologies_utilisees__c : null;
        row.specialty = subj.isSet('Specialite__c') ? subj.Specialite__c : null;
        row.confirmationDate = (subj.isSet('Date_d_cision__c') && subj.Date_d_cision__c != null)
            ? subj.Date_d_cision__c.date()
            : null;

        proposition_sujet__c prop = (proposition_sujet__c) subj.getSObject('Proposition_Sujet__r');
        if (prop != null) {
            row.subjectType = prop.isSet('Type_Sujets__c') ? prop.Type_Sujets__c : null;
            if (prop.isSet('Nombre_Max_Etudiants__c') && prop.Nombre_Max_Etudiants__c != null) {
                row.requestedGroupSize = Integer.valueOf(prop.Nombre_Max_Etudiants__c);
                row.requestedGroupSizeLabel = row.requestedGroupSize == 2
                    ? 'Binôme (2 students)'
                    : 'Monôme (1 student)';
            }
        }

        Etudiant__c propStudent = (Etudiant__c) subj.getSObject('Etudiant_proposant__r');
        if (propStudent != null) {
            row.studentName = joinName(
                propStudent.isSet('Prenom__c') ? propStudent.Prenom__c : null,
                propStudent.isSet('Nom__c') ? propStudent.Nom__c : null
            );
            row.studentMatricule = propStudent.isSet('Matricule__c') ? propStudent.Matricule__c : null;
            row.studentTrack = propStudent.isSet('Type_Etudiant__c') ? propStudent.Type_Etudiant__c : null;
            row.studentSpecialty = propStudent.isSet('Specialite__c') ? propStudent.Specialite__c : null;
            row.studentEmail = propStudent.isSet('Email__c') ? propStudent.Email__c : null;
        }
    }

    @AuraEnabled(cacheable=true)
    public static MyProposalsDTO getMyProposals() {
        Id teacherId = requireTeacherId();
        if (!Schema.sObjectType.proposition_sujet__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to access subject proposal records.');
        }

        MyProposalsDTO dto = new MyProposalsDTO();
        List<proposition_sujet__c> raw = new TeacherReader().findProposals(teacherId);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.READABLE, raw);

        for (proposition_sujet__c prop : (List<proposition_sujet__c>) dec.getRecords()) {
            ProposalRow row = new ProposalRow();
            row.id = prop.Id;
            row.title = prop.Name;
            row.description = prop.isSet('Description__c') ? prop.Description__c : null;
            row.technologies = prop.isSet('Technologies__c') ? prop.Technologies__c : null;
            Sp_cialit__c spec = (Sp_cialit__c) prop.getSObject('Specialite__r');
            row.specialtyName = (spec != null && spec.isSet('Name')) ? spec.Name : null;
            row.submissionDate = prop.isSet('Date_Proposition__c') ? prop.Date_Proposition__c : null;
            row.reviewStatus = prop.isSet('Decision_Responsable__c') ? prop.Decision_Responsable__c : null;
            row.responsibleComment = prop.isSet('Commentaire_Decision__c') ? prop.Commentaire_Decision__c : null;

            dto.totalCount++;
            if (row.reviewStatus == 'Acceptée') {
                dto.acceptedCount++;
            } else if (row.reviewStatus == 'En attente') {
                dto.pendingCount++;
            } else if (row.reviewStatus == 'Refusée' || row.reviewStatus == 'Modification demandée') {
                dto.attentionCount++;
            }
            dto.proposals.add(row);
        }

        return dto;
    }

    @AuraEnabled(cacheable=true)
    public static IncomingRequestsDTO getIncomingSupervisionRequests() {
        Id teacherId = requireTeacherId();
        if (!Schema.sObjectType.proposition_sujet__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to access subject proposition requests.');
        }

        IncomingRequestsDTO dto = new IncomingRequestsDTO();
        List<proposition_sujet__c> raw = PropositionWorkflowService.getTeacherIncomingRequests(teacherId, MAX_ROWS);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.READABLE, raw);

        for (proposition_sujet__c prop : (List<proposition_sujet__c>) dec.getRecords()) {
            IncomingRequestItem item = new IncomingRequestItem();
            item.id = prop.Id;
            item.title = prop.Name;
            item.description = prop.isSet('Description__c') ? prop.Description__c : null;
            item.technologies = prop.isSet('Technologies__c') ? prop.Technologies__c : null;
            item.subjectType = prop.isSet('Type_Sujets__c') ? prop.Type_Sujets__c : null;
            item.maxStudents = (prop.isSet('Nombre_Max_Etudiants__c') && prop.Nombre_Max_Etudiants__c != null)
                ? Integer.valueOf(prop.Nombre_Max_Etudiants__c)
                : null;
            item.submissionDate = prop.isSet('Date_Proposition__c') ? prop.Date_Proposition__c : null;
            item.teacherDecision = prop.isSet('Decision_Enseignant__c') ? prop.Decision_Enseignant__c : null;
            item.teacherDecisionDate = prop.isSet('Date_Decision_Enseignant__c') ? prop.Date_Decision_Enseignant__c : null;
            item.responsibleDecision = prop.isSet('Decision_Responsable__c') ? prop.Decision_Responsable__c : null;
            item.responsibleDecisionDate = prop.isSet('Date_Decision_Responsable__c') ? prop.Date_Decision_Responsable__c : null;
            item.comment = prop.isSet('Commentaire_Decision__c') ? prop.Commentaire_Decision__c : null;

            Sp_cialit__c spec = (Sp_cialit__c) prop.getSObject('Specialite__r');
            item.specialtyName = (spec != null && spec.isSet('Name')) ? spec.Name : null;

            Etudiant__c etu = (Etudiant__c) prop.getSObject('Etudiant_Propose__r');
            if (etu != null) {
                item.studentName = joinName(
                    etu.isSet('Prenom__c') ? etu.Prenom__c : null,
                    etu.isSet('Nom__c') ? etu.Nom__c : null
                );
                item.studentMatricule = etu.isSet('Matricule__c') ? etu.Matricule__c : null;
                item.studentType = etu.isSet('Type_Etudiant__c') ? etu.Type_Etudiant__c : null;
                item.studentSpecialty = etu.isSet('Specialite__c') ? etu.Specialite__c : null;
            }

            Enseignant__c reqEns = (Enseignant__c) prop.getSObject('Encadrant_Souhaite__r');
            if (reqEns != null) {
                item.requestedTeacherName = joinName(
                    reqEns.isSet('Prenom__c') ? reqEns.Prenom__c : null,
                    reqEns.isSet('Nom__c') ? reqEns.Nom__c : null
                );
            }

            item.canDecide = (
                item.teacherDecision == PropositionWorkflowService.DECISION_PENDING &&
                item.responsibleDecision != PropositionWorkflowService.DECISION_REJECTED
            );

            dto.totalCount++;
            if (item.teacherDecision == PropositionWorkflowService.DECISION_ACCEPTED) {
                dto.acceptedCount++;
            } else if (item.teacherDecision == PropositionWorkflowService.DECISION_REJECTED) {
                dto.refusedCount++;
            } else {
                dto.pendingCount++;
            }
            dto.requests.add(item);
        }

        return dto;
    }

    @AuraEnabled
    public static void submitSupervisionDecision(Id proposalId, String decision, String comment) {
        Id teacherId = requireTeacherId();
        PropositionWorkflowService.submitTeacherDecision(teacherId, proposalId, decision, comment);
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