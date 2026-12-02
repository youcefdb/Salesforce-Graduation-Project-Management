trigger ResponsableTrigger on Responsable_c__c (after insert, after update) {
    if (Trigger.isAfter) {
        PortalProvisioningService.handleResponsibleAfterSave(Trigger.new, Trigger.oldMap);
    }
}
