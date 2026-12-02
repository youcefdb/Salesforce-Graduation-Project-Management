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

    public class ProjectRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String projectNumber;
        @AuraEnabled public String title;
        @AuraEnabled public String groupName;
        @AuraEnabled public String teamLeaderName;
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
            return [
                SELECT
                    Id, Name, Statut__c, Date_Debut__c, Date_Fin_Prevue__c,
                    Sujet__c, Sujet__r.Name,
                    Groupe__c, Groupe__r.Name, Groupe__r.Name__c,
                    Groupe__r.Chef_equipe__c, Groupe__r.Chef_equipe__r.Prenom__c, Groupe__r.Chef_equipe__r.Nom__c
                FROM PFE__c
                WHERE Encadrant__c = :teacherId
                ORDER BY CreatedDate DESC
                LIMIT :MAX_ROWS
            ];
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
        List<PFE__c> raw = new TeacherReader().findProjects(teacherId);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.READABLE, raw);

        for (PFE__c pfe : (List<PFE__c>) dec.getRecords()) {
            ProjectRow row = new ProjectRow();
            row.id = pfe.Id;
            row.projectNumber = pfe.Name;
            SObject subj = pfe.getSObject('Sujet__r');
            row.title = (subj != null && String.isNotBlank((String) subj.get('Name')))
                ? (String) subj.get('Name')
                : pfe.Name;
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
            }

            dto.totalCount++;
            if (row.status == 'En cours') {
                dto.activeCount++;
            } else if (row.status == 'Terminé' || row.status == 'Soutenu') {
                dto.completedCount++;
            }
            dto.projects.add(row);
        }

        return dto;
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
