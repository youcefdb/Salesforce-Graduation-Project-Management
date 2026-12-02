public with sharing class PortalNotificationController {
    private static final Integer NOTIFICATION_LIMIT = 100;

    public class NotificationDTO {
        @AuraEnabled public Id id;
        @AuraEnabled public String title;
        @AuraEnabled public String message;
        @AuraEnabled public Datetime notificationDate;
        @AuraEnabled public Boolean isRead;
        @AuraEnabled public String notificationType;
        @AuraEnabled public String linkedRecordId;
    }

    public class NotificationsResultDTO {
        @AuraEnabled public List<NotificationDTO> notifications;
        @AuraEnabled public Integer unreadCount;

        public NotificationsResultDTO() {
            this.notifications = new List<NotificationDTO>();
            this.unreadCount = 0;
        }
    }

    private without sharing class NotificationReader {
        public List<Notification__c> findByUser(Id userId) {
            return Database.queryWithBinds(
                'SELECT Id, Name, Titre__c, Message__c, Date_Notification__c, Lu__c, Type_Notification__c, Lien_Record__c ' +
                'FROM Notification__c ' +
                'WHERE Destinataire__c = :userId ' +
                'ORDER BY Date_Notification__c DESC NULLS LAST, CreatedDate DESC ' +
                'LIMIT :rowLimit',
                new Map<String, Object>{ 'userId' => userId, 'rowLimit' => NOTIFICATION_LIMIT },
                AccessLevel.SYSTEM_MODE
            );
        }

        public List<Notification__c> findUnreadByUser(Id userId) {
            return [
                SELECT Id, Lu__c
                FROM Notification__c
                WHERE Destinataire__c = :userId AND Lu__c = false
                LIMIT :NOTIFICATION_LIMIT
            ];
        }

        public List<Notification__c> findOneForUser(Id notificationId, Id userId) {
            return [
                SELECT Id, Lu__c
                FROM Notification__c
                WHERE Id = :notificationId AND Destinataire__c = :userId
                LIMIT 1
            ];
        }

        public void saveUpdates(List<Notification__c> records) {
            update records;
        }
    }

    @AuraEnabled(cacheable=true)
    public static NotificationsResultDTO getMyNotifications() {
        if (!Schema.sObjectType.Notification__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to read Notifications.');
        }

        Id currentUserId = UserInfo.getUserId();
        NotificationsResultDTO result = new NotificationsResultDTO();
        List<Notification__c> raw = new NotificationReader().findByUser(currentUserId);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.READABLE, raw);

        for (Notification__c n : (List<Notification__c>) dec.getRecords()) {
            NotificationDTO item = new NotificationDTO();
            item.id = n.Id;
            item.title = (n.isSet('Titre__c') && String.isNotBlank(n.Titre__c)) ? n.Titre__c : n.Name;
            item.message = n.isSet('Message__c') ? n.Message__c : null;
            item.notificationDate = n.isSet('Date_Notification__c') ? n.Date_Notification__c : null;
            item.isRead = n.isSet('Lu__c') && n.Lu__c == true;
            item.notificationType = n.isSet('Type_Notification__c') ? n.Type_Notification__c : null;
            item.linkedRecordId = n.isSet('Lien_Record__c') ? n.Lien_Record__c : null;
            if (!item.isRead) {
                result.unreadCount++;
            }
            result.notifications.add(item);
        }

        return result;
    }

    @AuraEnabled
    public static void markAsRead(Id notificationId) {
        if (notificationId == null) {
            return;
        }
        if (!Schema.sObjectType.Notification__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to update Notifications.');
        }

        NotificationReader reader = new NotificationReader();
        List<Notification__c> rows = reader.findOneForUser(notificationId, UserInfo.getUserId());
        if (!rows.isEmpty() && rows[0].Lu__c != true) {
            rows[0].Lu__c = true;
            reader.saveUpdates(rows);
        }
    }

    @AuraEnabled
    public static void markAllAsRead() {
        if (!Schema.sObjectType.Notification__c.isUpdateable()) {
            throw new AuraHandledException('You do not have permission to update Notifications.');
        }

        NotificationReader reader = new NotificationReader();
        List<Notification__c> rows = reader.findUnreadByUser(UserInfo.getUserId());
        for (Notification__c n : rows) {
            n.Lu__c = true;
        }
        if (!rows.isEmpty()) {
            reader.saveUpdates(rows);
        }
    }
}
