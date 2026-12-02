public with sharing class TeacherDashboardController {
    private static final Integer PREVIEW_LIMIT = 5;
    private static final String PFE_STATUS_ACTIVE = 'En cours';

    public class TeacherDashboardDTO {
        @AuraEnabled public Id userId;
        @AuraEnabled public String teacherName;
        @AuraEnabled public String academicGrade;
        @AuraEnabled public String photoUrl;
        @AuraEnabled public Boolean hasCustomPhoto;
        @AuraEnabled public Boolean hasTeacherRecord;

        @AuraEnabled public Integer supervisedProjectsCount;
        @AuraEnabled public Integer proposedSubjectsCount;
        @AuraEnabled public Integer activeProjectsCount;
        @AuraEnabled public Integer unreadNotificationsCount;

        @AuraEnabled public List<SupervisedProjectItem> recentProjects;
        @AuraEnabled public List<ProposedSubjectItem> recentProposals;
        @AuraEnabled public List<NotificationItem> recentNotifications;
        @AuraEnabled public List<String> warnings;

        public TeacherDashboardDTO() {
            this.hasCustomPhoto = false;
            this.hasTeacherRecord = false;
            this.supervisedProjectsCount = 0;
            this.proposedSubjectsCount = 0;
            this.activeProjectsCount = 0;
            this.unreadNotificationsCount = 0;
            this.recentProjects = new List<SupervisedProjectItem>();
            this.recentProposals = new List<ProposedSubjectItem>();
            this.recentNotifications = new List<NotificationItem>();
            this.warnings = new List<String>();
        }
    }

    public class SupervisedProjectItem {
        @AuraEnabled public Id id;
        @AuraEnabled public String projectNumber;
        @AuraEnabled public String title;
        @AuraEnabled public String groupName;
        @AuraEnabled public String teamLeaderName;
        @AuraEnabled public String status;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date expectedEndDate;
    }

    public class ProposedSubjectItem {
        @AuraEnabled public Id id;
        @AuraEnabled public String title;
        @AuraEnabled public String description;
        @AuraEnabled public Date submissionDate;
        @AuraEnabled public String reviewStatus;
        @AuraEnabled public String responsibleComment;
    }

    public class NotificationItem {
        @AuraEnabled public Id id;
        @AuraEnabled public String title;
        @AuraEnabled public String message;
        @AuraEnabled public Datetime notificationDate;
        @AuraEnabled public Boolean isRead;
        @AuraEnabled public String notificationType;
    }

    /**
     * Retrieves all statistics and recent preview items for the authenticated Teacher.
     * Strictly resolves the user via UserInfo.getUserId().
     */
    @AuraEnabled(cacheable=true)
    public static TeacherDashboardDTO getTeacherDashboardData() {
        Id currentUserId = UserInfo.getUserId();
        TeacherDashboardDTO dto = new TeacherDashboardDTO();
        dto.userId = currentUserId;

        try {
            loadUserInfo(currentUserId, dto);
            Id teacherId = loadTeacherInfo(currentUserId, dto);

            if (teacherId != null) {
                loadProjectStatsAndPreview(teacherId, dto);
                loadProposalStatsAndPreview(teacherId, dto);
            }

            loadNotificationStatsAndPreview(currentUserId, dto);
        } catch (Exception ex) {
            throw new AuraHandledException(
                'Unable to load dashboard data at this time. Please try again later.'
            );
        }

        return dto;
    }

    private static void loadUserInfo(Id currentUserId, TeacherDashboardDTO dto) {
        if (!Schema.sObjectType.User.isAccessible()) {
            throw new AuraHandledException('Insufficient permissions to access User information.');
        }

        try {
            List<User> users = [
                SELECT Id, Name, FullPhotoUrl, SmallPhotoUrl, IsProfilePhotoActive
                FROM User
                WHERE Id = :currentUserId
                WITH USER_MODE
                LIMIT 1
            ];

            if (!users.isEmpty()) {
                User currentUser = users[0];
                dto.teacherName = currentUser.Name;
                dto.hasCustomPhoto = currentUser.IsProfilePhotoActive == true;
                dto.photoUrl = String.isNotBlank(currentUser.FullPhotoUrl)
                    ? currentUser.FullPhotoUrl
                    : currentUser.SmallPhotoUrl;
            }
        } catch (System.QueryException qe) {
            List<User> fallbackUsers = [
                SELECT Id, Name, SmallPhotoUrl
                FROM User
                WHERE Id = :currentUserId
                LIMIT 1
            ];
            if (!fallbackUsers.isEmpty()) {
                dto.teacherName = fallbackUsers[0].Name;
                dto.photoUrl = fallbackUsers[0].SmallPhotoUrl;
            }
        }
    }

    private without sharing class SelfDashboardReader {
        public List<Enseignant__c> findTeacher(Id userId) {
            return [
                SELECT Id, Prenom__c, Nom__c, Grade__c
                FROM Enseignant__c
                WHERE Utilisateur_Salesforce__c = :userId
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
        }

        public List<AggregateResult> aggregateProjectCounts(Id teacherId) {
            return [
                SELECT Statut__c status, COUNT(Id) cnt
                FROM PFE__c
                WHERE Encadrant__c = :teacherId
                GROUP BY Statut__c
            ];
        }

        public List<PFE__c> findRecentProjects(Id teacherId) {
            return [
                SELECT
                    Id, Name, Statut__c, Date_Debut__c, Date_Fin_Prevue__c,
                    Sujet__c, Sujet__r.Name,
                    Groupe__c, Groupe__r.Name, Groupe__r.Name__c,
                    Groupe__r.Chef_equipe__c, Groupe__r.Chef_equipe__r.Prenom__c, Groupe__r.Chef_equipe__r.Nom__c
                FROM PFE__c
                WHERE Encadrant__c = :teacherId
                ORDER BY CreatedDate DESC
                LIMIT :PREVIEW_LIMIT
            ];
        }

        public Integer countProposals(Id teacherId) {
            return [
                SELECT COUNT()
                FROM proposition_sujet__c
                WHERE Enseignant__c = :teacherId
            ];
        }

        public List<proposition_sujet__c> findRecentProposals(Id teacherId) {
            return [
                SELECT Id, Name, Description__c, Date_Proposition__c, Decision_Responsable__c, Commentaire_Decision__c
                FROM proposition_sujet__c
                WHERE Enseignant__c = :teacherId
                ORDER BY Date_Proposition__c DESC NULLS LAST, CreatedDate DESC
                LIMIT :PREVIEW_LIMIT
            ];
        }

        public Integer countUnreadNotifications(Id userId) {
            return [
                SELECT COUNT()
                FROM Notification__c
                WHERE Destinataire__c = :userId AND Lu__c = false
            ];
        }

        public List<Notification__c> findRecentNotifications(Id userId) {
            return [
                SELECT Id, Name, Titre__c, Message__c, Date_Notification__c, Lu__c, Type_Notification__c
                FROM Notification__c
                WHERE Destinataire__c = :userId
                ORDER BY Date_Notification__c DESC NULLS LAST, CreatedDate DESC
                LIMIT :PREVIEW_LIMIT
            ];
        }
    }

    private static Id loadTeacherInfo(Id currentUserId, TeacherDashboardDTO dto) {
        if (!Schema.sObjectType.Enseignant__c.isAccessible()) {
            dto.warnings.add('You do not have access to Teacher records.');
            return null;
        }

        List<Enseignant__c> raw = new SelfDashboardReader().findTeacher(currentUserId);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.READABLE, raw);
        List<Enseignant__c> teachers = (List<Enseignant__c>) dec.getRecords();

        if (teachers.isEmpty()) {
            dto.hasTeacherRecord = false;
            dto.warnings.add(
                'No Teacher profile is linked to your user account. Project and proposal statistics are unavailable.'
            );
            return null;
        }

        Enseignant__c teacher = teachers[0];
        dto.hasTeacherRecord = true;
        dto.academicGrade = teacher.isSet('Grade__c') ? teacher.Grade__c : null;

        String academicName = joinName(
            teacher.isSet('Prenom__c') ? teacher.Prenom__c : null,
            teacher.isSet('Nom__c') ? teacher.Nom__c : null
        );
        if (String.isNotBlank(academicName)) {
            dto.teacherName = academicName;
        }

        return teacher.Id;
    }

    private static void loadProjectStatsAndPreview(Id teacherId, TeacherDashboardDTO dto) {
        if (!Schema.sObjectType.PFE__c.isAccessible()) {
            dto.warnings.add('You do not have access to PFE project records.');
            return;
        }

        try {
            SelfDashboardReader reader = new SelfDashboardReader();
            Integer totalProjects = 0;
            Integer activeProjects = 0;
            for (AggregateResult ar : reader.aggregateProjectCounts(teacherId)) {
                Integer cnt = (Integer) ar.get('cnt');
                String statusVal = (String) ar.get('status');
                totalProjects += cnt;
                if (statusVal == PFE_STATUS_ACTIVE) {
                    activeProjects += cnt;
                }
            }
            dto.supervisedProjectsCount = totalProjects;
            dto.activeProjectsCount = activeProjects;

            List<PFE__c> rawProjects = reader.findRecentProjects(teacherId);

            SObjectAccessDecision decision = Security.stripInaccessible(
                AccessType.READABLE,
                rawProjects
            );
            List<PFE__c> projects = (List<PFE__c>) decision.getRecords();

            for (PFE__c pfe : projects) {
                SupervisedProjectItem item = new SupervisedProjectItem();
                item.id = pfe.Id;
                item.projectNumber = pfe.Name;
                item.title = (pfe.isSet('Sujet__c') &&
                    pfe.Sujet__r != null &&
                    String.isNotBlank(pfe.Sujet__r.Name))
                    ? pfe.Sujet__r.Name
                    : pfe.Name;
                item.status = pfe.isSet('Statut__c') ? pfe.Statut__c : null;
                item.startDate = pfe.isSet('Date_Debut__c') ? pfe.Date_Debut__c : null;
                item.expectedEndDate = pfe.isSet('Date_Fin_Prevue__c') ? pfe.Date_Fin_Prevue__c : null;

                if (pfe.isSet('Groupe__c') && pfe.Groupe__r != null) {
                    item.groupName = (pfe.Groupe__r.isSet('Name__c') &&
                        String.isNotBlank(pfe.Groupe__r.Name__c))
                        ? pfe.Groupe__r.Name__c
                        : pfe.Groupe__r.Name;
                    if (
                        pfe.Groupe__r.isSet('Chef_equipe__c') &&
                        pfe.Groupe__r.Chef_equipe__r != null
                    ) {
                        item.teamLeaderName = joinName(
                            pfe.Groupe__r.Chef_equipe__r.isSet('Prenom__c')
                                ? pfe.Groupe__r.Chef_equipe__r.Prenom__c
                                : null,
                            pfe.Groupe__r.Chef_equipe__r.isSet('Nom__c')
                                ? pfe.Groupe__r.Chef_equipe__r.Nom__c
                                : null
                        );
                    }
                }

                dto.recentProjects.add(item);
            }
        } catch (System.QueryException qe) {
            dto.warnings.add('Insufficient permissions to read PFE project statistics.');
        }
    }

    private static void loadProposalStatsAndPreview(Id teacherId, TeacherDashboardDTO dto) {
        if (!Schema.sObjectType.proposition_sujet__c.isAccessible()) {
            dto.warnings.add('You do not have access to subject proposal records.');
            return;
        }

        try {
            SelfDashboardReader reader = new SelfDashboardReader();
            dto.proposedSubjectsCount = reader.countProposals(teacherId);

            List<proposition_sujet__c> rawProposals = reader.findRecentProposals(teacherId);

            SObjectAccessDecision decision = Security.stripInaccessible(
                AccessType.READABLE,
                rawProposals
            );
            List<proposition_sujet__c> proposals = (List<proposition_sujet__c>) decision.getRecords();

            for (proposition_sujet__c prop : proposals) {
                ProposedSubjectItem item = new ProposedSubjectItem();
                item.id = prop.Id;
                item.title = prop.Name;
                item.description = prop.isSet('Description__c') ? prop.Description__c : null;
                item.submissionDate = prop.isSet('Date_Proposition__c')
                    ? prop.Date_Proposition__c
                    : null;
                item.reviewStatus = prop.isSet('Decision_Responsable__c')
                    ? prop.Decision_Responsable__c
                    : null;
                item.responsibleComment = prop.isSet('Commentaire_Decision__c')
                    ? prop.Commentaire_Decision__c
                    : null;
                dto.recentProposals.add(item);
            }
        } catch (System.QueryException qe) {
            dto.warnings.add('Insufficient permissions to read subject proposal details.');
        }
    }

    private static void loadNotificationStatsAndPreview(Id currentUserId, TeacherDashboardDTO dto) {
        if (!Schema.sObjectType.Notification__c.isAccessible()) {
            dto.warnings.add('You do not have access to Notification records.');
            return;
        }

        try {
            SelfDashboardReader reader = new SelfDashboardReader();
            dto.unreadNotificationsCount = reader.countUnreadNotifications(currentUserId);

            List<Notification__c> rawNotifs = reader.findRecentNotifications(currentUserId);
            SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, rawNotifs);

            for (Notification__c n : (List<Notification__c>) decision.getRecords()) {
                NotificationItem item = new NotificationItem();
                item.id = n.Id;
                item.title = (n.isSet('Titre__c') && String.isNotBlank(n.Titre__c)) ? n.Titre__c : n.Name;
                item.message = n.isSet('Message__c') ? n.Message__c : null;
                item.notificationDate = n.isSet('Date_Notification__c') ? n.Date_Notification__c : null;
                item.isRead = n.isSet('Lu__c') && n.Lu__c == true;
                item.notificationType = n.isSet('Type_Notification__c') ? n.Type_Notification__c : null;
                dto.recentNotifications.add(item);
            }
        } catch (System.QueryException qe) {
            dto.warnings.add('Insufficient field permissions to read Notifications.');
        }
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
