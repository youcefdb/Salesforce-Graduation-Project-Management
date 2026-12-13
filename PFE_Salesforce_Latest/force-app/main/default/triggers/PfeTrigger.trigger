trigger PfeTrigger on PFE__c (before insert, before update) {
    PropositionWorkflowService.validatePfeSubjectLinks(Trigger.new, Trigger.oldMap);
}