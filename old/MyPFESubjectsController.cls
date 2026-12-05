
public with sharing class MyPFESubjectsController {

    // Consulter les sujets de l'enseignant connecté
    @AuraEnabled(cacheable=true)
    public static List<Sujet_PFE__c> getMySubjects() {

        Id teacherId = getCurrentTeacherId();

        if (teacherId == null) {
            return new List<Sujet_PFE__c>();
        }

        return [
            SELECT Id,
                   Name,
                   Description__c,
                   Specialite__c,
                   Objectifs_du_sujet__c,
                   Technologies_utilisees__c,
                   Date_de_proposition__c,
                   Encadrant__c,
                   Statut__c
            FROM Sujet_PFE__c
            WHERE Encadrant__c = :teacherId
            AND (Statut__c = null OR Statut__c != 'Archivé')
            ORDER BY CreatedDate DESC
        ];
    }

    // Modifier son propre sujet
    @AuraEnabled
    public static void updateMySubject(
        Id subjectId,
        String subjectTitle,
        String description,
        String objectives,
        String technologies
    ) {

        Id teacherId = getCurrentTeacherId();

        if (teacherId == null) {
            throw new AuraHandledException(
                'Aucun enseignant associé à cet utilisateur.'
            );
        }

        if (String.isBlank(subjectTitle)) {
            throw new AuraHandledException(
                'Le titre du sujet est obligatoire.'
            );
        }

        Sujet_PFE__c subject = getOwnedSubject(subjectId, teacherId);

        subject.Name = subjectTitle;
        subject.Description__c = description;
        subject.Objectifs_du_sujet__c = objectives;
        subject.Technologies_utilisees__c = technologies;

        update subject;
    }

    // Archiver son propre sujet
    @AuraEnabled
    public static void archiveMySubject(Id subjectId) {

        Id teacherId = getCurrentTeacherId();

        if (teacherId == null) {
            throw new AuraHandledException(
                'Aucun enseignant associé à cet utilisateur.'
            );
        }

        Sujet_PFE__c subject = getOwnedSubject(subjectId, teacherId);

        subject.Statut__c = 'Archivé';

        update subject;
    }

    // Supprimer définitivement son propre sujet
    @AuraEnabled
    public static void deleteMySubject(Id subjectId) {

        Id teacherId = getCurrentTeacherId();

        if (teacherId == null) {
            throw new AuraHandledException(
                'Aucun enseignant associé à cet utilisateur.'
            );
        }

        Sujet_PFE__c subject = getOwnedSubject(subjectId, teacherId);

        delete subject;
    }

    // Vérifier que le sujet appartient à l'enseignant connecté
    private static Sujet_PFE__c getOwnedSubject(
        Id subjectId,
        Id teacherId
    ) {

        List<Sujet_PFE__c> subjects = [
            SELECT Id,
                   Name,
                   Statut__c,
                   Description__c,
                   Objectifs_du_sujet__c,
                   Technologies_utilisees__c
            FROM Sujet_PFE__c
            WHERE Id = :subjectId
            AND Encadrant__c = :teacherId
            LIMIT 1
        ];

        if (subjects.isEmpty()) {
            throw new AuraHandledException(
                'Ce sujet ne vous appartient pas ou n’existe pas.'
            );
        }

        return subjects[0];
    }

    // Identifier l'enseignant connecté
    private static Id getCurrentTeacherId() {

        Id currentUserId = UserInfo.getUserId();

        List<Enseignant__c> teachers = [
            SELECT Id
            FROM Enseignant__c
            WHERE Utilisateur_Salesforce__c = :currentUserId
            LIMIT 1
        ];

        if (teachers.isEmpty()) {
            return null;
        }

        return teachers[0].Id;
    }
}
