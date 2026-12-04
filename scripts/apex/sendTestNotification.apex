Id studentUserId = '005g700000HUPaIAAX';

Notification__c notification = new Notification__c(
    Destinataire__c = studentUserId,
    Titre__c = 'Test Notification',
    Message__c = 'Testing PFE Portal Notifications.',
    Date_Notification__c = System.now(),
    Lu__c = false
);

insert notification;

System.debug('Notification record created: ' + notification.Id);