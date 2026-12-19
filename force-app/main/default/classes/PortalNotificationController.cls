public with sharing class PortalNotificationController {
  private static final Integer NOTIFICATION_LIMIT = 100;
  private static final Integer DEFAULT_RECENT_LIMIT = 5;
  private static final Integer MAX_RECENT_LIMIT = 10;
  private static final String CONNECT_NOTIFICATIONS_PATH = '/services/data/v68.0/connect/notifications';
  @TestVisible
  private static Boolean allowConnectCalloutInTests = false;

  public class NotificationDTO {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String title;
    @AuraEnabled
    public String message;
    @AuraEnabled
    public Datetime notificationDate;
    @AuraEnabled
    public Boolean isRead;
    @AuraEnabled
    public String notificationType;
    @AuraEnabled
    public String linkedRecordId;
    @AuraEnabled
    public String source;
  }

  public class NotificationsResultDTO {
    @AuraEnabled
    public List<NotificationDTO> notifications;
    @AuraEnabled
    public Integer unreadCount;

    public NotificationsResultDTO() {
      this.notifications = new List<NotificationDTO>();
      this.unreadCount = 0;
    }
  }

  private without sharing class NotificationReader {
    public List<Notification__c> findByUser(Id userId) {
      return findRecentByUser(userId, NOTIFICATION_LIMIT);
    }

    public List<Notification__c> findRecentByUser(Id userId, Integer rowLimit) {
      return Database.queryWithBinds(
        'SELECT Id, Name, Titre__c, Message__c, Date_Notification__c, Lu__c, Type_Notification__c, Lien_Record__c ' +
          'FROM Notification__c ' +
          'WHERE Destinataire__c = :userId ' +
          'ORDER BY Date_Notification__c DESC NULLS LAST, CreatedDate DESC ' +
          'LIMIT :rowLimit',
        new Map<String, Object>{ 'userId' => userId, 'rowLimit' => rowLimit },
        AccessLevel.SYSTEM_MODE
      );
    }

    public List<Notification__c> findUnreadByUser(Id userId) {
      return [
        SELECT Id, Lu__c
        FROM Notification__c
        WHERE Destinataire__c = :userId AND Lu__c = FALSE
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

    public Integer countUnreadByUser(Id userId) {
      return Database.countQueryWithBinds(
        'SELECT COUNT() FROM Notification__c WHERE Destinataire__c = :userId AND Lu__c = false',
        new Map<String, Object>{ 'userId' => userId },
        AccessLevel.SYSTEM_MODE
      );
    }
  }

  @AuraEnabled(cacheable=true)
  public static NotificationsResultDTO getMyNotifications() {
    Id currentUserId = UserInfo.getUserId();
    NotificationsResultDTO result = new NotificationsResultDTO();

    // 1. Official Salesforce Custom Notifications via Connect REST API
    List<NotificationDTO> connectItems = fetchConnectNotifications();
    for (NotificationDTO item : connectItems) {
      if (!item.isRead) {
        result.unreadCount++;
      }
      result.notifications.add(item);
    }

    // 2. Existing custom Notification__c records (if accessible)
    if (Schema.sObjectType.Notification__c.isAccessible()) {
      List<Notification__c> raw = new NotificationReader()
        .findByUser(currentUserId);
      SObjectAccessDecision dec = Security.stripInaccessible(
        AccessType.READABLE,
        raw
      );

      for (Notification__c n : (List<Notification__c>) dec.getRecords()) {
        NotificationDTO item = mapCustomNotification(n);
        if (!item.isRead) {
          result.unreadCount++;
        }
        result.notifications.add(item);
      }
    }

    return result;
  }

  @AuraEnabled(cacheable=true)
  public static List<NotificationDTO> getRecentNotifications(
    Integer limitSize
  ) {
    List<NotificationDTO> results = new List<NotificationDTO>();
    if (!Schema.sObjectType.Notification__c.isAccessible()) {
      return results;
    }
    Integer safeLimit = (limitSize == null ||
      limitSize <= 0)
      ? DEFAULT_RECENT_LIMIT
      : Math.min(limitSize, MAX_RECENT_LIMIT);
    List<Notification__c> raw = new NotificationReader()
      .findRecentByUser(UserInfo.getUserId(), safeLimit);
    SObjectAccessDecision dec = Security.stripInaccessible(
      AccessType.READABLE,
      raw
    );
    for (Notification__c n : (List<Notification__c>) dec.getRecords()) {
      results.add(mapCustomNotification(n));
    }
    return results;
  }

  private static NotificationDTO mapCustomNotification(Notification__c n) {
    NotificationDTO item = new NotificationDTO();
    item.id = n.Id;
    item.title = (n.isSet('Titre__c') && String.isNotBlank(n.Titre__c))
      ? n.Titre__c
      : n.Name;
    item.message = n.isSet('Message__c') ? n.Message__c : null;
    item.notificationDate = n.isSet('Date_Notification__c')
      ? n.Date_Notification__c
      : null;
    item.isRead = n.isSet('Lu__c') && n.Lu__c == true;
    item.notificationType = n.isSet('Type_Notification__c')
      ? n.Type_Notification__c
      : null;
    item.linkedRecordId = n.isSet('Lien_Record__c') ? n.Lien_Record__c : null;
    item.source = 'custom_object';
    return item;
  }

  @AuraEnabled(cacheable=true)
  public static Integer getUnreadNotificationCount() {
    if (!Schema.sObjectType.Notification__c.isAccessible()) {
      return 0;
    }
    return new NotificationReader().countUnreadByUser(UserInfo.getUserId());
  }

  @AuraEnabled
  public static void markAsRead(String notificationId) {
    if (String.isBlank(notificationId)) {
      return;
    }
    // Check if it's a Notification__c 15/18-char Salesforce Id vs Connect Notification ID
    String notifPrefix = Schema.sObjectType.Notification__c.getKeyPrefix();
    if (
      notifPrefix != null &&
      notificationId.startsWith(notifPrefix) &&
      notificationId.length() >= 15
    ) {
      if (!Schema.sObjectType.Notification__c.isUpdateable()) {
        throw new AuraHandledException(
          'You do not have permission to update Notifications.'
        );
      }
      NotificationReader reader = new NotificationReader();
      List<Notification__c> rows = reader.findOneForUser(
        (Id) notificationId,
        UserInfo.getUserId()
      );
      if (!rows.isEmpty() && rows[0].Lu__c != true) {
        rows[0].Lu__c = true;
        reader.saveUpdates(rows);
      }
      return;
    }

    patchConnectNotifications(notificationId, true, null);
  }

  @AuraEnabled
  public static void markAllAsRead() {
    patchConnectNotifications(
      null,
      true,
      System.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'')
    );

    if (Schema.sObjectType.Notification__c.isUpdateable()) {
      NotificationReader reader = new NotificationReader();
      List<Notification__c> rows = reader.findUnreadByUser(
        UserInfo.getUserId()
      );
      for (Notification__c n : rows) {
        n.Lu__c = true;
      }
      if (!rows.isEmpty()) {
        reader.saveUpdates(rows);
      }
    }
  }

  private static String resolveConnectAuthToken() {
    if (Test.isRunningTest()) {
      return allowConnectCalloutInTests ? 'test-session-token' : null;
    }
    String sessionId = UserInfo.getSessionId();
    return String.isBlank(sessionId) ? null : sessionId;
  }

  private static List<NotificationDTO> fetchConnectNotifications() {
    List<NotificationDTO> items = new List<NotificationDTO>();
    String authToken = resolveConnectAuthToken();
    if (String.isBlank(authToken)) {
      return items;
    }
    try {
      HttpRequest req = new HttpRequest();
      req.setEndpoint(
        URL.getOrgDomainUrl().toExternalForm() +
          CONNECT_NOTIFICATIONS_PATH +
          '?size=' +
          NOTIFICATION_LIMIT
      );
      req.setMethod('GET');
      req.setHeader('Authorization', 'Bearer ' + authToken);
      HttpResponse res = new Http().send(req);

      System.debug(LoggingLevel.ERROR, '=== NOTIFICATION API DIAGNOSTICS ===');

      System.debug(LoggingLevel.ERROR, 'Current User: ' + UserInfo.getUserId());

      System.debug(LoggingLevel.ERROR, 'User Type: ' + UserInfo.getUserType());

      System.debug(
        LoggingLevel.ERROR,
        'Session Available: ' +
        String.valueOf(!String.isBlank(UserInfo.getSessionId()))
      );

      System.debug(LoggingLevel.ERROR, 'HTTP Status: ' + res.getStatusCode());

      System.debug(LoggingLevel.ERROR, 'HTTP Body: ' + res.getBody());

      System.debug(LoggingLevel.ERROR, '====================================');

      if (res.getStatusCode() != 200 || String.isBlank(res.getBody())) {
        return items;
      }
      Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(
        res.getBody()
      );
      List<Object> rawList = (List<Object>) payload.get('notifications');
      if (rawList == null) {
        return items;
      }
      for (Object obj : rawList) {
        Map<String, Object> nMap = (Map<String, Object>) obj;
        NotificationDTO dto = new NotificationDTO();
        dto.id = (String) nMap.get('id');
        dto.title = (String) nMap.get('messageTitle');
        if (String.isBlank(dto.title)) {
          dto.title = (String) nMap.get('type');
        }
        dto.message = (String) nMap.get('messageBody');
        String lastMod = (String) nMap.get('lastModified');
        if (String.isNotBlank(lastMod)) {
          dto.notificationDate = (Datetime) JSON.deserialize(
            '"' + lastMod + '"',
            Datetime.class
          );
        }
        dto.isRead = nMap.get('read') == true;
        dto.notificationType = (String) nMap.get('type');
        dto.linkedRecordId = (String) nMap.get('target');
        dto.source = 'salesforce_connect';
        items.add(dto);
      }
    } catch (Exception ex) {
      System.debug(
        LoggingLevel.INFO,
        'Connect notifications fetch skipped: ' + ex.getMessage()
      );
      System.debug(
        LoggingLevel.ERROR,
        'Notification API Exception: ' + ex.getMessage()
      );

      System.debug(LoggingLevel.ERROR, ex.getStackTraceString());
    }
    return items;
  }

  private static void patchConnectNotifications(
    String notificationIds,
    Boolean isRead,
    String beforeIso
  ) {
    String authToken = resolveConnectAuthToken();
    if (String.isBlank(authToken)) {
      return;
    }
    try {
      HttpRequest req = new HttpRequest();
      req.setEndpoint(
        URL.getOrgDomainUrl().toExternalForm() + CONNECT_NOTIFICATIONS_PATH
      );
      req.setMethod('PATCH');
      req.setHeader('Authorization', 'Bearer ' + authToken);
      req.setHeader('Content-Type', 'application/json');
      Map<String, Object> body = new Map<String, Object>{ 'read' => isRead };
      if (String.isNotBlank(notificationIds)) {
        body.put('notificationIds', notificationIds);
      }
      if (String.isNotBlank(beforeIso)) {
        body.put('before', beforeIso);
      }
      req.setBody(JSON.serialize(body));
      new Http().send(req);
    } catch (Exception ex) {
      System.debug(
        LoggingLevel.INFO,
        'Connect notifications patch skipped: ' + ex.getMessage()
      );
    }
  }
}
