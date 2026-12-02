@IsTest
private class PortalNotificationControllerTest {
    @IsTest
    static void testGetAndMarkNotifications() {
        Notification__c n1 = new Notification__c(
            Destinataire__c = UserInfo.getUserId(),
            Titre__c = 'Test Notification',
            Message__c = 'Proposal approved.',
            Date_Notification__c = System.now(),
            Lu__c = false
        );
        insert n1;

        Test.startTest();
        PortalNotificationController.NotificationsResultDTO res = PortalNotificationController.getMyNotifications();
        System.assertEquals(1, res.notifications.size());
        System.assertEquals(1, res.unreadCount);

        PortalNotificationController.markAsRead(n1.Id);
        PortalNotificationController.markAllAsRead();
        Test.stopTest();

        Notification__c updated = [SELECT Lu__c FROM Notification__c WHERE Id = :n1.Id];
        System.assertEquals(true, updated.Lu__c);
    }
}
