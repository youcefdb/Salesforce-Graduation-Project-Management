public with sharing class TeamFormationService {
    public static final String MEMBER_ACTIVE = 'Actif';
    public static final String MEMBER_PENDING = 'En attente';
    public static final String MEMBER_REFUSED = 'Refusee';
    public static final String MEMBER_LEFT = 'Sorti';
    public static final String MEMBER_EXCLUDED = 'Exclu';

    @TestVisible
    private static Boolean simulatePostDmlFailure = false;

    public static void assertStudentsEligibleForNewPfe(Set<Id> studentIds, Id currentGroupId) {
        if (studentIds == null || studentIds.isEmpty()) {
            return;
        }
        TeamRepo repo = new TeamRepo();
        if (!repo.findStudentIdsWithActivePfe(studentIds).isEmpty()) {
            throw new AuraHandledException('One or more team members are already assigned to an active PFE project.');
        }
        if (!repo.findStudentIdsWithActiveMembership(studentIds, currentGroupId).isEmpty()) {
            throw new AuraHandledException('One or more team members already belong to another active PFE team.');
        }
    }

    public class EligibleStudentDTO {
        @AuraEnabled public Id id;
        @AuraEnabled public String fullName;
        @AuraEnabled public String matricule;
        @AuraEnabled public String specialty;
        @AuraEnabled public String studentType;
    }

    public class MemberDTO {
        @AuraEnabled public Id id;
        @AuraEnabled public Id studentId;
        @AuraEnabled public String fullName;
        @AuraEnabled public String matricule;
        @AuraEnabled public String status;
        @AuraEnabled public Boolean isLeader;
        @AuraEnabled public Date actionDate;
    }

    public class InvitationDTO {
        @AuraEnabled public Id id;
        @AuraEnabled public Id groupId;
        @AuraEnabled public Id subjectId;
        @AuraEnabled public String subjectTitle;
        @AuraEnabled public String specialty;
        @AuraEnabled public String supervisorName;
        @AuraEnabled public String leaderName;
        @AuraEnabled public Id studentId;
        @AuraEnabled public String studentName;
        @AuraEnabled public String studentMatricule;
        @AuraEnabled public String status;
        @AuraEnabled public Date sentDate;
        @AuraEnabled public Integer maxMembers;
    }

    public class TeamStatusDTO {
        @AuraEnabled public Id subjectId;
        @AuraEnabled public Id proposalId;
        @AuraEnabled public String subjectTitle;
        @AuraEnabled public String subjectStatus;
        @AuraEnabled public String subjectDescription;
        @AuraEnabled public String subjectTechnologies;
        @AuraEnabled public String subjectSpecialty;
        @AuraEnabled public String supervisorName;
        @AuraEnabled public Id groupId;
        @AuraEnabled public String groupName;
        @AuraEnabled public Integer maxMembers;
        @AuraEnabled public Integer activeCount;
        @AuraEnabled public Integer pendingCount;
        @AuraEnabled public Integer remainingSlots;
        @AuraEnabled public Boolean isLeader;
        @AuraEnabled public Boolean isComplete;
        @AuraEnabled public Boolean hasPfe;
        @AuraEnabled public Id pfeId;
        @AuraEnabled public String pfeStatus;
        @AuraEnabled public Boolean canSelectTeam;
        @AuraEnabled public List<MemberDTO> activeMembers;
        @AuraEnabled public List<MemberDTO> invitations;

        public TeamStatusDTO() {
            this.maxMembers = 1;
            this.activeCount = 0;
            this.pendingCount = 0;
            this.remainingSlots = 0;
            this.isLeader = false;
            this.isComplete = false;
            this.hasPfe = false;
            this.canSelectTeam = false;
            this.activeMembers = new List<MemberDTO>();
            this.invitations = new List<MemberDTO>();
        }
    }

    private class GroupContext {
        public Groupe_PFE__c grp;
        public List<Membre_Groupe__c> members;

        public GroupContext(Groupe_PFE__c grp, List<Membre_Groupe__c> members) {
            this.grp = grp;
            this.members = members != null ? members : new List<Membre_Groupe__c>();
        }
    }

    private without sharing class TeamRepo {
        public Sujet_PFE__c findConfirmedSubjectById(Id subjectId, Boolean forUpdate) {
            String soql =
                'SELECT Id, Name, Description__c, Technologies_utilisees__c, Specialite__c, Statut__c, ' +
                'Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c, ' +
                'Etudiant_proposant__c, Etudiant_proposant__r.Prenom__c, Etudiant_proposant__r.Nom__c, ' +
                'Etudiant_proposant__r.Matricule__c, Etudiant_proposant__r.Type_Etudiant__c, Etudiant_proposant__r.Email__c, ' +
                'Etudiant_proposant__r.Utilisateur_Salesforce__c, Etudiant_proposant__r.Utilisateur_Salesforce__r.Email, ' +
                'Proposition_Sujet__c, Proposition_Sujet__r.Nombre_Max_Etudiants__c, ' +
                'Validation_Encadrant__c, D_cision_responsable__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Id = :subjectId LIMIT 1' +
                (forUpdate ? ' FOR UPDATE' : '');
            List<Sujet_PFE__c> rows = Database.queryWithBinds(
                soql,
                new Map<String, Object>{ 'subjectId' => subjectId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public PFE__c findActivePfeBySubject(Id subjectId) {
            List<PFE__c> rows = Database.queryWithBinds(
                'SELECT Id, Name, Statut__c FROM PFE__c ' +
                'WHERE Sujet_PFE__c = :subjectId AND (Statut__c = null OR Statut__c != \'Annulé\') ' +
                'ORDER BY CreatedDate DESC LIMIT 1',
                new Map<String, Object>{ 'subjectId' => subjectId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public Groupe_PFE__c findGroupByProposal(Id proposalId, Boolean forUpdate) {
            if (proposalId == null) {
                return null;
            }
            String soql =
                'SELECT Id, Name, Name__c, Sujet__c, Chef_equipe__c, Nb_Max_Membres__c, ' +
                'Chef_equipe__r.Prenom__c, Chef_equipe__r.Nom__c, Chef_equipe__r.Email__c, ' +
                'Chef_equipe__r.Type_Etudiant__c, Chef_equipe__r.Utilisateur_Salesforce__c, ' +
                'Chef_equipe__r.Utilisateur_Salesforce__r.Email ' +
                'FROM Groupe_PFE__c WHERE Sujet__c = :proposalId ' +
                (forUpdate ? 'LIMIT 1 FOR UPDATE' : 'ORDER BY CreatedDate DESC LIMIT 1');
            List<Groupe_PFE__c> rows = Database.queryWithBinds(
                soql,
                new Map<String, Object>{ 'proposalId' => proposalId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public List<Membre_Groupe__c> findGroupMembers(Id groupId) {
            if (groupId == null) {
                return new List<Membre_Groupe__c>();
            }
            return Database.queryWithBinds(
                'SELECT Id, Groupe__c, Etudiant__c, Etudiant__r.Prenom__c, Etudiant__r.Nom__c, ' +
                'Etudiant__r.Matricule__c, Etudiant__r.Email__c, Etudiant__r.Utilisateur_Salesforce__c, ' +
                'Statut__c, Est_Chef__c, Date_Adhesion__c, Date_Sortie__c ' +
                'FROM Membre_Groupe__c WHERE Groupe__c = :groupId ' +
                'ORDER BY Est_Chef__c DESC, CreatedDate ASC',
                new Map<String, Object>{ 'groupId' => groupId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Membre_Groupe__c lockInvitation(Id invitationId) {
            List<Membre_Groupe__c> rows = Database.queryWithBinds(
                'SELECT Id, Groupe__c, Groupe__r.Sujet__c, Groupe__r.Chef_equipe__c, Groupe__r.Nb_Max_Membres__c, ' +
                'Groupe__r.Chef_equipe__r.Prenom__c, Groupe__r.Chef_equipe__r.Nom__c, ' +
                'Groupe__r.Chef_equipe__r.Email__c, Groupe__r.Chef_equipe__r.Utilisateur_Salesforce__c, ' +
                'Groupe__r.Chef_equipe__r.Utilisateur_Salesforce__r.Email, ' +
                'Etudiant__c, Etudiant__r.Prenom__c, Etudiant__r.Nom__c, Etudiant__r.Matricule__c, ' +
                'Etudiant__r.Email__c, Etudiant__r.Type_Etudiant__c, ' +
                'Etudiant__r.Utilisateur_Salesforce__c, Etudiant__r.Utilisateur_Salesforce__r.Email, ' +
                'Statut__c, Est_Chef__c, Date_Adhesion__c, Date_Sortie__c ' +
                'FROM Membre_Groupe__c WHERE Id = :invitationId LIMIT 1 FOR UPDATE',
                new Map<String, Object>{ 'invitationId' => invitationId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public Etudiant__c lockStudent(Id studentId) {
            List<Etudiant__c> rows = Database.queryWithBinds(
                'SELECT Id, Prenom__c, Nom__c, Matricule__c, Specialite__c, Type_Etudiant__c, Email__c, ' +
                'Utilisateur_Salesforce__c, Utilisateur_Salesforce__r.Email ' +
                'FROM Etudiant__c WHERE Id = :studentId LIMIT 1 FOR UPDATE',
                new Map<String, Object>{ 'studentId' => studentId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public List<Etudiant__c> searchStudentsByTrack(String studentType, Id excludeStudentId, String likePattern) {
            String soql =
                'SELECT Id, Name, Prenom__c, Nom__c, Matricule__c, Specialite__c, Type_Etudiant__c ' +
                'FROM Etudiant__c ' +
                'WHERE Id != :excludeId ' +
                (String.isNotBlank(studentType) ? 'AND Type_Etudiant__c = :studentType ' : '') +
                (String.isNotBlank(likePattern)
                    ? 'AND (Nom__c LIKE :pattern OR Prenom__c LIKE :pattern OR Matricule__c LIKE :pattern OR Name LIKE :pattern) '
                    : '') +
                'ORDER BY Prenom__c ASC NULLS LAST, Nom__c ASC NULLS LAST, Name ASC ' +
                'LIMIT 50';
            return Database.queryWithBinds(
                soql,
                new Map<String, Object>{
                    'excludeId' => excludeStudentId,
                    'studentType' => studentType,
                    'pattern' => likePattern
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Set<Id> findStudentIdsWithActiveMembership(Set<Id> candidateIds, Id excludeGroupId) {
            Set<Id> occupied = new Set<Id>();
            if (candidateIds == null || candidateIds.isEmpty()) {
                return occupied;
            }
            String soql =
                'SELECT Etudiant__c FROM Membre_Groupe__c ' +
                'WHERE Etudiant__c IN :candidateIds AND Statut__c = :activeStatus ' +
                (excludeGroupId != null ? 'AND Groupe__c != :excludeGroupId' : '');
            for (Membre_Groupe__c mg : (List<Membre_Groupe__c>) Database.queryWithBinds(
                soql,
                new Map<String, Object>{
                    'candidateIds' => candidateIds,
                    'activeStatus' => MEMBER_ACTIVE,
                    'excludeGroupId' => excludeGroupId
                },
                AccessLevel.SYSTEM_MODE
            )) {
                if (mg.Etudiant__c != null) {
                    occupied.add(mg.Etudiant__c);
                }
            }
            return occupied;
        }

        public Set<Id> findStudentIdsWithDirectActivePfe(Set<Id> candidateIds) {
            Set<Id> assigned = new Set<Id>();
            if (candidateIds == null || candidateIds.isEmpty()) {
                return assigned;
            }
            for (PFE__c pfe : (List<PFE__c>) Database.queryWithBinds(
                'SELECT Etudiant__c, Groupe__c, Groupe__r.Chef_equipe__c ' +
                'FROM PFE__c ' +
                'WHERE (Statut__c = null OR Statut__c != \'Annulé\') ' +
                'AND (Etudiant__c IN :candidateIds OR Groupe__r.Chef_equipe__c IN :candidateIds)',
                new Map<String, Object>{ 'candidateIds' => candidateIds },
                AccessLevel.SYSTEM_MODE
            )) {
                if (pfe.Etudiant__c != null && candidateIds.contains(pfe.Etudiant__c)) {
                    assigned.add(pfe.Etudiant__c);
                }
                if (pfe.Groupe__r != null && pfe.Groupe__r.Chef_equipe__c != null && candidateIds.contains(pfe.Groupe__r.Chef_equipe__c)) {
                    assigned.add(pfe.Groupe__r.Chef_equipe__c);
                }
            }
            return assigned;
        }

        public Set<Id> findStudentIdsWithActivePfe(Set<Id> candidateIds) {
            Set<Id> assigned = findStudentIdsWithDirectActivePfe(candidateIds);
            if (candidateIds == null || candidateIds.isEmpty()) {
                return assigned;
            }
            for (Membre_Groupe__c mg : (List<Membre_Groupe__c>) Database.queryWithBinds(
                'SELECT Etudiant__c FROM Membre_Groupe__c ' +
                'WHERE Etudiant__c IN :candidateIds AND Statut__c = :activeStatus ' +
                'AND Groupe__c IN (SELECT Groupe__c FROM PFE__c WHERE (Statut__c = null OR Statut__c != \'Annulé\') AND Groupe__c != null)',
                new Map<String, Object>{
                    'candidateIds' => candidateIds,
                    'activeStatus' => MEMBER_ACTIVE
                },
                AccessLevel.SYSTEM_MODE
            )) {
                if (mg.Etudiant__c != null) {
                    assigned.add(mg.Etudiant__c);
                }
            }
            return assigned;
        }

        public Boolean hasActiveMembershipOutsideGroup(Id studentId, Id excludeGroupId) {
            return findStudentIdsWithActiveMembership(new Set<Id>{ studentId }, excludeGroupId).contains(studentId);
        }

        public List<Membre_Groupe__c> findPendingInvitationsForStudent(Id studentId) {
            return Database.queryWithBinds(
                'SELECT Id, Groupe__c, Groupe__r.Sujet__c, Groupe__r.Nb_Max_Membres__c, ' +
                'Groupe__r.Chef_equipe__r.Prenom__c, Groupe__r.Chef_equipe__r.Nom__c, ' +
                'Etudiant__c, Statut__c, Est_Chef__c, Date_Adhesion__c, CreatedDate ' +
                'FROM Membre_Groupe__c ' +
                'WHERE Etudiant__c = :studentId AND Statut__c = :pendingStatus AND Est_Chef__c = false ' +
                'ORDER BY CreatedDate DESC LIMIT 50',
                new Map<String, Object>{
                    'studentId' => studentId,
                    'pendingStatus' => MEMBER_PENDING
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Membre_Groupe__c> findOtherPendingInvitations(Id studentId, Id excludeInvitationId) {
            return Database.queryWithBinds(
                'SELECT Id, Statut__c, Date_Sortie__c FROM Membre_Groupe__c ' +
                'WHERE Etudiant__c = :studentId AND Statut__c = :pendingStatus ' +
                'AND Est_Chef__c = false AND Id != :excludeId',
                new Map<String, Object>{
                    'studentId' => studentId,
                    'pendingStatus' => MEMBER_PENDING,
                    'excludeId' => excludeInvitationId
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Map<Id, Sujet_PFE__c> findConfirmedSubjectsByProposalIds(Set<Id> proposalIds) {
            Map<Id, Sujet_PFE__c> byProp = new Map<Id, Sujet_PFE__c>();
            if (proposalIds == null || proposalIds.isEmpty()) {
                return byProp;
            }
            for (Sujet_PFE__c subj : (List<Sujet_PFE__c>) Database.queryWithBinds(
                'SELECT Id, Name, Specialite__c, Proposition_Sujet__c, ' +
                'Encadrant__r.Prenom__c, Encadrant__r.Nom__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Proposition_Sujet__c IN :proposalIds ' +
                'AND Statut__c NOT IN (\'Archivé\', \'Refusé\')',
                new Map<String, Object>{ 'proposalIds' => proposalIds },
                AccessLevel.SYSTEM_MODE
            )) {
                byProp.put(subj.Proposition_Sujet__c, subj);
            }
            return byProp;
        }

        public Sujet_PFE__c findConfirmedSubjectByProposalId(Id proposalId) {
            Map<Id, Sujet_PFE__c> found = findConfirmedSubjectsByProposalIds(new Set<Id>{ proposalId });
            return found.get(proposalId);
        }

        public Sujet_PFE__c findConfirmedSubjectByProposalIdForUpdate(Id proposalId) {
            if (proposalId == null) {
                return null;
            }
            List<Sujet_PFE__c> rows = Database.queryWithBinds(
                'SELECT Id, Name, Description__c, Technologies_utilisees__c, Specialite__c, Statut__c, ' +
                'Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c, ' +
                'Etudiant_proposant__c, Etudiant_proposant__r.Prenom__c, Etudiant_proposant__r.Nom__c, ' +
                'Etudiant_proposant__r.Matricule__c, Etudiant_proposant__r.Type_Etudiant__c, Etudiant_proposant__r.Email__c, ' +
                'Etudiant_proposant__r.Utilisateur_Salesforce__c, Etudiant_proposant__r.Utilisateur_Salesforce__r.Email, ' +
                'Proposition_Sujet__c, Proposition_Sujet__r.Nombre_Max_Etudiants__c, ' +
                'Validation_Encadrant__c, D_cision_responsable__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Proposition_Sujet__c = :proposalId ' +
                'AND Statut__c NOT IN (\'Archivé\', \'Refusé\') ' +
                'LIMIT 1 FOR UPDATE',
                new Map<String, Object>{ 'proposalId' => proposalId },
                AccessLevel.SYSTEM_MODE
            );
            return rows.isEmpty() ? null : rows[0];
        }

        public void insertGroup(Groupe_PFE__c grp) {
            Database.insert(grp, AccessLevel.SYSTEM_MODE);
        }

        public void updateGroup(Groupe_PFE__c grp) {
            Database.update(grp, AccessLevel.SYSTEM_MODE);
        }

        public void insertMember(Membre_Groupe__c member) {
            Database.insert(member, AccessLevel.SYSTEM_MODE);
        }

        public void updateMembers(List<Membre_Groupe__c> members) {
            if (members != null && !members.isEmpty()) {
                Database.update(members, AccessLevel.SYSTEM_MODE);
            }
        }
    }

    public static TeamStatusDTO getTeamFormationStatus(Etudiant__c student, Id subjectId) {
        if (student == null || subjectId == null) {
            return null;
        }
        TeamRepo repo = new TeamRepo();
        Sujet_PFE__c subj = repo.findConfirmedSubjectById(subjectId, false);
        if (subj == null) {
            return null;
        }
        return buildStatusDTO(student, subj, repo);
    }

    public static TeamStatusDTO getTeamFormationStatus(Etudiant__c student, Sujet_PFE__c preloadedSubject) {
        if (student == null || preloadedSubject == null || preloadedSubject.Id == null) {
            return null;
        }
        Boolean hasRequiredFields =
            preloadedSubject.isSet('Proposition_Sujet__c') &&
            preloadedSubject.isSet('Etudiant_proposant__c') &&
            preloadedSubject.isSet('Validation_Encadrant__c') &&
            preloadedSubject.isSet('D_cision_responsable__c');
        if (!hasRequiredFields) {
            return getTeamFormationStatus(student, preloadedSubject.Id);
        }
        return buildStatusDTO(student, preloadedSubject, new TeamRepo());
    }

    public static List<EligibleStudentDTO> searchEligibleStudents(
        Etudiant__c leader,
        Id subjectId,
        String searchTerm
    ) {
        if (leader == null) {
            throw new AuraHandledException('No Student record is linked to your account.');
        }
        if (subjectId == null) {
            throw new AuraHandledException('Confirmed subject ID is required.');
        }

        TeamRepo repo = new TeamRepo();
        Sujet_PFE__c subj = requireAuthorizedBinomeSubject(leader, subjectId, repo, false);

        String trimmed = String.isNotBlank(searchTerm) ? searchTerm.trim() : '';
        String likePattern = String.isNotBlank(trimmed)
            ? '%' + String.escapeSingleQuotes(trimmed) + '%'
            : null;
        String track = leader.isSet('Type_Etudiant__c') ? leader.Type_Etudiant__c : null;

        Groupe_PFE__c grp = repo.findGroupByProposal(subj.Proposition_Sujet__c, false);
        Set<Id> alreadyInThisGroup = new Set<Id>();
        if (grp != null) {
            for (Membre_Groupe__c mg : repo.findGroupMembers(grp.Id)) {
                if (mg.Statut__c == MEMBER_ACTIVE || mg.Statut__c == MEMBER_PENDING) {
                    alreadyInThisGroup.add(mg.Etudiant__c);
                }
            }
        }

        List<Etudiant__c> candidates = repo.searchStudentsByTrack(track, leader.Id, likePattern);
        Set<Id> candidateIds = new Set<Id>();
        for (Etudiant__c c : candidates) {
            if (!alreadyInThisGroup.contains(c.Id)) {
                candidateIds.add(c.Id);
            }
        }

        // Any student with an active membership outside grp is already excluded by withActiveGroup,
        // so direct PFE lookup covers all remaining active-PFE conflicts without a second Membre_Groupe__c query.
        Set<Id> withActivePfe = repo.findStudentIdsWithDirectActivePfe(candidateIds);
        Set<Id> withActiveGroup = repo.findStudentIdsWithActiveMembership(candidateIds, grp != null ? grp.Id : null);

        List<EligibleStudentDTO> results = new List<EligibleStudentDTO>();
        for (Etudiant__c c : candidates) {
            if (alreadyInThisGroup.contains(c.Id) || withActivePfe.contains(c.Id) || withActiveGroup.contains(c.Id)) {
                continue;
            }
            EligibleStudentDTO dto = new EligibleStudentDTO();
            dto.id = c.Id;
            String full = joinName(c.Prenom__c, c.Nom__c);
            dto.fullName = String.isNotBlank(full) ? full : c.Name;
            dto.matricule = c.Matricule__c;
            dto.specialty = c.Specialite__c;
            dto.studentType = c.Type_Etudiant__c;
            results.add(dto);
        }
        return results;
    }

    public static TeamStatusDTO sendInvitation(
        Etudiant__c leader,
        Id subjectId,
        Id invitedStudentId
    ) {
        if (leader == null) {
            throw new AuraHandledException('No Student record is linked to your account.');
        }
        if (subjectId == null || invitedStudentId == null) {
            throw new AuraHandledException('Subject ID and invited student are required.');
        }
        if (invitedStudentId == leader.Id) {
            throw new AuraHandledException('You cannot invite yourself as a team member.');
        }

        TeamStatusDTO statusDto;
        Etudiant__c inviteeForNotif;
        String leaderNameForNotif;
        String subjectTitleForNotif;
        Id invitationIdForNotif;

        Savepoint sp = Database.setSavepoint();
        try {
            TeamRepo repo = new TeamRepo();
            Sujet_PFE__c subj = requireAuthorizedBinomeSubject(leader, subjectId, repo, true);
            if (repo.findActivePfeBySubject(subj.Id) != null) {
                throw new AuraHandledException('A PFE project has already been assigned for this subject.');
            }

            String leaderTrack = leader.isSet('Type_Etudiant__c') ? leader.Type_Etudiant__c : null;
            if (String.isBlank(leaderTrack) && subj.Etudiant_proposant__r != null) {
                leaderTrack = subj.Etudiant_proposant__r.Type_Etudiant__c;
            }
            if (String.isBlank(leaderTrack)) {
                throw new AuraHandledException(
                    'Your student academic track could not be verified. Please contact your academic administrator.'
                );
            }

            Etudiant__c invitee = repo.lockStudent(invitedStudentId);
            if (invitee == null) {
                throw new AuraHandledException('The selected student does not exist.');
            }
            if (String.isBlank(invitee.Type_Etudiant__c) || invitee.Type_Etudiant__c != leaderTrack) {
                throw new AuraHandledException(
                    'Invited students must belong to the same study path (' + leaderTrack + ').'
                );
            }
            if (repo.findStudentIdsWithDirectActivePfe(new Set<Id>{ invitee.Id }).contains(invitee.Id)) {
                throw new AuraHandledException('This student is already assigned to an active PFE project.');
            }

            Integer maxMembers = resolveServerMaxMembers(subj);
            GroupContext grpCtx = ensureBinomeGroup(subj, leader.Id, maxMembers, repo);
            Groupe_PFE__c grp = grpCtx.grp;

            // Active membership outside grp also rules out active PFE via another group's membership.
            if (repo.hasActiveMembershipOutsideGroup(invitee.Id, grp.Id)) {
                throw new AuraHandledException('This student is already an active member of another PFE team.');
            }

            Integer occupiedSlots = 0;
            for (Membre_Groupe__c mg : grpCtx.members) {
                if (mg.Statut__c == MEMBER_ACTIVE || mg.Statut__c == MEMBER_PENDING) {
                    if (mg.Etudiant__c == invitee.Id) {
                        throw new AuraHandledException(
                            'An active membership or pending invitation already exists for this student.'
                        );
                    }
                    occupiedSlots++;
                }
            }
            if (occupiedSlots >= maxMembers) {
                throw new AuraHandledException(
                    'All team positions (' + maxMembers + ') are currently filled or reserved by pending invitations.'
                );
            }

            Membre_Groupe__c invitation = new Membre_Groupe__c(
                Groupe__c = grp.Id,
                Etudiant__c = invitee.Id,
                Statut__c = MEMBER_PENDING,
                Est_Chef__c = false,
                Date_Adhesion__c = Date.today()
            );
            repo.insertMember(invitation);

            if (simulatePostDmlFailure) {
                throw new AuraHandledException('Simulated post-DML failure');
            }

            invitation.Etudiant__r = invitee;
            grpCtx.members.add(invitation);
            statusDto = buildStatusDTO(leader, subj, grp, grpCtx.members, null, true, repo);
            inviteeForNotif = invitee;
            leaderNameForNotif = joinName(
                subj.Etudiant_proposant__r != null ? subj.Etudiant_proposant__r.Prenom__c : null,
                subj.Etudiant_proposant__r != null ? subj.Etudiant_proposant__r.Nom__c : null
            );
            subjectTitleForNotif = subj.Name;
            invitationIdForNotif = invitation.Id;
        } catch (AuraHandledException ahe) {
            Database.rollback(sp);
            throw ahe;
        } catch (Exception ex) {
            Database.rollback(sp);
            throw ex;
        }

        PortalNotificationService.notifyTeamInvitationSent(
            inviteeForNotif.Utilisateur_Salesforce__c,
            resolveStudentEmail(inviteeForNotif),
            joinName(inviteeForNotif.Prenom__c, inviteeForNotif.Nom__c),
            leaderNameForNotif,
            subjectTitleForNotif,
            invitationIdForNotif
        );
        return statusDto;
    }

    public static TeamStatusDTO cancelInvitation(Etudiant__c leader, Id invitationId) {
        if (leader == null) {
            throw new AuraHandledException('No Student record is linked to your account.');
        }
        if (invitationId == null) {
            throw new AuraHandledException('Invitation ID is required.');
        }

        TeamStatusDTO statusDto;
        Etudiant__c inviteeForNotif;
        Etudiant__c leaderForNotif;
        String subjectTitleForNotif;
        Id invitationIdForNotif;

        Savepoint sp = Database.setSavepoint();
        try {
            TeamRepo repo = new TeamRepo();
            Membre_Groupe__c inv = repo.lockInvitation(invitationId);
            if (inv == null || inv.Groupe__r == null) {
                throw new AuraHandledException('Invitation not found.');
            }
            if (inv.Groupe__r.Chef_equipe__c != leader.Id) {
                throw new AuraHandledException('Only the team leader can cancel this invitation.');
            }
            if (inv.Est_Chef__c == true || inv.Statut__c != MEMBER_PENDING) {
                throw new AuraHandledException('Only pending invitations can be cancelled.');
            }

            inv.Statut__c = MEMBER_LEFT;
            inv.Date_Sortie__c = Date.today();
            repo.updateMembers(new List<Membre_Groupe__c>{ inv });

            if (simulatePostDmlFailure) {
                throw new AuraHandledException('Simulated post-DML failure');
            }

            Sujet_PFE__c subj = repo.findConfirmedSubjectByProposalId(inv.Groupe__r.Sujet__c);
            inviteeForNotif = (Etudiant__c) inv.getSObject('Etudiant__r');
            leaderForNotif = (Etudiant__c) inv.Groupe__r.getSObject('Chef_equipe__r');
            subjectTitleForNotif = subj != null ? subj.Name : 'PFE Subject';
            invitationIdForNotif = inv.Id;
            if (subj != null) {
                statusDto = buildStatusDTO(leader, repo.findConfirmedSubjectById(subj.Id, false), repo);
            }
        } catch (AuraHandledException ahe) {
            Database.rollback(sp);
            throw ahe;
        } catch (Exception ex) {
            Database.rollback(sp);
            throw ex;
        }

        PortalNotificationService.notifyTeamInvitationCancelled(
            inviteeForNotif != null ? inviteeForNotif.Utilisateur_Salesforce__c : null,
            resolveStudentEmail(inviteeForNotif),
            inviteeForNotif != null ? joinName(inviteeForNotif.Prenom__c, inviteeForNotif.Nom__c) : null,
            leaderForNotif != null ? joinName(leaderForNotif.Prenom__c, leaderForNotif.Nom__c) : null,
            subjectTitleForNotif,
            invitationIdForNotif
        );
        return statusDto;
    }

    public static List<InvitationDTO> getIncomingInvitations(Etudiant__c student) {
        List<InvitationDTO> result = new List<InvitationDTO>();
        if (student == null) {
            return result;
        }
        TeamRepo repo = new TeamRepo();
        List<Membre_Groupe__c> pending = repo.findPendingInvitationsForStudent(student.Id);
        if (pending.isEmpty()) {
            return result;
        }

        Set<Id> proposalIds = new Set<Id>();
        for (Membre_Groupe__c mg : pending) {
            if (mg.Groupe__r != null && mg.Groupe__r.Sujet__c != null) {
                proposalIds.add(mg.Groupe__r.Sujet__c);
            }
        }
        Map<Id, Sujet_PFE__c> subjByProp = repo.findConfirmedSubjectsByProposalIds(proposalIds);

        for (Membre_Groupe__c mg : pending) {
            if (mg.Groupe__r == null || mg.Groupe__r.Sujet__c == null) {
                continue;
            }
            Sujet_PFE__c subj = subjByProp.get(mg.Groupe__r.Sujet__c);
            if (subj == null) {
                continue;
            }
            InvitationDTO dto = new InvitationDTO();
            dto.id = mg.Id;
            dto.groupId = mg.Groupe__c;
            dto.subjectId = subj.Id;
            dto.subjectTitle = subj.Name;
            dto.specialty = subj.Specialite__c;
            if (subj.Encadrant__r != null) {
                dto.supervisorName = joinName(subj.Encadrant__r.Prenom__c, subj.Encadrant__r.Nom__c);
            }
            if (mg.Groupe__r.Chef_equipe__r != null) {
                dto.leaderName = joinName(
                    mg.Groupe__r.Chef_equipe__r.Prenom__c,
                    mg.Groupe__r.Chef_equipe__r.Nom__c
                );
            }
            dto.studentId = mg.Etudiant__c;
            dto.status = mg.Statut__c;
            dto.sentDate = mg.Date_Adhesion__c != null ? mg.Date_Adhesion__c : mg.CreatedDate.date();
            dto.maxMembers = mg.Groupe__r.Nb_Max_Membres__c != null
                ? Integer.valueOf(mg.Groupe__r.Nb_Max_Membres__c)
                : 2;
            result.add(dto);
        }
        return result;
    }

    public static void respondToInvitation(Etudiant__c student, Id invitationId, Boolean accept) {
        if (student == null) {
            throw new AuraHandledException('No Student record is linked to your account.');
        }
        if (invitationId == null) {
            throw new AuraHandledException('Invitation ID is required.');
        }

        Etudiant__c leaderForNotif;
        String leaderNameForNotif;
        String studentNameForNotif;
        String subjectTitleForNotif;
        Id subjectIdForNotif;
        Boolean pfeCreated = false;

        Savepoint sp = Database.setSavepoint();
        try {
            TeamRepo repo = new TeamRepo();
            Membre_Groupe__c inv = repo.lockInvitation(invitationId);
            if (inv == null || inv.Groupe__r == null) {
                throw new AuraHandledException('Invitation not found.');
            }
            if (inv.Etudiant__c != student.Id) {
                throw new AuraHandledException('You are not authorized to respond to this invitation.');
            }
            if (inv.Est_Chef__c == true || inv.Statut__c != MEMBER_PENDING) {
                throw new AuraHandledException('This invitation is no longer pending.');
            }

            Sujet_PFE__c subj = repo.findConfirmedSubjectByProposalIdForUpdate(inv.Groupe__r.Sujet__c);
            if (subj == null) {
                throw new AuraHandledException('The confirmed subject for this invitation is no longer available.');
            }
            Etudiant__c leaderRec = (Etudiant__c) inv.Groupe__r.getSObject('Chef_equipe__r');
            Etudiant__c studentRec = (Etudiant__c) inv.getSObject('Etudiant__r');
            leaderForNotif = leaderRec;
            studentNameForNotif = studentRec != null ? joinName(studentRec.Prenom__c, studentRec.Nom__c) : null;
            leaderNameForNotif = leaderRec != null ? joinName(leaderRec.Prenom__c, leaderRec.Nom__c) : null;
            subjectTitleForNotif = subj.Name;
            subjectIdForNotif = subj.Id;

            if (!accept) {
                inv.Statut__c = MEMBER_REFUSED;
                inv.Date_Sortie__c = Date.today();
                repo.updateMembers(new List<Membre_Groupe__c>{ inv });
            } else {
                // Lock student to prevent concurrent acceptances across two groups
                Etudiant__c lockedStudent = repo.lockStudent(student.Id);
                if (repo.findActivePfeBySubject(subj.Id) != null) {
                    throw new AuraHandledException('A PFE project has already been assigned for this subject.');
                }
                if (repo.findStudentIdsWithDirectActivePfe(new Set<Id>{ lockedStudent.Id }).contains(lockedStudent.Id)) {
                    throw new AuraHandledException('You are already assigned to an active PFE project.');
                }
                // Active membership outside inv.Groupe__c also rules out active PFE via another group's membership.
                if (repo.hasActiveMembershipOutsideGroup(lockedStudent.Id, inv.Groupe__c)) {
                    throw new AuraHandledException('You are already an active member of another PFE team.');
                }

                Groupe_PFE__c grp = repo.findGroupByProposal(subj.Proposition_Sujet__c, true);
                Integer maxMembers = resolveServerMaxMembers(subj);

                Integer activeCountBefore = 0;
                for (Membre_Groupe__c mg : repo.findGroupMembers(grp.Id)) {
                    if (mg.Statut__c == MEMBER_ACTIVE) {
                        activeCountBefore++;
                    }
                }
                if (activeCountBefore >= maxMembers) {
                    throw new AuraHandledException('This PFE team is already complete.');
                }

                List<Membre_Groupe__c> toUpdate = new List<Membre_Groupe__c>();
                inv.Statut__c = MEMBER_ACTIVE;
                inv.Date_Adhesion__c = Date.today();
                toUpdate.add(inv);

                // Auto-cancel other pending invitations for this student so they cannot join multiple teams
                for (Membre_Groupe__c other : repo.findOtherPendingInvitations(lockedStudent.Id, inv.Id)) {
                    other.Statut__c = MEMBER_LEFT;
                    other.Date_Sortie__c = Date.today();
                    toUpdate.add(other);
                }
                repo.updateMembers(toUpdate);

                Integer activeCountAfter = activeCountBefore + 1;
                if (activeCountAfter >= maxMembers) {
                    pfeCreated = PropositionWorkflowService.createAssignedPfeOnce(
                        subj.Id,
                        grp.Id,
                        subj.Encadrant__c,
                        grp.Chef_equipe__c
                    );
                }
            }

            if (simulatePostDmlFailure) {
                throw new AuraHandledException('Simulated post-DML failure');
            }
        } catch (AuraHandledException ahe) {
            Database.rollback(sp);
            throw ahe;
        } catch (Exception ex) {
            Database.rollback(sp);
            throw ex;
        }

        PortalNotificationService.notifyTeamInvitationResponse(
            leaderForNotif != null ? leaderForNotif.Utilisateur_Salesforce__c : null,
            resolveStudentEmail(leaderForNotif),
            leaderNameForNotif,
            studentNameForNotif,
            subjectTitleForNotif,
            accept,
            pfeCreated,
            subjectIdForNotif
        );
    }

    private static Sujet_PFE__c requireAuthorizedBinomeSubject(
        Etudiant__c leader,
        Id subjectId,
        TeamRepo repo,
        Boolean forUpdate
    ) {
        Sujet_PFE__c subj = repo.findConfirmedSubjectById(subjectId, forUpdate);
        if (subj == null) {
            throw new AuraHandledException('Confirmed PFE subject not found.');
        }
        if (subj.Etudiant_proposant__c != leader.Id) {
            throw new AuraHandledException('Only the proposing student (team leader) can manage team members.');
        }
        Boolean isDualApproved =
            subj.Validation_Encadrant__c == 'Approuvé' &&
            subj.D_cision_responsable__c == 'Accepté' &&
            subj.Proposition_Sujet__c != null;
        if (!isDualApproved) {
            throw new AuraHandledException(
                'Team formation is only available after both Teacher and Responsible approvals.'
            );
        }
        Integer maxMembers = resolveServerMaxMembers(subj);
        if (maxMembers < 2) {
            throw new AuraHandledException('Team member selection is only applicable for Binôme subjects.');
        }
        return subj;
    }

    private static GroupContext ensureBinomeGroup(
        Sujet_PFE__c subj,
        Id leaderId,
        Integer maxMembers,
        TeamRepo repo
    ) {
        Groupe_PFE__c grp = repo.findGroupByProposal(subj.Proposition_Sujet__c, true);
        if (grp == null) {
            grp = new Groupe_PFE__c(
                Sujet__c = subj.Proposition_Sujet__c,
                Chef_equipe__c = leaderId,
                Nb_Max_Membres__c = maxMembers
            );
            repo.insertGroup(grp);
        } else if (grp.Nb_Max_Membres__c != maxMembers) {
            repo.updateGroup(new Groupe_PFE__c(Id = grp.Id, Nb_Max_Membres__c = maxMembers));
            grp.Nb_Max_Membres__c = maxMembers;
        }

        List<Membre_Groupe__c> members = repo.findGroupMembers(grp.Id);
        Boolean hasLeaderMember = false;
        for (Membre_Groupe__c mg : members) {
            if (mg.Etudiant__c == leaderId && mg.Statut__c == MEMBER_ACTIVE) {
                hasLeaderMember = true;
                break;
            }
        }
        if (!hasLeaderMember) {
            Membre_Groupe__c leaderMember = new Membre_Groupe__c(
                Groupe__c = grp.Id,
                Etudiant__c = leaderId,
                Statut__c = MEMBER_ACTIVE,
                Est_Chef__c = true,
                Date_Adhesion__c = Date.today()
            );
            repo.insertMember(leaderMember);
            if (subj.Etudiant_proposant__r != null) {
                leaderMember.Etudiant__r = subj.Etudiant_proposant__r;
            }
            members.add(leaderMember);
        }
        return new GroupContext(grp, members);
    }

    private static TeamStatusDTO buildStatusDTO(Etudiant__c viewer, Sujet_PFE__c subj, TeamRepo repo) {
        return buildStatusDTO(viewer, subj, null, null, null, false, repo);
    }

    private static TeamStatusDTO buildStatusDTO(
        Etudiant__c viewer,
        Sujet_PFE__c subj,
        Groupe_PFE__c preloadedGroup,
        List<Membre_Groupe__c> preloadedMembers,
        PFE__c preloadedPfe,
        Boolean pfeAlreadyChecked,
        TeamRepo repo
    ) {
        TeamStatusDTO dto = new TeamStatusDTO();
        dto.subjectId = subj.Id;
        dto.proposalId = subj.Proposition_Sujet__c;
        dto.subjectTitle = subj.Name;
        dto.subjectStatus = subj.Statut__c;
        dto.subjectDescription = subj.Description__c;
        dto.subjectTechnologies = subj.Technologies_utilisees__c;
        dto.subjectSpecialty = subj.Specialite__c;
        if (subj.Encadrant__r != null) {
            dto.supervisorName = joinName(subj.Encadrant__r.Prenom__c, subj.Encadrant__r.Nom__c);
        }
        dto.maxMembers = resolveServerMaxMembers(subj);
        dto.isLeader = (subj.Etudiant_proposant__c == viewer.Id);

        PFE__c existingPfe = pfeAlreadyChecked ? preloadedPfe : repo.findActivePfeBySubject(subj.Id);
        if (existingPfe != null) {
            dto.hasPfe = true;
            dto.pfeId = existingPfe.Id;
            dto.pfeStatus = existingPfe.Statut__c;
        }

        Groupe_PFE__c grp = preloadedGroup != null
            ? preloadedGroup
            : repo.findGroupByProposal(subj.Proposition_Sujet__c, false);
        if (grp != null) {
            dto.groupId = grp.Id;
            dto.groupName = String.isNotBlank(grp.Name__c) ? grp.Name__c : grp.Name;
            List<Membre_Groupe__c> members = preloadedMembers != null
                ? preloadedMembers
                : repo.findGroupMembers(grp.Id);
            for (Membre_Groupe__c mg : members) {
                MemberDTO m = new MemberDTO();
                m.id = mg.Id;
                m.studentId = mg.Etudiant__c;
                m.fullName = mg.Etudiant__r != null ? joinName(mg.Etudiant__r.Prenom__c, mg.Etudiant__r.Nom__c) : null;
                m.matricule = mg.Etudiant__r != null ? mg.Etudiant__r.Matricule__c : null;
                m.status = mg.Statut__c;
                m.isLeader = mg.Est_Chef__c == true;
                m.actionDate = mg.Date_Sortie__c != null ? mg.Date_Sortie__c : mg.Date_Adhesion__c;
                if (mg.Statut__c == MEMBER_ACTIVE) {
                    dto.activeCount++;
                    dto.activeMembers.add(m);
                } else {
                    if (mg.Statut__c == MEMBER_PENDING) {
                        dto.pendingCount++;
                    }
                    dto.invitations.add(m);
                }
            }
        } else if (subj.Etudiant_proposant__r != null) {
            // Leader is implicitly 1st seat even before Groupe_PFE__c is initialized
            dto.activeCount = 1;
            MemberDTO leaderM = new MemberDTO();
            leaderM.studentId = subj.Etudiant_proposant__c;
            leaderM.fullName = joinName(subj.Etudiant_proposant__r.Prenom__c, subj.Etudiant_proposant__r.Nom__c);
            leaderM.status = MEMBER_ACTIVE;
            leaderM.isLeader = true;
            dto.activeMembers.add(leaderM);
        }

        dto.remainingSlots = Math.max(0, dto.maxMembers - dto.activeCount - dto.pendingCount);
        dto.isComplete = dto.activeCount >= dto.maxMembers;
        Boolean isDualApproved =
            subj.Validation_Encadrant__c == 'Approuvé' &&
            subj.D_cision_responsable__c == 'Accepté';
        dto.canSelectTeam = dto.isLeader && isDualApproved && dto.maxMembers >= 2 && !dto.hasPfe && !dto.isComplete;
        return dto;
    }

    private static Integer resolveServerMaxMembers(Sujet_PFE__c subj) {
        if (subj != null &&
            subj.Proposition_Sujet__r != null &&
            subj.Proposition_Sujet__r.Nombre_Max_Etudiants__c != null &&
            subj.Proposition_Sujet__r.Nombre_Max_Etudiants__c > 0) {
            return Integer.valueOf(subj.Proposition_Sujet__r.Nombre_Max_Etudiants__c);
        }
        return 1;
    }

    private static String resolveStudentEmail(Etudiant__c student) {
        if (student == null) {
            return null;
        }
        if (student.isSet('Email__c') && String.isNotBlank(student.Email__c)) {
            return student.Email__c;
        }
        User u = (User) student.getSObject('Utilisateur_Salesforce__r');
        return (u != null && String.isNotBlank(u.Email)) ? u.Email : null;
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
