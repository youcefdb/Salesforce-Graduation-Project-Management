trigger PropositionSujetTrigger on proposition_sujet__c (before update) {
    PropositionWorkflowService.enforceWorkflowOnlyDecisionUpdates(Trigger.new, Trigger.oldMap);
}