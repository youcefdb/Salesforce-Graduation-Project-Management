trigger EtudiantTrigger on Etudiant__c (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        SpecializationNormalizer.normalizeStudents(Trigger.new);
        PortalProvisioningService.syncStudentOwnership(Trigger.new, Trigger.oldMap);
    } else if (Trigger.isAfter) {
        PortalProvisioningService.handleStudentAfterSave(Trigger.new, Trigger.oldMap);
    }
}