public with sharing class PortalContextController {
    public class PortalUserContextDTO {
        @AuraEnabled public String displayName;
        @AuraEnabled public String role;
        @AuraEnabled public String roleLabel;
        @AuraEnabled public String academicGrade;
        @AuraEnabled public Boolean hasTeacherRecord;

        public PortalUserContextDTO() {
            this.role = 'teacher';
            this.roleLabel = 'Teacher';
            this.hasTeacherRecord = false;
        }
    }

    /**
     * Retrieves lightweight academic context for the authenticated portal user.
     * Respects UserInfo.getUserId() and WITH USER_MODE FLS/CRUD enforcement.
     */
    @AuraEnabled(cacheable=true)
    public static PortalUserContextDTO getPortalUserContext() {
        Id currentUserId = UserInfo.getUserId();
        PortalUserContextDTO ctx = new PortalUserContextDTO();

        if (Schema.sObjectType.Enseignant__c.isAccessible()) {
            List<Enseignant__c> teachers = [
                SELECT Id, Prenom__c, Nom__c, Grade__c
                FROM Enseignant__c
                WHERE Utilisateur_Salesforce__c = :currentUserId
                WITH USER_MODE
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];

            if (!teachers.isEmpty()) {
                Enseignant__c teacher = teachers[0];
                ctx.hasTeacherRecord = true;
                ctx.academicGrade = teacher.Grade__c;
                String fullAcademicName = buildFullName(teacher.Prenom__c, teacher.Nom__c);
                if (String.isNotBlank(fullAcademicName)) {
                    ctx.displayName = fullAcademicName;
                }
            }
        }

        if (Schema.sObjectType.Responsable_c__c.isAccessible()) {
            List<Responsable_c__c> responsables = [
                SELECT Id
                FROM Responsable_c__c
                WHERE User__c = :currentUserId
                WITH USER_MODE
                LIMIT 1
            ];
            if (!responsables.isEmpty()) {
                ctx.roleLabel = ctx.hasTeacherRecord ? 'Teacher · Responsible' : 'Responsible';
            }
        }

        return ctx;
    }

    private static String buildFullName(String firstName, String lastName) {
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
