public with sharing class ResponsibleSubjectsController {
    private static final String TRACK_LMD = 'LMD';
    private static final String TRACK_INGENIEUR = 'INGENIEUR';
    private static final String STUDENT_TRACK_MASTER = 'Master';
    private static final String STUDENT_TRACK_INGENIEUR = 'Ingenieur';

    private static final String STATUS_DISPONIBLE = 'Disponible';
    private static final String STATUS_RESERVE = 'Réservé';
    private static final String STATUS_AFFECTE = 'Affecté';
    private static final String STATUS_ARCHIVE = 'Archivé';
    private static final String STATUS_REFUSE = 'Refusé';
    private static final String DECISION_REFUSE = resolveRefusedDecisionValue();
    private static final Integer QUERY_LIMIT = 200;

    private static String resolveRefusedDecisionValue() {
        for (Schema.PicklistEntry entry : Sujet_PFE__c.D_cision_responsable__c.getDescribe().getPicklistValues()) {
            if (entry.isActive()) {
                String val = entry.getValue() != null ? entry.getValue().toLowerCase() : '';
                if (val.startsWith('refus')) {
                    return entry.getValue();
                }
            }
        }
        return 'Refusé';
    }

    public class TeacherOption {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
    }

    public class SubjectItem {
        @AuraEnabled public Id id;
        @AuraEnabled public String title;
        @AuraEnabled public String description;
        @AuraEnabled public String objectives;
        @AuraEnabled public String problematique;
        @AuraEnabled public String technologies;
        @AuraEnabled public String specialty;
        @AuraEnabled public String status;
        @AuraEnabled public String proposalType;
        @AuraEnabled public Date proposalDate;
        @AuraEnabled public Id teacherId;
        @AuraEnabled public String teacherName;
        @AuraEnabled public Id proposingStudentId;
        @AuraEnabled public String proposingStudentName;
        @AuraEnabled public String studentTrack;
        @AuraEnabled public String responsibleDecision;
        @AuraEnabled public String responsibleComment;
        @AuraEnabled public Boolean isArchived;
        @AuraEnabled public Boolean isStudentOriginated;
        @AuraEnabled public Boolean canEdit;
        @AuraEnabled public Boolean canArchive;
        @AuraEnabled public Boolean canRestore;
        @AuraEnabled public Boolean canDelete;
    }

    public class SubjectsPageDTO {
        @AuraEnabled public String responsibleType;
        @AuraEnabled public String trackLabel;
        @AuraEnabled public Integer totalCount;
        @AuraEnabled public Integer availableCount;
        @AuraEnabled public Integer archivedCount;
        @AuraEnabled public List<TeacherOption> teachers;
        @AuraEnabled public List<SubjectItem> subjects;

        public SubjectsPageDTO() {
            this.totalCount = 0;
            this.availableCount = 0;
            this.archivedCount = 0;
            this.teachers = new List<TeacherOption>();
            this.subjects = new List<SubjectItem>();
        }
    }

    private class ResponsibleAuthContext {
        public Enseignant__c teacher;
        public Responsable_c__c responsible;
        public String responsibleType;
        public String allowedStudentTrack;
    }

    private without sharing class PrivilegedSubjectAccess {
        public List<Enseignant__c> findTeacher(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Prenom__c, Nom__c ' +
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
                'SELECT Id, Type_responsable__c ' +
                'FROM Responsable_c__c ' +
                'WHERE User__c = :userId ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT 1',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Sujet_PFE__c> queryTrackSubjects(Id teacherId, String studentTrack, Integer rowLimit) {
            return Database.queryWithBinds(
                'SELECT Id, Name, Description__c, Objectifs_du_sujet__c, Probl_matique_du_sujet__c, ' +
                'Technologies_utilisees__c, Specialite__c, Statut__c, Type_de_proposition__c, ' +
                'Date_de_proposition__c, Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c, ' +
                'Proposition_Sujet__c, Etudiant_proposant__c, Etudiant_proposant__r.Prenom__c, Etudiant_proposant__r.Nom__c, ' +
                'Etudiant_proposant__r.Type_Etudiant__c, D_cision_responsable__c, ' +
                'Commentaire_responsable__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE (Etudiant_proposant__c = null OR Etudiant_proposant__r.Type_Etudiant__c = :studentTrack) ' +
                'AND Statut__c != :statusRefuse ' +
                'AND (Statut__c != :statusArchive OR Encadrant__c = :teacherId) ' +
                'ORDER BY CreatedDate DESC ' +
                'LIMIT :rowLimit',
                new Map<String, Object>{
                    'teacherId' => teacherId,
                    'studentTrack' => studentTrack,
                    'statusArchive' => STATUS_ARCHIVE,
                    'statusRefuse' => STATUS_REFUSE,
                    'rowLimit' => rowLimit
                },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Sujet_PFE__c> findSubjectById(Id subjectId) {
            return Database.queryWithBinds(
                'SELECT Id, Name, Description__c, Objectifs_du_sujet__c, Probl_matique_du_sujet__c, ' +
                'Technologies_utilisees__c, Specialite__c, Statut__c, Type_de_proposition__c, ' +
                'Date_de_proposition__c, Encadrant__c, Encadrant__r.Prenom__c, Encadrant__r.Nom__c, ' +
                'Proposition_Sujet__c, Etudiant_proposant__c, Etudiant_proposant__r.Prenom__c, Etudiant_proposant__r.Nom__c, ' +
                'Etudiant_proposant__r.Type_Etudiant__c, D_cision_responsable__c, ' +
                'Commentaire_responsable__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Id = :subjectId ' +
                'LIMIT 1',
                new Map<String, Object>{ 'subjectId' => subjectId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Integer countProposalDependencies(Id subjectId) {
            Map<String, Schema.SObjectField> sujetFields = Schema.SObjectType.Sujet_PFE__c.fields.getMap();
            if (!sujetFields.containsKey('Proposition_Sujet__c')) {
                return 0;
            }
            List<Sujet_PFE__c> rows = Database.queryWithBinds(
                'SELECT Id, Proposition_Sujet__c FROM Sujet_PFE__c WHERE Id = :subjectId LIMIT 1',
                new Map<String, Object>{ 'subjectId' => subjectId },
                AccessLevel.SYSTEM_MODE
            );
            Id proposalId = rows.isEmpty() ? null : (Id) rows[0].get('Proposition_Sujet__c');
            if (proposalId == null) {
                return 0;
            }
            Integer pfeCount = Database.countQueryWithBinds(
                'SELECT COUNT() FROM PFE__c WHERE Sujet__c = :proposalId',
                new Map<String, Object>{ 'proposalId' => proposalId },
                AccessLevel.SYSTEM_MODE
            );
            Integer groupCount = Database.countQueryWithBinds(
                'SELECT COUNT() FROM Groupe_PFE__c WHERE Sujet__c = :proposalId',
                new Map<String, Object>{ 'proposalId' => proposalId },
                AccessLevel.SYSTEM_MODE
            );
            return pfeCount + groupCount;
        }

        public Integer countDirectSubjectPfeDependencies(Id subjectId) {
            Map<String, Schema.SObjectField> pfeFields = Schema.SObjectType.PFE__c.fields.getMap();
            if (!pfeFields.containsKey('Sujet_PFE__c')) {
                return 0;
            }
            return Database.countQueryWithBinds(
                'SELECT COUNT() FROM PFE__c WHERE Sujet_PFE__c = :subjectId',
                new Map<String, Object>{ 'subjectId' => subjectId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public void updateSubject(Sujet_PFE__c subject) {
            Database.update(subject, AccessLevel.SYSTEM_MODE);
        }

        public void deleteSubject(Sujet_PFE__c subject) {
            Database.delete(subject, AccessLevel.SYSTEM_MODE);
        }
    }

    @AuraEnabled
    public static SubjectsPageDTO getSubjects(
        String searchTerm,
        String statusFilter,
        String teacherIdFilter
    ) {
        ResponsibleAuthContext ctx = requireAuthorizedResponsible();
        if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to read PFE subjects.');
        }

        PrivilegedSubjectAccess access = new PrivilegedSubjectAccess();
        List<Sujet_PFE__c> rawSubjects = access.queryTrackSubjects(
            ctx.teacher.Id,
            ctx.allowedStudentTrack,
            QUERY_LIMIT
        );
        Set<Id> studentOriginatedIds = new Set<Id>();
        for (Sujet_PFE__c raw : rawSubjects) {
            if (isStudentOriginatedSubject(raw)) {
                studentOriginatedIds.add(raw.Id);
            }
        }
        List<Sujet_PFE__c> readableSubjects = (List<Sujet_PFE__c>) Security.stripInaccessible(
            AccessType.READABLE,
            rawSubjects
        ).getRecords();

        SubjectsPageDTO dto = new SubjectsPageDTO();
        dto.responsibleType = ctx.responsibleType;
        dto.trackLabel = ctx.responsibleType == TRACK_INGENIEUR ? 'Ingénieur' : 'LMD';

        Map<Id, String> teacherMap = new Map<Id, String>();
        String normalizedSearch = String.isNotBlank(searchTerm) ? searchTerm.trim().toLowerCase() : null;
        String normalizedStatus = String.isNotBlank(statusFilter) ? statusFilter.trim() : null;
        String normalizedTeacherId = String.isNotBlank(teacherIdFilter) ? teacherIdFilter.trim() : null;

        for (Sujet_PFE__c s : readableSubjects) {
            SubjectItem item = mapSubject(s, ctx.teacher.Id, studentOriginatedIds.contains(s.Id));

            dto.totalCount++;
            if (item.status == STATUS_DISPONIBLE) {
                dto.availableCount++;
            } else if (item.status == STATUS_ARCHIVE) {
                dto.archivedCount++;
            }

            if (item.teacherId != null && String.isNotBlank(item.teacherName) && !teacherMap.containsKey(item.teacherId)) {
                teacherMap.put(item.teacherId, item.teacherName);
            }

            if (matchesFilters(item, normalizedSearch, normalizedStatus, normalizedTeacherId)) {
                dto.subjects.add(item);
            }
        }

        for (Id tId : teacherMap.keySet()) {
            TeacherOption opt = new TeacherOption();
            opt.id = tId;
            opt.name = teacherMap.get(tId);
            dto.teachers.add(opt);
        }

        return dto;
    }

    @AuraEnabled
    public static SubjectItem updateSubject(
        Id subjectId,
        String title,
        String description,
        String objectives,
        String technologies,
        String specialty
    ) {
        ResponsibleAuthContext ctx = requireAuthorizedResponsible();
        if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to update PFE subjects.');
        }
        if (subjectId == null) {
            throw new AuraHandledException('Subject ID is required.');
        }
        if (String.isBlank(title)) {
            throw new AuraHandledException('Subject title is required.');
        }
        String trimmedTitle = title.trim();
        if (trimmedTitle.length() > 80) {
            throw new AuraHandledException('Subject title cannot exceed 80 characters.');
        }

        PrivilegedSubjectAccess access = new PrivilegedSubjectAccess();
        Sujet_PFE__c subject = getAuthorizedSubject(subjectId, ctx, access);

        if (isStudentOriginatedSubject(subject)) {
            throw new AuraHandledException(
                'Confirmed student-originated PFE subjects cannot be edited from Subject Management.'
            );
        }
        if (subject.Statut__c == STATUS_ARCHIVE) {
            throw new AuraHandledException('Archived subjects must be restored before editing.');
        }

        Sujet_PFE__c toUpdate = new Sujet_PFE__c(
            Id = subject.Id,
            Name = trimmedTitle,
            Description__c = description != null ? description.trim() : null,
            Objectifs_du_sujet__c = objectives != null ? objectives.trim() : null,
            Technologies_utilisees__c = technologies != null ? technologies.trim() : null,
            Specialite__c = specialty != null ? specialty.trim() : null
        );

        SObjectAccessDecision dec = Security.stripInaccessible(
            AccessType.UPDATABLE,
            new List<Sujet_PFE__c>{ toUpdate }
        );
        access.updateSubject((Sujet_PFE__c) dec.getRecords()[0]);

        List<Sujet_PFE__c> refreshedRaw = access.findSubjectById(subject.Id);
        Boolean refreshedIsStudent = !refreshedRaw.isEmpty() && isStudentOriginatedSubject(refreshedRaw[0]);
        List<Sujet_PFE__c> refreshed = (List<Sujet_PFE__c>) Security.stripInaccessible(
            AccessType.READABLE,
            refreshedRaw
        ).getRecords();
        return mapSubject(refreshed[0], ctx.teacher.Id, refreshedIsStudent);
    }

    @AuraEnabled
    public static void archiveSubject(Id subjectId) {
        ResponsibleAuthContext ctx = requireAuthorizedResponsible();
        if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to archive PFE subjects.');
        }

        PrivilegedSubjectAccess access = new PrivilegedSubjectAccess();
        Sujet_PFE__c subject = getAuthorizedSubject(subjectId, ctx, access);

        if (subject.Statut__c == STATUS_ARCHIVE) {
            throw new AuraHandledException('This subject is already archived.');
        }
        if (subject.Statut__c == STATUS_RESERVE || subject.Statut__c == STATUS_AFFECTE) {
            throw new AuraHandledException(
                'Cannot archive a subject that is currently reserved or assigned to students.'
            );
        }

        access.updateSubject(new Sujet_PFE__c(Id = subject.Id, Statut__c = STATUS_ARCHIVE));
    }

    @AuraEnabled
    public static void restoreSubject(Id subjectId) {
        ResponsibleAuthContext ctx = requireAuthorizedResponsible();
        if (!Schema.sObjectType.Sujet_PFE__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to restore PFE subjects.');
        }

        PrivilegedSubjectAccess access = new PrivilegedSubjectAccess();
        Sujet_PFE__c subject = getAuthorizedSubject(subjectId, ctx, access);

        if (subject.Statut__c != STATUS_ARCHIVE) {
            throw new AuraHandledException('Only archived subjects can be restored.');
        }
        if (subject.D_cision_responsable__c == DECISION_REFUSE) {
            throw new AuraHandledException('Rejected subjects cannot be restored to Disponible.');
        }

        access.updateSubject(new Sujet_PFE__c(Id = subject.Id, Statut__c = STATUS_DISPONIBLE));
    }

    @AuraEnabled
    public static void deleteSubject(Id subjectId) {
        ResponsibleAuthContext ctx = requireAuthorizedResponsible();
        if (!Schema.sObjectType.Sujet_PFE__c.isDeletable()) {
            throw new AuraHandledException('You do not have permission to delete PFE subjects.');
        }

        PrivilegedSubjectAccess access = new PrivilegedSubjectAccess();
        Sujet_PFE__c subject = getAuthorizedSubject(subjectId, ctx, access);

        if (subject.Statut__c == STATUS_RESERVE || subject.Statut__c == STATUS_AFFECTE) {
            throw new AuraHandledException(
                'Cannot delete a subject that is currently reserved or assigned to students.'
            );
        }

        Integer depCount = access.countProposalDependencies(subject.Id) +
            access.countDirectSubjectPfeDependencies(subject.Id);
        if (depCount > 0) {
            throw new AuraHandledException(
                'Cannot delete this subject because it is linked to an existing PFE project or student group.'
            );
        }

        access.deleteSubject(new Sujet_PFE__c(Id = subject.Id));
    }

    private static ResponsibleAuthContext requireAuthorizedResponsible() {
        Id currentUserId = UserInfo.getUserId();
        PrivilegedSubjectAccess access = new PrivilegedSubjectAccess();

        List<Enseignant__c> teachers = access.findTeacher(currentUserId);
        List<Responsable_c__c> responsibles = access.findResponsible(currentUserId);

        if (teachers.isEmpty() || responsibles.isEmpty()) {
            throw new AuraHandledException(
                'Access denied: Only authorized Responsible users can manage PFE subjects.'
            );
        }

        Responsable_c__c resp = responsibles[0];
        String respType = resp.Type_responsable__c;
        String allowedTrack;
        if (respType == TRACK_LMD) {
            allowedTrack = STUDENT_TRACK_MASTER;
        } else if (respType == TRACK_INGENIEUR) {
            allowedTrack = STUDENT_TRACK_INGENIEUR;
        } else {
            throw new AuraHandledException(
                'Your Responsible profile does not have a valid academic track (LMD or INGENIEUR).'
            );
        }

        ResponsibleAuthContext ctx = new ResponsibleAuthContext();
        ctx.teacher = teachers[0];
        ctx.responsible = resp;
        ctx.responsibleType = respType;
        ctx.allowedStudentTrack = allowedTrack;
        return ctx;
    }

    private static Sujet_PFE__c getAuthorizedSubject(
        Id subjectId,
        ResponsibleAuthContext ctx,
        PrivilegedSubjectAccess access
    ) {
        if (subjectId == null) {
            throw new AuraHandledException('Subject ID is required.');
        }

        List<Sujet_PFE__c> found = access.findSubjectById(subjectId);
        if (found.isEmpty()) {
            throw new AuraHandledException('PFE subject not found.');
        }

        Sujet_PFE__c subject = found[0];
        if (subject.Encadrant__c != ctx.teacher.Id) {
            throw new AuraHandledException(
                'Access denied: You can only manage PFE subjects that you own.'
            );
        }
        if (subject.Etudiant_proposant__c != null) {
            Etudiant__c student = (Etudiant__c) subject.getSObject('Etudiant_proposant__r');
            String track = student != null ? student.Type_Etudiant__c : null;
            if (track != ctx.allowedStudentTrack) {
                throw new AuraHandledException(
                    'Access denied: This subject belongs to a different academic track.'
                );
            }
        }
        return subject;
    }

    private static Boolean isStudentOriginatedSubject(Sujet_PFE__c subject) {
        if (subject == null) {
            return false;
        }
        Boolean hasProposal = subject.isSet('Proposition_Sujet__c') && subject.Proposition_Sujet__c != null;
        Boolean hasStudent = subject.isSet('Etudiant_proposant__c') && subject.Etudiant_proposant__c != null;
        Boolean isStudentType = subject.isSet('Type_de_proposition__c') && subject.Type_de_proposition__c == 'Étudiant';
        return hasProposal || hasStudent || isStudentType;
    }

    private static SubjectItem mapSubject(Sujet_PFE__c s, Id currentTeacherId, Boolean isStudentOriginated) {
        SubjectItem item = new SubjectItem();
        item.id = s.Id;
        item.title = s.Name;
        item.description = s.isSet('Description__c') ? s.Description__c : null;
        item.objectives = s.isSet('Objectifs_du_sujet__c') ? s.Objectifs_du_sujet__c : null;
        item.problematique = s.isSet('Probl_matique_du_sujet__c') ? s.Probl_matique_du_sujet__c : null;
        item.technologies = s.isSet('Technologies_utilisees__c') ? s.Technologies_utilisees__c : null;
        item.specialty = s.isSet('Specialite__c') ? s.Specialite__c : null;
        item.status = s.isSet('Statut__c') ? s.Statut__c : null;
        item.proposalType = s.isSet('Type_de_proposition__c') ? s.Type_de_proposition__c : null;
        item.proposalDate = s.isSet('Date_de_proposition__c') ? s.Date_de_proposition__c : null;
        item.teacherId = s.isSet('Encadrant__c') ? s.Encadrant__c : null;
        item.proposingStudentId = s.isSet('Etudiant_proposant__c') ? s.Etudiant_proposant__c : null;
        item.responsibleDecision = s.isSet('D_cision_responsable__c') ? s.D_cision_responsable__c : null;
        item.responsibleComment = s.isSet('Commentaire_responsable__c') ? s.Commentaire_responsable__c : null;

        Enseignant__c ens = (Enseignant__c) s.getSObject('Encadrant__r');
        if (ens != null) {
            item.teacherName = joinName(
                ens.isSet('Prenom__c') ? ens.Prenom__c : null,
                ens.isSet('Nom__c') ? ens.Nom__c : null
            );
        }

        Etudiant__c stu = (Etudiant__c) s.getSObject('Etudiant_proposant__r');
        if (stu != null) {
            item.proposingStudentName = joinName(
                stu.isSet('Prenom__c') ? stu.Prenom__c : null,
                stu.isSet('Nom__c') ? stu.Nom__c : null
            );
            item.studentTrack = stu.isSet('Type_Etudiant__c') ? stu.Type_Etudiant__c : null;
        }

        Boolean isOwner = (item.teacherId != null && item.teacherId == currentTeacherId);
        Boolean isArch = (item.status == STATUS_ARCHIVE);
        Boolean isLocked = (item.status == STATUS_RESERVE || item.status == STATUS_AFFECTE);
        item.isArchived = isArch;
        item.isStudentOriginated = isStudentOriginated;
        item.canEdit = isOwner && !isArch && !isStudentOriginated && Schema.sObjectType.Sujet_PFE__c.isUpdateable();
        item.canArchive = isOwner && !isArch && !isLocked && Schema.sObjectType.Sujet_PFE__c.isUpdateable();
        item.canRestore = isOwner && isArch && item.responsibleDecision != DECISION_REFUSE && Schema.sObjectType.Sujet_PFE__c.isUpdateable();
        item.canDelete = isOwner && !isLocked && Schema.sObjectType.Sujet_PFE__c.isDeletable();
        return item;
    }

    private static Boolean matchesFilters(
        SubjectItem item,
        String searchTerm,
        String statusFilter,
        String teacherIdFilter
    ) {
        if (statusFilter == 'ACTIVE') {
            if (item.isArchived) {
                return false;
            }
        } else if (statusFilter != null && item.status != statusFilter) {
            return false;
        }

        if (teacherIdFilter != null && String.valueOf(item.teacherId) != teacherIdFilter) {
            return false;
        }

        if (searchTerm != null) {
            Boolean matchesTitle = item.title != null && item.title.toLowerCase().contains(searchTerm);
            Boolean matchesSpec = item.specialty != null && item.specialty.toLowerCase().contains(searchTerm);
            Boolean matchesTech = item.technologies != null && item.technologies.toLowerCase().contains(searchTerm);
            Boolean matchesTeacher = item.teacherName != null && item.teacherName.toLowerCase().contains(searchTerm);
            if (!matchesTitle && !matchesSpec && !matchesTech && !matchesTeacher) {
                return false;
            }
        }
        return true;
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