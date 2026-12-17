@IsTest
private class SpecializationNormalizerTest {
  @IsTest
  static void testCanonicalAliasesCaseWhitespaceUnknownAndNull() {
    // Software Engineer variations
    for (
      String v : new List<String>{
        'Software Engineer',
        'Software Engineering',
        'Software Enginner',
        '  software   enginner  ',
        'SE',
        'gl',
        'SI',
        'Informatique'
      }
    ) {
      System.assertEquals(
        'Software Engineer',
        SpecializationNormalizer.normalizeLabel(v),
        'Expected Software Engineer for: ' + v
      );
      System.assertEquals(
        'SE',
        SpecializationNormalizer.toAnalyticsCode(v),
        'Expected SE for: ' + v
      );
    }

    // Artificial Intelligence variations
    for (
      String v : new List<String>{
        'Artificial Intelligence',
        '  ARTIFICIAL   intelligence ',
        'AI',
        'ia'
      }
    ) {
      System.assertEquals(
        'Artificial Intelligence',
        SpecializationNormalizer.normalizeLabel(v)
      );
      System.assertEquals('AI', SpecializationNormalizer.toAnalyticsCode(v));
    }

    // Networks variations
    for (
      String v : new List<String>{
        'Networks',
        'network',
        '  NET ',
        'RSD',
        'Réseaux',
        'reseaux'
      }
    ) {
      System.assertEquals(
        'Networks',
        SpecializationNormalizer.normalizeLabel(v)
      );
      System.assertEquals('NET', SpecializationNormalizer.toAnalyticsCode(v));
    }

    // Security variations
    for (
      String v : new List<String>{
        'Security',
        ' sec ',
        'Sécurité',
        'securite'
      }
    ) {
      System.assertEquals(
        'Security',
        SpecializationNormalizer.normalizeLabel(v)
      );
      System.assertEquals('SEC', SpecializationNormalizer.toAnalyticsCode(v));
    }

    // Unknown and NULL/blank values
    System.assertEquals(
      null,
      SpecializationNormalizer.normalizeLabel('Quantum Computing')
    );
    System.assertEquals(
      null,
      SpecializationNormalizer.toAnalyticsCode('Quantum Computing')
    );
    System.assertEquals(
      'Quantum Computing',
      SpecializationNormalizer.normalizeForStorage('  Quantum   Computing ')
    );
    System.assertEquals(null, SpecializationNormalizer.normalizeLabel(null));
    System.assertEquals(null, SpecializationNormalizer.normalizeLabel('   '));
    System.assertEquals(
      null,
      SpecializationNormalizer.normalizeForStorage('   ')
    );
    System.assertEquals(null, SpecializationNormalizer.toAnalyticsCode(null));
  }

  @IsTest
  static void testEtudiantTriggerNormalizesOnInsertAndUpdate() {
    List<Etudiant__c> students = new List<Etudiant__c>{
      new Etudiant__c(
        Prenom__c = 'T1',
        Nom__c = 'SE',
        Email__c = 't1se@univ.edu',
        Matricule__c = 'NORM-1',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 13,
        Specialite__c = '  software   enginner '
      ),
      new Etudiant__c(
        Prenom__c = 'T2',
        Nom__c = 'SEC',
        Email__c = 't2sec@univ.edu',
        Matricule__c = 'NORM-2',
        Type_Etudiant__c = 'Master',
        Moyenne_M1__c = 14,
        Specialite__c = 'sécurité'
      ),
      new Etudiant__c(
        Prenom__c = 'T3',
        Nom__c = 'UNK',
        Email__c = 't3unk@univ.edu',
        Matricule__c = 'NORM-3',
        Type_Etudiant__c = 'Ingenieur',
        Moyenne_3eme_Annee__c = 14,
        Moyenne_4eme_Annee__c = 14,
        Specialite__c = '  Unknown Track  '
      ),
      new Etudiant__c(
        Prenom__c = 'T4',
        Nom__c = 'NUL',
        Email__c = 't4nul@univ.edu',
        Matricule__c = 'NORM-4',
        Type_Etudiant__c = 'Ingenieur',
        Moyenne_3eme_Annee__c = 14,
        Moyenne_4eme_Annee__c = 14,
        Specialite__c = null
      )
    };
    insert students;

    Map<Id, Etudiant__c> insertedById = new Map<Id, Etudiant__c>(
      [
        SELECT Id, Specialite__c
        FROM Etudiant__c
        WHERE Id IN :students
      ]
    );

    System.assertEquals(
      'Software Engineer',
      insertedById.get(students[0].Id).Specialite__c
    );
    System.assertEquals(
      'Security',
      insertedById.get(students[1].Id).Specialite__c
    );
    System.assertEquals(
      'Unknown Track',
      insertedById.get(students[2].Id).Specialite__c
    );
    System.assertEquals(null, insertedById.get(students[3].Id).Specialite__c);

    // Update with another alias/whitespace variant
    students[2].Specialite__c = '  ia ';
    students[3].Specialite__c = 'rsd';
    update new List<Etudiant__c>{ students[2], students[3] };

    Map<Id, Etudiant__c> updatedById = new Map<Id, Etudiant__c>(
      [
        SELECT Id, Specialite__c
        FROM Etudiant__c
        WHERE Id IN :new List<Id>{ students[2].Id, students[3].Id }
      ]
    );
    System.assertEquals(
      'Artificial Intelligence',
      updatedById.get(students[2].Id).Specialite__c
    );
    System.assertEquals('Networks', updatedById.get(students[3].Id).Specialite__c);
  }

  @IsTest
  static void testLookupIsAuthoritativeAndNoDuplicatesCreated() {
    Sp_cialit__c seSpec = new Sp_cialit__c(Name = 'Software Engineer');
    Sp_cialit__c netSpec = new Sp_cialit__c(Name = 'Networks');
    insert new List<Sp_cialit__c>{ seSpec, netSpec };

    Etudiant__c conflicting = new Etudiant__c(
      Prenom__c = 'L1',
      Nom__c = 'Conflict',
      Email__c = 'l1c@univ.edu',
      Matricule__c = 'NORM-LK-1',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 14,
      Sp_cialit__c = seSpec.Id,
      Specialite__c = 'Networks'
    );
    Etudiant__c aliasLookup = new Etudiant__c(
      Prenom__c = 'L2',
      Nom__c = 'Alias',
      Email__c = 'l2a@univ.edu',
      Matricule__c = 'NORM-LK-2',
      Type_Etudiant__c = 'Master',
      Moyenne_M1__c = 15,
      Sp_cialit__c = null,
      Specialite__c = '  rsd  '
    );
    Etudiant__c unknownLookup = new Etudiant__c(
      Prenom__c = 'L3',
      Nom__c = 'Unknown',
      Email__c = 'l3u@univ.edu',
      Matricule__c = 'NORM-LK-3',
      Type_Etudiant__c = 'Ingenieur',
      Moyenne_3eme_Annee__c = 14,
      Moyenne_4eme_Annee__c = 14,
      Sp_cialit__c = null,
      Specialite__c = 'Quantum Computing'
    );
    insert new List<Etudiant__c>{ conflicting, aliasLookup, unknownLookup };

    Map<Id, Etudiant__c> saved = new Map<Id, Etudiant__c>(
      [
        SELECT Id, Sp_cialit__c, Specialite__c
        FROM Etudiant__c
        WHERE Id IN :new List<Id>{
          conflicting.Id,
          aliasLookup.Id,
          unknownLookup.Id
        }
      ]
    );
    System.assertEquals(
      seSpec.Id,
      saved.get(conflicting.Id).Sp_cialit__c,
      'Valid Lookup must never be overwritten by conflicting Text field.'
    );
    System.assertEquals(
      netSpec.Id,
      saved.get(aliasLookup.Id).Sp_cialit__c,
      'Known alias should resolve to existing canonical Sp_cialit__c record.'
    );
    System.assertEquals(
      null,
      saved.get(unknownLookup.Id).Sp_cialit__c,
      'Unknown specialization must not assign or create a Lookup record.'
    );
    System.assertEquals(2, [SELECT COUNT() FROM Sp_cialit__c]);
  }
}