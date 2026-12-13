public with sharing class EtudiantController {

    @AuraEnabled(cacheable=true)
    public static List<Etudiant__c> rechercher(String motCle) {
        String cle = '%' + String.escapeSingleQuotes(motCle == null ? '' : motCle) + '%';
        return [
            SELECT Id, Name, Nom__c, Prenom__c, Matricule__c, Email__c,
                   Groupe__c, Specialite__c, Type_Etudiant__c,
                   Moyenne_3eme_Annee__c, Moyenne_4eme_Annee__c,
                   Moyenne_M1__c, Moyenne_Generale__c
            FROM Etudiant__c
            WHERE Nom__c LIKE :cle
               OR Prenom__c LIKE :cle
               OR Matricule__c LIKE :cle
               OR Name LIKE :cle
            ORDER BY Nom__c
            LIMIT 50
        ];
    }
}