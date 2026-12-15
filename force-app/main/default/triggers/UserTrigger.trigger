trigger UserTrigger on User(after insert, after update) {
  if (Trigger.isAfter) {
    PortalProvisioningService.handleUserAfterSave(Trigger.new, Trigger.oldMap);
  }
}
