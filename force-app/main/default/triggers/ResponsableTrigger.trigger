trigger ResponsableTrigger on Responsable_c__c (after insert, after update, after delete) {
    if (Trigger.isAfter) {
        PortalProvisioningService.handleResponsibleAfterSave(Trigger.new, Trigger.oldMap);
    }
}
