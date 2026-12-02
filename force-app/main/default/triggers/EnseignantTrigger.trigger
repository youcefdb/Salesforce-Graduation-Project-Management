trigger EnseignantTrigger on Enseignant__c (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        PortalProvisioningService.syncTeacherOwnership(Trigger.new, Trigger.oldMap);
    } else if (Trigger.isAfter) {
        PortalProvisioningService.handleTeacherAfterSave(Trigger.new, Trigger.oldMap);
    }
}
