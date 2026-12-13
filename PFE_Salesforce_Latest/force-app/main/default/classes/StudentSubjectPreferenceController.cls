public with sharing class StudentSubjectPreferenceController {

    /*
     * Retrouver l'étudiant lié à l'utilisateur Salesforce connecté.
     * Le champ utilisé est Utilisateur_Salesforce__c.
     */
    private static Id getCurrentStudentId() {

        Id currentUserId = UserInfo.getUserId();

        List<Etudiant__c> students = [
            SELECT Id
            FROM Etudiant__c
            WHERE Utilisateur_Salesforce__c = :currentUserId
            LIMIT 2
        ];

        if (students.isEmpty()) {
            throw new AuraHandledException(
                'Aucun dossier étudiant n est associé à votre compte.'
            );
        }

        if (students.size() > 1) {
            throw new AuraHandledException(
                'Plusieurs dossiers étudiants sont associés à votre compte. Contactez le responsable.'
            );
        }

        return students[0].Id;
    }


    /*
     * Afficher les sujets disponibles dans le catalogue.
     * Pour le moment, seul le statut Disponible est utilisé.
     */
    @AuraEnabled(cacheable=true)
    public static List<Sujet_PFE__c> getAvailableSubjects() {

        // Vérifier que l'utilisateur connecté possède un dossier étudiant.
        Id studentId = getCurrentStudentId();

        return [
            SELECT Id,
                   Name,
                   Description__c,
                   Specialite__c,
                   Statut__c,
                   Encadrant__c
            FROM Sujet_PFE__c
            WHERE Statut__c = 'Disponible'
            ORDER BY Name
            LIMIT 500
        ];
    }


    /*
     * Consulter les préférences de l'étudiant connecté.
     */
    @AuraEnabled(cacheable=true)
    public static List<Preference_Sujet__c> getMyPreferences() {

        Id studentId = getCurrentStudentId();

        return [
            SELECT Id,
                   Name,
                   Etudiant__c,
                   Sujet_PFE__c,
                   Rang__c,
                   Sujet_PFE__r.Name,
                   Sujet_PFE__r.Description__c,
                   Sujet_PFE__r.Specialite__c
            FROM Preference_Sujet__c
            WHERE Etudiant__c = :studentId
            ORDER BY Rang__c ASC
        ];
    }


    /*
     * Enregistrer ou modifier les 10 préférences.
     *
     * subjectIds et ranks doivent avoir le même ordre :
     * subjectIds[0] correspond à ranks[0], etc.
     */
    @AuraEnabled
    public static List<Preference_Sujet__c> savePreferences(
        List<Id> subjectIds,
        List<Integer> ranks
    ) {

        // TODO DATE LIMITE DE PHASE :
        // Lorsque l'objet Phase sera prêt, récupérer la phase concernée
        // et sa date de fin ici.
        // Si System.now() dépasse la date de fin, bloquer l'enregistrement.
        // Cette vérification doit être faite AVANT toute suppression
        // ou modification des préférences existantes.

        if (subjectIds == null || ranks == null ||
            subjectIds.size() != 10 || ranks.size() != 10) {

            throw new AuraHandledException(
                'Vous devez sélectionner exactement 10 sujets et définir leurs rangs.'
            );
        }

        Id studentId = getCurrentStudentId();

        // Verrouiller le dossier étudiant pour éviter deux enregistrements
        // simultanés des préférences du même étudiant.
        Etudiant__c lockedStudent = [
            SELECT Id
            FROM Etudiant__c
            WHERE Id = :studentId
            FOR UPDATE
        ];

        Set<Id> uniqueSubjectIds = new Set<Id>();
        Set<Integer> uniqueRanks = new Set<Integer>();

        for (Integer i = 0; i < 10; i++) {

            if (subjectIds[i] == null) {
                throw new AuraHandledException(
                    'Un sujet sélectionné est invalide.'
                );
            }

            if (ranks[i] == null || ranks[i] < 1 || ranks[i] > 10) {
                throw new AuraHandledException(
                    'Les rangs doivent être compris entre 1 et 10.'
                );
            }

            if (uniqueSubjectIds.contains(subjectIds[i])) {
                throw new AuraHandledException(
                    'Vous ne pouvez pas sélectionner deux fois le même sujet.'
                );
            }

            if (uniqueRanks.contains(ranks[i])) {
                throw new AuraHandledException(
                    'Chaque sujet doit avoir un rang différent.'
                );
            }

            uniqueSubjectIds.add(subjectIds[i]);
            uniqueRanks.add(ranks[i]);
        }

        // Vérifier que les 10 sujets existent toujours et sont disponibles.
        List<Sujet_PFE__c> availableSubjects = [
            SELECT Id
            FROM Sujet_PFE__c
            WHERE Id IN :uniqueSubjectIds
            AND Statut__c = 'Disponible'
        ];

        if (availableSubjects.size() != 10) {
            throw new AuraHandledException(
                'Certains sujets ne sont plus disponibles. Actualisez le catalogue.'
            );
        }

        // Récupérer les anciennes préférences de cet étudiant uniquement.
        List<Preference_Sujet__c> oldPreferences = [
            SELECT Id
            FROM Preference_Sujet__c
            WHERE Etudiant__c = :studentId
        ];

        // Construire les nouvelles préférences.
        List<Preference_Sujet__c> newPreferences =
            new List<Preference_Sujet__c>();

        for (Integer i = 0; i < 10; i++) {

            newPreferences.add(
                new Preference_Sujet__c(
                    Etudiant__c = studentId,
                    Sujet_PFE__c = subjectIds[i],
                    Rang__c = ranks[i]
                )
            );
        }

        /*
         * Remplacer les anciennes préférences.
         * Si une opération échoue, la transaction Salesforce est annulée.
         */
        if (!oldPreferences.isEmpty()) {
            delete oldPreferences;
        }

        insert newPreferences;

        return getMyPreferences();
    }
}