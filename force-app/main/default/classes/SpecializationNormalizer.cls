/**
 * Centralized normalization for Etudiant__c.Specialite__c values.
 * Maps recognized aliases, case/whitespace variants, and known spelling
 * variations to canonical specialization labels while keeping analytics codes
 * separate.
 */
public with sharing class SpecializationNormalizer {
  public static final String CANONICAL_SE = 'Software Engineer';
  public static final String CANONICAL_AI = 'Artificial Intelligence';
  public static final String CANONICAL_NET = 'Networks';
  public static final String CANONICAL_SEC = 'Security';

  public static final String CODE_SE = 'SE';
  public static final String CODE_AI = 'AI';
  public static final String CODE_NET = 'NET';
  public static final String CODE_SEC = 'SEC';

  private static final Map<String, String> ALIAS_TO_CANONICAL = new Map<String, String>{
    'software engineer' => CANONICAL_SE,
    'software engineering' => CANONICAL_SE,
    'software enginner' => CANONICAL_SE,
    'se' => CANONICAL_SE,
    'gl' => CANONICAL_SE,
    'si' => CANONICAL_SE,
    'informatique' => CANONICAL_SE,
    'artificial intelligence' => CANONICAL_AI,
    'ai' => CANONICAL_AI,
    'ia' => CANONICAL_AI,
    'networks' => CANONICAL_NET,
    'network' => CANONICAL_NET,
    'net' => CANONICAL_NET,
    'rsd' => CANONICAL_NET,
    'réseaux' => CANONICAL_NET,
    'reseaux' => CANONICAL_NET,
    'security' => CANONICAL_SEC,
    'sec' => CANONICAL_SEC,
    'sécurité' => CANONICAL_SEC,
    'securite' => CANONICAL_SEC
  };

  private static final Map<String, String> CANONICAL_TO_CODE = new Map<String, String>{
    CANONICAL_SE => CODE_SE,
    CANONICAL_AI => CODE_AI,
    CANONICAL_NET => CODE_NET,
    CANONICAL_SEC => CODE_SEC
  };

  /**
   * Returns the canonical specialization label for a recognized input,
   * or null if blank or unrecognized.
   */
  public static String normalizeLabel(String rawValue) {
    if (String.isBlank(rawValue)) {
      return null;
    }
    String key = rawValue.trim().replaceAll('\\s+', ' ').toLowerCase();
    return ALIAS_TO_CANONICAL.get(key);
  }

  /**
   * Normalizes a value for storage on Etudiant__c.Specialite__c.
   * Recognized values become canonical labels; blank becomes null;
   * unrecognized non-blank values are trimmed and preserved without guessing.
   */
  public static String normalizeForStorage(String rawValue) {
    if (String.isBlank(rawValue)) {
      return null;
    }
    String canonical = normalizeLabel(rawValue);
    return canonical != null
      ? canonical
      : rawValue.trim().replaceAll('\\s+', ' ');
  }

  /**
   * Maps any recognized specialization value or alias to its analytics code
   * (SE, AI, NET, SEC), or null if blank or unrecognized.
   */
  public static String toAnalyticsCode(String rawValue) {
    String canonical = normalizeLabel(rawValue);
    return canonical != null ? CANONICAL_TO_CODE.get(canonical) : null;
  }

  /**
   * Before-save hook for EtudiantTrigger.
   * Etudiant__c.Sp_cialit__c Lookup is the sole authoritative source of truth.
   * Legacy Etudiant__c.Specialite__c text is not read, normalized, or used to populate Sp_cialit__c.
   */
  public static void normalizeStudents(List<Etudiant__c> students) {
    // Intentionally a no-op: Sp_cialit__c Lookup is authoritative and legacy Specialite__c is ignored.
  }
}
