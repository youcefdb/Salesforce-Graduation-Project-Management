public with sharing class MyPFESubjectsController {
    private static final String STATUS_DISPONIBLE = 'Disponible';
    private static final String STATUS_ARCHIVE = 'Archivé';
    private static final String STATUS_RESERVE = 'Réservé';
    private static final String STATUS_AFFECTE = 'Affecté';
    private static final String DECISION_REFUSE = resolveRefusedDecisionValue();

    private static String resolveRefusedDecisionValue() {
        for (Schema.PicklistEntry entry : Sujet_PFE__c.D_cision_responsable__c.getDescribe().getPicklistValues()) {
            if (entry.isActive() && entry.getValue() != null && entry.getValue().toLowerCase().startsWith('refus')) {
                return entry.getValue();
            }
        }
        return 'Refusé';
    }

    @AuraEnabled
    public static List<Sujet_PFE__c> getMySubjects() {
        if (
            !Schema.sObjectType.Enseignant__c.isAccessible() ||
            !Schema.sObjectType.Sujet_PFE__c.isAccessible()
        ) {
            return new List<Sujet_PFE__c>();
        }

        Id teacherId = getCurrentTeacherId();
        if (teacherId == null) {
            return new List<Sujet_PFE__c>();
        }

        List<Sujet_PFE__c> subjects = new DependencyAccess().queryTeacherSubjects(teacherId, false);

        return (List<Sujet_PFE__c>) Security.stripInaccessible(
            AccessType.READABLE,
            subjects
        ).getRecords();
    }

    @AuraEnabled
    public static List<Sujet_PFE__c> getArchivedSubjects() {
        if (
            !Schema.sObjectType.Enseignant__c.isAccessible() ||
            !Schema.sObjectType.Sujet_PFE__c.isAccessible()
        ) {
            return new List<Sujet_PFE__c>();
        }

        Id teacherId = getCurrentTeacherId();
        if (teacherId == null) {
            return new List<Sujet_PFE__c>();
        }

        List<Sujet_PFE__c> subjects = new DependencyAccess().queryTeacherSubjects(teacherId, true);

        return (List<Sujet_PFE__c>) Security.stripInaccessible(
            AccessType.READABLE,
            subjects
        ).getRecords();
    }

    @AuraEnabled
    public static void updateMySubject(
        Id subjectId,
        String subjectTitle,
        String description,
        String objectives,
        String technologies
    ) {
        if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to update PFE subjects.');
        }

        Id teacherId = getCurrentTeacherId();
        if (teacherId == null) {
            throw new AuraHandledException('No Teacher record is associated with your account.');
        }

        if (String.isBlank(subjectTitle)) {
            throw new AuraHandledException('Subject title is required.');
        }
        String trimmedTitle = subjectTitle.trim();
        if (trimmedTitle.length() > 80) {
            throw new AuraHandledException('Subject title cannot exceed 80 characters.');
        }

        Sujet_PFE__c subject = getOwnedSubject(subjectId, teacherId);
        rejectIfStudentOriginated(subject, 'edited');
        if (subject.Statut__c == STATUS_ARCHIVE) {
            throw new AuraHandledException('Archived subjects cannot be edited.');
        }

        Sujet_PFE__c toUpdate = new Sujet_PFE__c(
            Id = subject.Id,
            Name = trimmedTitle,
            Description__c = description != null ? description.trim() : null,
            Objectifs_du_sujet__c = objectives != null ? objectives.trim() : null,
            Technologies_utilisees__c = technologies != null ? technologies.trim() : null
        );

        SObjectAccessDecision dec = Security.stripInaccessible(
            AccessType.UPDATABLE,
            new List<Sujet_PFE__c>{ toUpdate }
        );
        update dec.getRecords();
    }

    @AuraEnabled
    public static void archiveMySubject(Id subjectId) {
        if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to archive PFE subjects.');
        }

        Id teacherId = getCurrentTeacherId();
        if (teacherId == null) {
            throw new AuraHandledException('No Teacher record is associated with your account.');
        }

        Sujet_PFE__c subject = getOwnedSubject(subjectId, teacherId);
        rejectIfStudentOriginated(subject, 'archived');
        if (subject.Statut__c == STATUS_ARCHIVE) {
            throw new AuraHandledException('This subject is already archived.');
        }
        if (subject.Statut__c == STATUS_RESERVE || subject.Statut__c == STATUS_AFFECTE) {
            throw new AuraHandledException(
                'Cannot archive a subject that is currently reserved or assigned to students.'
            );
        }

        update new Sujet_PFE__c(Id = subject.Id, Statut__c = STATUS_ARCHIVE);
    }

    @AuraEnabled
    public static void unarchiveMySubject(Id subjectId) {
        if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to restore PFE subjects.');
        }

        Id teacherId = getCurrentTeacherId();
        if (teacherId == null) {
            throw new AuraHandledException('No Teacher record is associated with your account.');
        }

        Sujet_PFE__c subject = getOwnedSubject(subjectId, teacherId);
        rejectIfStudentOriginated(subject, 'restored');
        if (subject.Statut__c != STATUS_ARCHIVE) {
            throw new AuraHandledException('Only archived subjects can be restored.');
        }
        if (new DependencyAccess().isRejectedByResponsible(subject.Id)) {
            throw new AuraHandledException('Rejected subjects cannot be restored to Disponible.');
        }

        update new Sujet_PFE__c(Id = subject.Id, Statut__c = STATUS_DISPONIBLE);
    }

    @AuraEnabled
    public static void deleteMySubject(Id subjectId) {
        if (!Schema.sObjectType.Sujet_PFE__c.isDeletable()) {
            throw new AuraHandledException('You do not have permission to delete PFE subjects.');
        }

        Id teacherId = getCurrentTeacherId();
        if (teacherId == null) {
            throw new AuraHandledException('No Teacher record is associated with your account.');
        }

        Sujet_PFE__c subject = getOwnedSubject(subjectId, teacherId);
        rejectIfStudentOriginated(subject, 'deleted');
        if (subject.Statut__c == STATUS_RESERVE || subject.Statut__c == STATUS_AFFECTE) {
            throw new AuraHandledException(
                'Cannot delete a subject that is currently reserved or assigned to students.'
            );
        }

        if (hasDependencies(subject)) {
            throw new AuraHandledException(
                'Cannot delete this subject because it is linked to an existing PFE project or student group.'
            );
        }

        delete subject;
    }

    private without sharing class DependencyAccess {
        public List<Sujet_PFE__c> queryTeacherSubjects(Id teacherId, Boolean archivedOnly) {
            String soql =
                'SELECT Id, Name, Description__c, Specialite__c, Objectifs_du_sujet__c, ' +
                'Technologies_utilisees__c, Date_de_proposition__c, Encadrant__c, Statut__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Encadrant__c = :teacherId ' +
                (archivedOnly
                    ? 'AND Statut__c = :archiveStatus '
                    : 'AND (Statut__c = null OR Statut__c != :archiveStatus) ') +
                'AND Proposition_Sujet__c = null ' +
                'AND Etudiant_proposant__c = null ' +
                'AND (Type_de_proposition__c = null OR Type_de_proposition__c != \'Étudiant\') ' +
                (archivedOnly ? 'ORDER BY LastModifiedDate DESC' : 'ORDER BY CreatedDate DESC');
            return Database.queryWithBinds(
                soql,
                new Map<String, Object>{
                    'teacherId' => teacherId,
                    'archiveStatus' => STATUS_ARCHIVE
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Sujet_PFE__c> queryOwnedSubject(Id subjectId, Id teacherId) {
            return Database.queryWithBinds(
                'SELECT Id, Name, Statut__c, Description__c, Objectifs_du_sujet__c, ' +
                'Technologies_utilisees__c, Proposition_Sujet__c, Etudiant_proposant__c, Type_de_proposition__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Id = :subjectId AND Encadrant__c = :teacherId ' +
                'LIMIT 1',
                new Map<String, Object>{
                    'subjectId' => subjectId,
                    'teacherId' => teacherId
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Boolean hasDependencies(Sujet_PFE__c subject) {
            Map<String, Schema.SObjectField> sujetFields = Schema.SObjectType.Sujet_PFE__c.fields.getMap();
            if (sujetFields.containsKey('Proposition_Sujet__c')) {
                List<Sujet_PFE__c> rows = Database.queryWithBinds(
                    'SELECT Id, Proposition_Sujet__c FROM Sujet_PFE__c WHERE Id = :subjectId LIMIT 1',
                    new Map<String, Object>{ 'subjectId' => subject.Id },
                    AccessLevel.SYSTEM_MODE
                );
                Id proposalId = rows.isEmpty() ? null : (Id) rows[0].get('Proposition_Sujet__c');
                if (proposalId != null) {
                    Integer pfeCount = Database.countQueryWithBinds(
                        'SELECT COUNT() FROM PFE__c WHERE Sujet__c = :proposalId',
                        new Map<String, Object>{ 'proposalId' => proposalId },
                        AccessLevel.SYSTEM_MODE
                    );
                    Integer grpCount = Database.countQueryWithBinds(
                        'SELECT COUNT() FROM Groupe_PFE__c WHERE Sujet__c = :proposalId',
                        new Map<String, Object>{ 'proposalId' => proposalId },
                        AccessLevel.SYSTEM_MODE
                    );
                    if (pfeCount + grpCount > 0) {
                        return true;
                    }
                }
            }
            Map<String, Schema.SObjectField> pfeFields = Schema.SObjectType.PFE__c.fields.getMap();
            if (pfeFields.containsKey('Sujet_PFE__c')) {
                Integer directCount = Database.countQueryWithBinds(
                    'SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subjectId',
                    new Map<String, Object>{ 'subjectId' => subject.Id },
                    AccessLevel.SYSTEM_MODE
                );
                if (directCount > 0) {
                    return true;
                }
            }
            return false;
        }

        public Boolean isRejectedByResponsible(Id subjectId) {
            Map<String, Schema.SObjectField> sujetFields = Schema.SObjectType.Sujet_PFE__c.fields.getMap();
            if (!sujetFields.containsKey('D_cision_responsable__c')) {
                return false;
            }
            List<Sujet_PFE__c> rows = Database.queryWithBinds(
                'SELECT Id, D_cision_responsable__c FROM Sujet_PFE__c WHERE Id = :subjectId LIMIT 1',
                new Map<String, Object>{ 'subjectId' => subjectId },
                AccessLevel.SYSTEM_MODE
            );
            if (rows.isEmpty()) {
                return false;
            }
            return (String) rows[0].get('D_cision_responsable__c') == DECISION_REFUSE;
        }
    }

    private static Boolean hasDependencies(Sujet_PFE__c subject) {
        return new DependencyAccess().hasDependencies(subject);
    }

    private static Sujet_PFE__c getOwnedSubject(Id subjectId, Id teacherId) {
        if (subjectId == null) {
            throw new AuraHandledException('Subject ID is required.');
        }

        List<Sujet_PFE__c> subjects = new DependencyAccess().queryOwnedSubject(subjectId, teacherId);

        if (subjects.isEmpty()) {
            throw new AuraHandledException('Subject not found or you do not own this subject.');
        }

        return subjects[0];
    }

    private static void rejectIfStudentOriginated(Sujet_PFE__c subject, String actionVerb) {
        if (
            subject.Proposition_Sujet__c != null ||
            subject.Etudiant_proposant__c != null ||
            subject.Type_de_proposition__c == 'Étudiant'
        ) {
            throw new AuraHandledException(
                'Student-originated confirmed subjects cannot be ' + actionVerb + ' from My PFE Subjects.'
            );
        }
    }

    private static Id getCurrentTeacherId() {
        Id currentUserId = UserInfo.getUserId();

        List<Enseignant__c> teachers = [
            SELECT Id
            FROM Enseignant__c
            WHERE Utilisateur_Salesforce__c = :currentUserId
            LIMIT 1
        ];

        return teachers.isEmpty() ? null : teachers[0].Id;
    }
}