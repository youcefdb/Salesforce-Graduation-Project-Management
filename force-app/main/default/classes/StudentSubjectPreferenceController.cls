public with sharing class StudentSubjectPreferenceController {

    private class StudentContext {
        Id studentId;
        Id groupId;
        Id leaderId;
    }

    private without sharing class PreferenceReader {
        public List<Etudiant__c> findStudentByUserId(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Groupe__c ' +
                'FROM Etudiant__c ' +
                'WHERE Utilisateur_Salesforce__c = :userId ' +
                'LIMIT 1',
                new Map<String, Object>{ 'userId' => userId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Groupe_PFE__c> findGroupById(Id groupId) {
            return Database.queryWithBinds(
                'SELECT Id, Chef_equipe__c ' +
                'FROM Groupe_PFE__c ' +
                'WHERE Id = :groupId ' +
                'LIMIT 1',
                new Map<String, Object>{ 'groupId' => groupId },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Sujet_PFE__c> findAvailableSubjects() {
            return Database.queryWithBinds(
                'SELECT Id, Name, Statut__c, Encadrant__c, ' +
                'Encadrant__r.Nom__c, Encadrant__r.Prenom__c ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Statut__c = :availableStatus ' +
                'ORDER BY Name',
                new Map<String, Object>{ 'availableStatus' => 'Disponible' },
                AccessLevel.SYSTEM_MODE
            );
        }

        public Set<Id> findAvailableSubjectIds(Set<Id> subjectIds) {
            Set<Id> availableIds = new Set<Id>();
            if (subjectIds == null || subjectIds.isEmpty()) {
                return availableIds;
            }
            List<Sujet_PFE__c> rows = Database.queryWithBinds(
                'SELECT Id ' +
                'FROM Sujet_PFE__c ' +
                'WHERE Id IN :subjectIds ' +
                'AND Statut__c = :availableStatus',
                new Map<String, Object>{
                    'subjectIds' => subjectIds,
                    'availableStatus' => 'Disponible'
                },
                AccessLevel.SYSTEM_MODE
            );
            for (Sujet_PFE__c subject : rows) {
                availableIds.add(subject.Id);
            }
            return availableIds;
        }

        public void insertPreferences(List<Preference_Sujet__c> records) {
            Database.insert(records, AccessLevel.SYSTEM_MODE);
        }
    }

    private static StudentContext getCurrentStudentContext() {
        if (
            !Schema.sObjectType.Etudiant__c.isAccessible() ||
            !Schema.sObjectType.Etudiant__c.fields.Groupe__c.isAccessible()
        ) {
            throw new AuraHandledException(
                'Vous n’avez pas la permission d’accéder aux dossiers étudiants.'
            );
        }

        PreferenceReader reader = new PreferenceReader();
        List<Etudiant__c> students = reader.findStudentByUserId(UserInfo.getUserId());

        if (students.isEmpty()) {
            throw new AuraHandledException(
                'Aucun dossier étudiant n’est associé à votre compte.'
            );
        }

        StudentContext context = new StudentContext();
        context.studentId = students[0].Id;
        context.groupId = students[0].Groupe__c;

        if (context.groupId != null) {
            List<Groupe_PFE__c> groups = reader.findGroupById(context.groupId);
            if (!groups.isEmpty()) {
                context.leaderId = groups[0].Chef_equipe__c;
            }
        }

        return context;
    }

    @AuraEnabled(cacheable=true)
    public static List<Sujet_PFE__c> getAvailableSubjects() {
        if (!Schema.sObjectType.Sujet_PFE__c.isAccessible()) {
            throw new AuraHandledException(
                'Vous n’avez pas la permission d’accéder aux sujets PFE.'
            );
        }

        List<Sujet_PFE__c> subjects = new PreferenceReader().findAvailableSubjects();
        return (List<Sujet_PFE__c>) Security.stripInaccessible(
            AccessType.READABLE,
            subjects
        ).getRecords();
    }

    @AuraEnabled(cacheable=true)
    public static List<Preference_Sujet__c> getMyPreferences() {
        if (!Schema.sObjectType.Preference_Sujet__c.isAccessible()) {
            throw new AuraHandledException(
                'Vous n’avez pas la permission d’accéder aux préférences.'
            );
        }

        StudentContext context = getCurrentStudentContext();
        List<Preference_Sujet__c> rows;

        if (context.groupId != null) {
            rows = [
                SELECT Id, Etudiant__c, Groupe__c, Sujet_PFE__c,
                       Sujet_PFE__r.Name, Sujet_PFE__r.Encadrant__r.Nom__c,
                       Sujet_PFE__r.Encadrant__r.Prenom__c, Rang__c
                FROM Preference_Sujet__c
                WHERE Groupe__c = :context.groupId
                WITH USER_MODE
                ORDER BY Rang__c
            ];
        } else {
            rows = [
                SELECT Id, Etudiant__c, Groupe__c, Sujet_PFE__c,
                       Sujet_PFE__r.Name, Sujet_PFE__r.Encadrant__r.Nom__c,
                       Sujet_PFE__r.Encadrant__r.Prenom__c, Rang__c
                FROM Preference_Sujet__c
                WHERE Etudiant__c = :context.studentId
                WITH USER_MODE
                ORDER BY Rang__c
            ];
        }

        return (List<Preference_Sujet__c>) Security.stripInaccessible(
            AccessType.READABLE,
            rows
        ).getRecords();
    }

    @AuraEnabled
    public static void savePreferences(
        List<Id> subjectIds,
        List<Integer> ranks
    ) {
        StudentContext context = getCurrentStudentContext();

        // TODO: Ajouter le contrôle de la phase de choix des préférences.
        // L'enregistrement devra être autorisé uniquement lorsque
        // le responsable département a ouvert la phase.

        Boolean groupMode = context.groupId != null;

        if (groupMode && context.leaderId != context.studentId) {
            throw new AuraHandledException(
                'Seul le chef du groupe peut modifier les préférences communes.'
            );
        }

        if (
            !Schema.sObjectType.Preference_Sujet__c.isAccessible() ||
            !Schema.sObjectType.Preference_Sujet__c.isCreateable() ||
            !Schema.sObjectType.Preference_Sujet__c.isDeletable() ||
            !Schema.sObjectType.Preference_Sujet__c.fields.Sujet_PFE__c.isCreateable() ||
            !Schema.sObjectType.Preference_Sujet__c.fields.Rang__c.isCreateable() ||
            (!groupMode && !Schema.sObjectType.Preference_Sujet__c.fields.Etudiant__c.isCreateable()) ||
            (groupMode && !Schema.sObjectType.Preference_Sujet__c.fields.Groupe__c.isCreateable())
        ) {
            throw new AuraHandledException(
                'Permissions insuffisantes pour enregistrer vos préférences.'
            );
        }

        if (subjectIds == null || ranks == null ||
            subjectIds.size() != 10 || ranks.size() != 10) {
            throw new AuraHandledException(
                'Vous devez sélectionner exactement 10 sujets.'
            );
        }

        Set<Id> uniqueSubjects = new Set<Id>(subjectIds);
        Set<Integer> uniqueRanks = new Set<Integer>(ranks);

        if (uniqueSubjects.contains(null) ||
            uniqueSubjects.size() != 10 ||
            uniqueRanks.size() != 10) {
            throw new AuraHandledException(
                'Les sujets et les rangs doivent être uniques et valides.'
            );
        }

        for (Integer rank : ranks) {
            if (rank == null || rank < 1 || rank > 10) {
                throw new AuraHandledException(
                    'Les rangs doivent être compris entre 1 et 10.'
                );
            }
        }

        Set<Id> availableSubjectIds = new PreferenceReader().findAvailableSubjectIds(uniqueSubjects);

        if (availableSubjectIds.size() != 10) {
            throw new AuraHandledException(
                'Un ou plusieurs sujets ne sont plus disponibles.'
            );
        }

        List<Preference_Sujet__c> newPreferences =
            new List<Preference_Sujet__c>();

        for (Integer i = 0; i < 10; i++) {
            Preference_Sujet__c preference =
                new Preference_Sujet__c(
                    Sujet_PFE__c = subjectIds[i],
                    Rang__c = ranks[i]
                );

            if (groupMode) {
                preference.Groupe__c = context.groupId;
            } else {
                preference.Etudiant__c = context.studentId;
            }

            newPreferences.add(preference);
        }

        List<Preference_Sujet__c> existingPreferences = groupMode
            ? [
                SELECT Id
                FROM Preference_Sujet__c
                WHERE Groupe__c = :context.groupId
                WITH USER_MODE
            ]
            : [
                SELECT Id
                FROM Preference_Sujet__c
                WHERE Etudiant__c = :context.studentId
                WITH USER_MODE
            ];

        if (!existingPreferences.isEmpty()) {
            Database.delete(existingPreferences, AccessLevel.USER_MODE);
        }

        new PreferenceReader().insertPreferences(newPreferences);
    }

    @AuraEnabled
    public static void removePreference(Id preferenceId) {
        if (preferenceId == null) {
            throw new AuraHandledException('Identifiant de préférence invalide.');
        }

        StudentContext context = getCurrentStudentContext();
        Boolean groupMode = context.groupId != null;

        if (groupMode && context.leaderId != context.studentId) {
            throw new AuraHandledException(
                'Seul le chef du groupe peut modifier les préférences communes.'
            );
        }

        if (
            !Schema.sObjectType.Preference_Sujet__c.isAccessible() ||
            !Schema.sObjectType.Preference_Sujet__c.isDeletable()
        ) {
            throw new AuraHandledException(
                'Permissions insuffisantes pour supprimer cette préférence.'
            );
        }

        List<Preference_Sujet__c> matches = groupMode
            ? [
                SELECT Id
                FROM Preference_Sujet__c
                WHERE Id = :preferenceId
                AND Groupe__c = :context.groupId
                WITH USER_MODE
                LIMIT 1
            ]
            : [
                SELECT Id
                FROM Preference_Sujet__c
                WHERE Id = :preferenceId
                AND Etudiant__c = :context.studentId
                WITH USER_MODE
                LIMIT 1
            ];

        if (matches.isEmpty()) {
            throw new AuraHandledException(
                'Préférence introuvable ou accès refusé.'
            );
        }

        Database.delete(matches, AccessLevel.USER_MODE);
    }
}