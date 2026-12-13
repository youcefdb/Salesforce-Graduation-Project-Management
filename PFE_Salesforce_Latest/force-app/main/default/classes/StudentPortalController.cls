public with sharing class StudentPortalController {
    public class StudentDashboardDTO {
        @AuraEnabled public String studentName;
        @AuraEnabled public String studentType;
        @AuraEnabled public String matricule;
        @AuraEnabled public String specialty;
        @AuraEnabled public Integer myProposalsCount;
        @AuraEnabled public Integer availableSubjectsCount;
        @AuraEnabled public Integer unreadNotificationsCount;
        @AuraEnabled public Boolean hasActivePfe;
        @AuraEnabled public String activePfeTitle;
        @AuraEnabled public String activePfeStatus;
        @AuraEnabled public String supervisorName;
        @AuraEnabled public List<String> warnings;

        public StudentDashboardDTO() {
            this.myProposalsCount = 0;
            this.availableSubjectsCount = 0;
            this.unreadNotificationsCount = 0;
            this.hasActivePfe = false;
            this.warnings = new List<String>();
        }
    }

    public class AvailableSubjectItem {
        @AuraEnabled public Id id;
        @AuraEnabled public String title;
        @AuraEnabled public String description;
        @AuraEnabled public String objectives;
        @AuraEnabled public String technologies;
        @AuraEnabled public String specialty;
        @AuraEnabled public String supervisorName;
        @AuraEnabled public String status;
    }

    public class StudentProposalItem {
        @AuraEnabled public Id id;
        @AuraEnabled public String title;
        @AuraEnabled public String description;
        @AuraEnabled public String technologies;
        @AuraEnabled public Id specialiteId;
        @AuraEnabled public String specialiteName;
        @AuraEnabled public Id requestedTeacherId;
        @AuraEnabled public String requestedTeacherName;
        @AuraEnabled public String acceptedTeacherName;
        @AuraEnabled public Date submissionDate;
        @AuraEnabled public String decision;
        @AuraEnabled public String teacherDecision;
        @AuraEnabled public Date teacherDecisionDate;
        @AuraEnabled public Date responsibleDecisionDate;
        @AuraEnabled public String comment;
        @AuraEnabled public String refusalReason;
        @AuraEnabled public String typeSujet;
        @AuraEnabled public String subjectType;
        @AuraEnabled public Integer maxStudents;
        @AuraEnabled public Id groupId;
        @AuraEnabled public String groupName;
        @AuraEnabled public List<Id> groupMemberIds;
        @AuraEnabled public List<String> groupMemberNames;
        @AuraEnabled public Boolean canEdit;
        @AuraEnabled public Boolean canChangeTeacher;
        @AuraEnabled public Boolean isClosedRejected;
    }

    public class StudentPfeDTO {
        @AuraEnabled public Boolean hasActivePfe;
        @AuraEnabled public Boolean hasConfirmedSubject;
        @AuraEnabled public Id confirmedSubjectId;
        @AuraEnabled public String confirmedSubjectTitle;
        @AuraEnabled public String confirmedSubjectDescription;
        @AuraEnabled public String confirmedSubjectTechnologies;
        @AuraEnabled public String confirmedSubjectSpecialty;
        @AuraEnabled public String confirmedSubjectStatus;
        @AuraEnabled public String confirmedSubjectSupervisorName;
        @AuraEnabled public Integer confirmedSubjectMaxStudents;
        @AuraEnabled public Boolean canSelectTeamMembers;
        @AuraEnabled public TeamFormationService.TeamStatusDTO teamStatus;
        @AuraEnabled public List<TeamFormationService.InvitationDTO> incomingInvitations;
        @AuraEnabled public Boolean hasAcceptedProposition;
        @AuraEnabled public Boolean isSubmissionPeriodOpen;
        @AuraEnabled public String submissionPeriodMessage;
        @AuraEnabled public Boolean canSubmitNewProposition;
        @AuraEnabled public Id studentSpecialtyId;
        @AuraEnabled public String studentSpecialtyName;
        @AuraEnabled public String studentSpecialtyError;
        @AuraEnabled public String pfeTitle;
        @AuraEnabled public String pfeDescription;
        @AuraEnabled public String pfeTechnologies;
        @AuraEnabled public String pfeSpecialty;
        @AuraEnabled public String pfeStatus;
        @AuraEnabled public String groupName;
        @AuraEnabled public List<String> pfeMemberNames;
        @AuraEnabled public String supervisorName;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date expectedEndDate;
        @AuraEnabled public List<StudentProposalItem> myProposals;
        @AuraEnabled public List<AvailableSubjectItem> availableSubjects;
        @AuraEnabled public List<PropositionWorkflowService.LookupOptionDTO> specialties;
        @AuraEnabled public List<PropositionWorkflowService.LookupOptionDTO> teachers;
        @AuraEnabled public List<PropositionWorkflowService.LookupOptionDTO> studentOptions;
        @AuraEnabled public List<String> warnings;

        public StudentPfeDTO() {
            this.hasActivePfe = false;
            this.hasConfirmedSubject = false;
            this.canSelectTeamMembers = false;
            this.incomingInvitations = new List<TeamFormationService.InvitationDTO>();
            this.pfeMemberNames = new List<String>();
            this.hasAcceptedProposition = false;
            this.isSubmissionPeriodOpen = false;
            this.canSubmitNewProposition = false;
            this.myProposals = new List<StudentProposalItem>();
            this.availableSubjects = new List<AvailableSubjectItem>();
            this.specialties = new List<PropositionWorkflowService.LookupOptionDTO>();
            this.teachers = new List<PropositionWorkflowService.LookupOptionDTO>();
            this.studentOptions = new List<PropositionWorkflowService.LookupOptionDTO>();
            this.warnings = new List<String>();
        }
    }

    private without sharing class StudentReader {
        public List<Etudiant__c> findStudent(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Prenom__c, Nom__c, Type_Etudiant__c, Matricule__c, Specialite__c ' +
                'FROM Etudiant__c ' +
                'WHERE Utilisateur_Salesforce__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 1',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<PFE__c> findStudentPfe(Id studentId) {
            return PropositionWorkflowService.getActiveStudentPfes(studentId);
        }

        public List<proposition_sujet__c> findStudentProposals(Id studentId) {
            return [
                SELECT
                    Id, Name, Description__c, Technologies__c, Type_Sujet__c, Type_Sujets__c,
                    Nombre_Max_Etudiants__c, Date_Proposition__c,
                    Specialite__c, Specialite__r.Name,
                    Encadrant_Souhaite__c, Encadrant_Souhaite__r.Prenom__c, Encadrant_Souhaite__r.Nom__c,
                    Enseignant__c, Enseignant__r.Prenom__c, Enseignant__r.Nom__c,
                    Decision_Enseignant__c, Date_Decision_Enseignant__c,
                    Decision_Responsable__c, Date_Decision_Responsable__c,
                    Commentaire_Decision__c, Motif_Refus__c
                FROM proposition_sujet__c
                WHERE Etudiant_Propose__c = :studentId
                ORDER BY Date_Proposition__c DESC NULLS LAST, CreatedDate DESC
                LIMIT 50
            ];
        }

        public Integer countStudentProposals(Id studentId) {
            return [SELECT COUNT() FROM proposition_sujet__c WHERE Etudiant_Propose__c = :studentId];
        }

        public Integer countAvailableSubjects() {
            return [
                SELECT COUNT()
                FROM Sujet_PFE__c
                WHERE Statut__c = 'Disponible'
                  AND Proposition_Sujet__c = null
                  AND Etudiant_proposant__c = null
                  AND (Type_de_proposition__c = null OR Type_de_proposition__c != 'Étudiant')
            ];
        }

        public List<Sujet_PFE__c> findAvailableSubjects() {
            return [
                SELECT
                    Id, Name, Description__c, Objectifs_du_sujet__c, Technologies_utilisees__c, Specialite__c, Statut__c,
                    Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c
                FROM Sujet_PFE__c
                WHERE Statut__c = 'Disponible'
                  AND Proposition_Sujet__c = null
                  AND Etudiant_proposant__c = null
                  AND (Type_de_proposition__c = null OR Type_de_proposition__c != 'Étudiant')
                ORDER BY CreatedDate DESC
                LIMIT 50
            ];
        }

        public Integer countUnreadNotifications(Id userId) {
            return [
                SELECT COUNT()
                FROM Notification__c
                WHERE Destinataire__c = :userId AND Lu__c = false
            ];
        }
    }

    private static Etudiant__c requireStudent() {
        if (!Schema.sObjectType.Etudiant__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to access Student records.');
        }
        List<Etudiant__c> raw = new StudentReader().findStudent(UserInfo.getUserId());
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.READABLE, raw);
        List<Etudiant__c> students = (List<Etudiant__c>) dec.getRecords();
        if (students.isEmpty()) {
            throw new AuraHandledException('No Student record is linked to your account.');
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
        dto.specialty = s.isSet('Specialite__c') ? s.Specialite__c : null;

        StudentReader reader = new StudentReader();

        if (!Schema.sObjectType.PFE__c.isAccessible()) {
            dto.warnings.add('You do not have permission to read PFE records.');
        } else {
            List<PFE__c> pfes = (List<PFE__c>) Security.stripInaccessible(
                AccessType.READABLE,
                reader.findStudentPfe(s.Id)
            ).getRecords();
            if (!pfes.isEmpty()) {
                PFE__c pfe = pfes[0];
                dto.hasActivePfe = true;
                SObject confirmedSubj = pfe.getSObject('Sujet_PFE__r');
                SObject legacySubj = pfe.getSObject('Sujet__r');
                if (confirmedSubj != null && String.isNotBlank((String) confirmedSubj.get('Name'))) {
                    dto.activePfeTitle = (String) confirmedSubj.get('Name');
                } else if (legacySubj != null && String.isNotBlank((String) legacySubj.get('Name'))) {
                    dto.activePfeTitle = (String) legacySubj.get('Name');
                } else {
                    dto.activePfeTitle = pfe.Name;
                }
                dto.activePfeStatus = pfe.isSet('Statut__c') ? pfe.Statut__c : null;
                Enseignant__c ens = (Enseignant__c) pfe.getSObject('Encadrant__r');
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
            dto.warnings.add('You do not have permission to read available PFE subjects.');
        } else {
            dto.availableSubjectsCount = reader.countAvailableSubjects();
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

        // Single query for active memberships shared across PFE and confirmed-subject lookups
        Set<Id> activeGroupIds = new Set<Id>();
        Set<Id> groupProposalIds = new Set<Id>();
        for (Membre_Groupe__c mg : PropositionWorkflowService.getActiveStudentMemberships(s.Id)) {
            if (mg.Groupe__c != null) {
                activeGroupIds.add(mg.Groupe__c);
            }
            if (mg.Groupe__r != null && mg.Groupe__r.Sujet__c != null) {
                groupProposalIds.add(mg.Groupe__r.Sujet__c);
            }
        }

        if (!Schema.sObjectType.PFE__c.isAccessible()) {
            dto.warnings.add('You do not have permission to read PFE records.');
        } else {
            List<PFE__c> pfes = (List<PFE__c>) Security.stripInaccessible(
                AccessType.READABLE,
                PropositionWorkflowService.getActiveStudentPfes(s.Id, activeGroupIds)
            ).getRecords();
            if (!pfes.isEmpty()) {
                PFE__c pfe = pfes[0];
                dto.hasActivePfe = true;
                SObject confirmedSubj = pfe.getSObject('Sujet_PFE__r');
                SObject legacySubj = pfe.getSObject('Sujet__r');
                if (confirmedSubj != null && String.isNotBlank((String) confirmedSubj.get('Name'))) {
                    dto.pfeTitle = (String) confirmedSubj.get('Name');
                    dto.pfeDescription = (String) confirmedSubj.get('Description__c');
                    dto.pfeTechnologies = (String) confirmedSubj.get('Technologies_utilisees__c');
                    dto.pfeSpecialty = (String) confirmedSubj.get('Specialite__c');
                } else if (legacySubj != null && String.isNotBlank((String) legacySubj.get('Name'))) {
                    dto.pfeTitle = (String) legacySubj.get('Name');
                    dto.pfeDescription = (String) legacySubj.get('Description__c');
                    dto.pfeTechnologies = (String) legacySubj.get('Technologies__c');
                } else {
                    dto.pfeTitle = pfe.Name;
                }
                dto.pfeStatus = pfe.isSet('Statut__c') ? pfe.Statut__c : null;
                dto.startDate = pfe.isSet('Date_Debut__c') ? pfe.Date_Debut__c : null;
                dto.expectedEndDate = pfe.isSet('Date_Fin_Prevue__c') ? pfe.Date_Fin_Prevue__c : null;
                Groupe_PFE__c grp = (Groupe_PFE__c) pfe.getSObject('Groupe__r');
                if (grp != null) {
                    dto.groupName = (grp.isSet('Name__c') && String.isNotBlank(grp.Name__c)) ? grp.Name__c : grp.Name;
                    for (Membre_Groupe__c mg : PropositionWorkflowService.getMembersByGroupIds(new Set<Id>{ grp.Id })) {
                        if (mg.Statut__c != 'Actif') {
                            continue;
                        }
                        Etudiant__c mEtu = (Etudiant__c) mg.getSObject('Etudiant__r');
                        if (mEtu != null) {
                            String mName = joinName(mEtu.Prenom__c, mEtu.Nom__c);
                            if (String.isNotBlank(mName)) {
                                dto.pfeMemberNames.add(mName);
                            }
                        }
                    }
                }
                Enseignant__c ens = (Enseignant__c) pfe.getSObject('Encadrant__r');
                if (ens != null) {
                    dto.supervisorName = joinName(
                        ens.isSet('Prenom__c') ? ens.Prenom__c : null,
                        ens.isSet('Nom__c') ? ens.Nom__c : null
                    );
                }
            }
        }

        if (!Schema.sObjectType.proposition_sujet__c.isAccessible()) {
            dto.warnings.add('You do not have permission to read your subject proposals.');
        } else {
            List<proposition_sujet__c> props = (List<proposition_sujet__c>) Security.stripInaccessible(
                AccessType.READABLE,
                reader.findStudentProposals(s.Id)
            ).getRecords();
            Set<Id> proposalIds = new Set<Id>();
            for (proposition_sujet__c p : props) {
                proposalIds.add(p.Id);
            }
            Map<Id, Groupe_PFE__c> groupsByProp = PropositionWorkflowService.getGroupsByProposalIds(proposalIds);
            Set<Id> groupIds = new Set<Id>();
            for (Groupe_PFE__c g : groupsByProp.values()) {
                groupIds.add(g.Id);
            }
            Map<Id, List<Membre_Groupe__c>> membersByGroup = new Map<Id, List<Membre_Groupe__c>>();
            for (Membre_Groupe__c mg : PropositionWorkflowService.getMembersByGroupIds(groupIds)) {
                if (mg.Statut__c != 'Actif') {
                    continue;
                }
                if (!membersByGroup.containsKey(mg.Groupe__c)) {
                    membersByGroup.put(mg.Groupe__c, new List<Membre_Groupe__c>());
                }
                membersByGroup.get(mg.Groupe__c).add(mg);
            }
            for (proposition_sujet__c p : props) {
                StudentProposalItem item = new StudentProposalItem();
                item.id = p.Id;
                item.title = p.Name;
                item.description = p.isSet('Description__c') ? p.Description__c : null;
                item.technologies = p.isSet('Technologies__c') ? p.Technologies__c : null;
                item.specialiteId = p.isSet('Specialite__c') ? p.Specialite__c : null;
                Sp_cialit__c spec = (Sp_cialit__c) p.getSObject('Specialite__r');
                item.specialiteName = (spec != null && spec.isSet('Name')) ? spec.Name : null;
                item.requestedTeacherId = p.isSet('Encadrant_Souhaite__c') ? p.Encadrant_Souhaite__c : null;
                Enseignant__c reqEns = (Enseignant__c) p.getSObject('Encadrant_Souhaite__r');
                if (reqEns != null) {
                    item.requestedTeacherName = joinName(
                        reqEns.isSet('Prenom__c') ? reqEns.Prenom__c : null,
                        reqEns.isSet('Nom__c') ? reqEns.Nom__c : null
                    );
                }
                Enseignant__c accEns = (Enseignant__c) p.getSObject('Enseignant__r');
                if (accEns != null) {
                    item.acceptedTeacherName = joinName(
                        accEns.isSet('Prenom__c') ? accEns.Prenom__c : null,
                        accEns.isSet('Nom__c') ? accEns.Nom__c : null
                    );
                }
                item.submissionDate = p.isSet('Date_Proposition__c') ? p.Date_Proposition__c : null;
                item.decision = p.isSet('Decision_Responsable__c') ? p.Decision_Responsable__c : null;
                item.teacherDecision = p.isSet('Decision_Enseignant__c') ? p.Decision_Enseignant__c : null;
                item.teacherDecisionDate = p.isSet('Date_Decision_Enseignant__c') ? p.Date_Decision_Enseignant__c : null;
                item.responsibleDecisionDate = p.isSet('Date_Decision_Responsable__c') ? p.Date_Decision_Responsable__c : null;
                item.comment = p.isSet('Commentaire_Decision__c') ? p.Commentaire_Decision__c : null;
                item.refusalReason = p.isSet('Motif_Refus__c') ? p.Motif_Refus__c : null;
                item.typeSujet = p.isSet('Type_Sujet__c') ? p.Type_Sujet__c : null;
                item.subjectType = p.isSet('Type_Sujets__c') ? p.Type_Sujets__c : null;
                item.maxStudents = (p.isSet('Nombre_Max_Etudiants__c') && p.Nombre_Max_Etudiants__c != null)
                    ? Integer.valueOf(p.Nombre_Max_Etudiants__c)
                    : null;
                item.groupMemberIds = new List<Id>();
                item.groupMemberNames = new List<String>();
                if (groupsByProp.containsKey(p.Id)) {
                    Groupe_PFE__c grp = groupsByProp.get(p.Id);
                    item.groupId = grp.Id;
                    item.groupName = (grp.isSet('Name__c') && String.isNotBlank(grp.Name__c)) ? grp.Name__c : grp.Name;
                    if (membersByGroup.containsKey(grp.Id)) {
                        for (Membre_Groupe__c mg : membersByGroup.get(grp.Id)) {
                            if (mg.Etudiant__c == s.Id) {
                                continue;
                            }
                            item.groupMemberIds.add(mg.Etudiant__c);
                            Etudiant__c mEtu = (Etudiant__c) mg.getSObject('Etudiant__r');
                            if (mEtu != null) {
                                item.groupMemberNames.add(joinName(mEtu.Prenom__c, mEtu.Nom__c));
                            }
                        }
                    }
                }
                item.isClosedRejected = (item.decision == PropositionWorkflowService.DECISION_REJECTED);
                item.canEdit = (item.decision == PropositionWorkflowService.DECISION_MODIFICATION);
                item.canChangeTeacher = (item.teacherDecision == PropositionWorkflowService.DECISION_REJECTED && !item.isClosedRejected);
                if (item.teacherDecision == PropositionWorkflowService.DECISION_ACCEPTED &&
                    item.decision == PropositionWorkflowService.DECISION_ACCEPTED) {
                    dto.hasAcceptedProposition = true;
                }
                dto.myProposals.add(item);
            }
        }

        if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
            dto.warnings.add('You do not have permission to read confirmed PFE subjects.');
        } else {
            List<Sujet_PFE__c> rawConfirmed = PropositionWorkflowService.getConfirmedStudentSubjects(s.Id, groupProposalIds);
            List<Sujet_PFE__c> confirmedSubjects = (List<Sujet_PFE__c>) Security.stripInaccessible(
                AccessType.READABLE,
                rawConfirmed
            ).getRecords();
            if (!confirmedSubjects.isEmpty()) {
                Sujet_PFE__c confirmed = confirmedSubjects[0];
                dto.hasConfirmedSubject = true;
                dto.confirmedSubjectId = confirmed.Id;
                dto.confirmedSubjectTitle = confirmed.Name;
                dto.confirmedSubjectDescription = confirmed.isSet('Description__c') ? confirmed.Description__c : null;
                dto.confirmedSubjectTechnologies = confirmed.isSet('Technologies_utilisees__c') ? confirmed.Technologies_utilisees__c : null;
                dto.confirmedSubjectSpecialty = confirmed.isSet('Specialite__c') ? confirmed.Specialite__c : null;
                dto.confirmedSubjectStatus = confirmed.isSet('Statut__c') ? confirmed.Statut__c : null;
                Enseignant__c confEns = (Enseignant__c) confirmed.getSObject('Encadrant__r');
                if (confEns != null) {
                    dto.confirmedSubjectSupervisorName = joinName(
                        confEns.isSet('Prenom__c') ? confEns.Prenom__c : null,
                        confEns.isSet('Nom__c') ? confEns.Nom__c : null
                    );
                }
                dto.teamStatus = TeamFormationService.getTeamFormationStatus(s, rawConfirmed[0]);
                if (dto.teamStatus != null) {
                    dto.confirmedSubjectMaxStudents = dto.teamStatus.maxMembers;
                    dto.canSelectTeamMembers = dto.teamStatus.canSelectTeam;
                }
            }
        }
        dto.incomingInvitations = TeamFormationService.getIncomingInvitations(s);

        PropositionWorkflowService.PeriodStatusDTO periodStatus = PropositionWorkflowService.getSubmissionPeriodStatus();
        dto.isSubmissionPeriodOpen = periodStatus.isOpen;
        dto.submissionPeriodMessage = periodStatus.message;
        dto.canSubmitNewProposition = periodStatus.isOpen && !dto.hasActivePfe && !dto.hasConfirmedSubject;

        if (Schema.sObjectType.Sp_cialit__c.isAccessible()) {
            dto.specialties = PropositionWorkflowService.getSpecialties();
        }
        try {
            String rawSpec = s.isSet('Specialite__c') ? s.Specialite__c : null;
            PropositionWorkflowService.LookupOptionDTO matchedSpec = null;
            if (String.isNotBlank(rawSpec) && !dto.specialties.isEmpty()) {
                String targetSpec = rawSpec.trim();
                for (PropositionWorkflowService.LookupOptionDTO opt : dto.specialties) {
                    if (opt.label != null && opt.label.equalsIgnoreCase(targetSpec)) {
                        matchedSpec = opt;
                        break;
                    }
                }
            }
            if (matchedSpec != null) {
                dto.studentSpecialtyId = matchedSpec.value;
                dto.studentSpecialtyName = matchedSpec.label;
            } else {
                Sp_cialit__c studentSpec = PropositionWorkflowService.resolveStudentSpecialty(s);
                dto.studentSpecialtyId = studentSpec.Id;
                dto.studentSpecialtyName = studentSpec.Name;
            }
        } catch (AuraHandledException specEx) {
            dto.studentSpecialtyError = specEx.getMessage();
            dto.canSubmitNewProposition = false;
        }
        if (Schema.sObjectType.Enseignant__c.isAccessible()) {
            dto.teachers = PropositionWorkflowService.getTeachers();
        }
        dto.studentOptions = PropositionWorkflowService.getFellowStudentOptions(
            s.Id,
            s.isSet('Type_Etudiant__c') ? s.Type_Etudiant__c : null
        );

        if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
            dto.warnings.add('You do not have permission to read available PFE subjects.');
        } else {
            List<Sujet_PFE__c> subjects = (List<Sujet_PFE__c>) Security.stripInaccessible(
                AccessType.READABLE,
                reader.findAvailableSubjects()
            ).getRecords();
            for (Sujet_PFE__c subj : subjects) {
                AvailableSubjectItem item = new AvailableSubjectItem();
                item.id = subj.Id;
                item.title = subj.Name;
                item.description = subj.isSet('Description__c') ? subj.Description__c : null;
                item.objectives = subj.isSet('Objectifs_du_sujet__c') ? subj.Objectifs_du_sujet__c : null;
                item.technologies = subj.isSet('Technologies_utilisees__c') ? subj.Technologies_utilisees__c : null;
                item.specialty = subj.isSet('Specialite__c') ? subj.Specialite__c : null;
                item.status = subj.isSet('Statut__c') ? subj.Statut__c : null;
                Enseignant__c ens = (Enseignant__c) subj.getSObject('Encadrant__r');
                if (ens != null) {
                    item.supervisorName = joinName(
                        ens.isSet('Prenom__c') ? ens.Prenom__c : null,
                        ens.isSet('Nom__c') ? ens.Nom__c : null
                    );
                }
                dto.availableSubjects.add(item);
            }
        }

        return dto;
    }

    @AuraEnabled
    public static Id createProposition(
        String title,
        String description,
        String technologies,
        Id specialiteId,
        Id requestedTeacherId,
        String subjectType,
        Integer maxStudents
    ) {
        Etudiant__c student = requireStudent();
        return PropositionWorkflowService.createStudentProposition(
            student,
            title,
            description,
            technologies,
            specialiteId,
            requestedTeacherId,
            subjectType,
            maxStudents
        );
    }

    @AuraEnabled
    public static void updateAndResubmitProposition(
        Id proposalId,
        String title,
        String description,
        String technologies,
        Id specialiteId,
        Integer maxStudents,
        List<Id> memberStudentIds
    ) {
        Etudiant__c student = requireStudent();
        PropositionWorkflowService.updateAndResubmitProposition(
            student,
            proposalId,
            title,
            description,
            technologies,
            specialiteId,
            maxStudents,
            memberStudentIds
        );
    }

    @AuraEnabled
    public static void changeRequestedTeacher(Id proposalId, Id newTeacherId) {
        Etudiant__c student = requireStudent();
        PropositionWorkflowService.changeRequestedTeacher(student, proposalId, newTeacherId);
    }

    @AuraEnabled
    public static List<TeamFormationService.EligibleStudentDTO> searchEligibleTeammates(
        Id subjectId,
        String searchTerm
    ) {
        Etudiant__c student = requireStudent();
        return TeamFormationService.searchEligibleStudents(student, subjectId, searchTerm);
    }

    @AuraEnabled
    public static TeamFormationService.TeamStatusDTO sendTeamInvitation(
        Id subjectId,
        Id invitedStudentId
    ) {
        Etudiant__c student = requireStudent();
        return TeamFormationService.sendInvitation(student, subjectId, invitedStudentId);
    }

    @AuraEnabled
    public static TeamFormationService.TeamStatusDTO cancelTeamInvitation(Id invitationId) {
        Etudiant__c student = requireStudent();
        return TeamFormationService.cancelInvitation(student, invitationId);
    }

    @AuraEnabled
    public static void respondToTeamInvitation(Id invitationId, Boolean accept) {
        Etudiant__c student = requireStudent();
        TeamFormationService.respondToInvitation(student, invitationId, accept);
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