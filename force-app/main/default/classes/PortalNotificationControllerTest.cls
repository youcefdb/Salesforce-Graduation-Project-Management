@IsTest
private class PortalNotificationControllerTest {
  private class ConnectNotificationsMock implements HttpCalloutMock {
    private Integer getStatusCode;
    private String getBody;
    private Integer patchStatusCode;

    ConnectNotificationsMock(
      Integer getStatusCode,
      String getBody,
      Integer patchStatusCode
    ) {
      this.getStatusCode = getStatusCode;
      this.getBody = getBody;
      this.patchStatusCode = patchStatusCode;
    }

    public HttpResponse respond(HttpRequest req) {
      HttpResponse res = new HttpResponse();
      if (req.getMethod() == 'GET') {
        res.setStatusCode(this.getStatusCode);
        res.setBody(this.getBody);
      } else {
        res.setStatusCode(this.patchStatusCode);
        res.setBody('{}');
      }
      return res;
    }
  }

  @IsTest
  static void testGetAndMarkNotifications() {
    Notification__c n1 = new Notification__c(
      Destinataire__c = UserInfo.getUserId(),
      Titre__c = 'Test Notification 1',
      Message__c = 'Proposal approved.',
      Date_Notification__c = System.now(),
      Lu__c = false
    );
    Notification__c n2 = new Notification__c(
      Destinataire__c = UserInfo.getUserId(),
      Titre__c = 'Test Notification 2',
      Message__c = 'Second unread notification.',
      Date_Notification__c = System.now(),
      Lu__c = false
    );
    Notification__c n3 = new Notification__c(
      Destinataire__c = UserInfo.getUserId(),
      Titre__c = 'Test Notification 3',
      Message__c = 'Third unread notification.',
      Date_Notification__c = System.now(),
      Lu__c = false
    );
    insert new List<Notification__c>{ n1, n2, n3 };

    Test.startTest();
    System.assertEquals(
      3,
      PortalNotificationController.getUnreadNotificationCount()
    );

    PortalNotificationController.NotificationsResultDTO res = PortalNotificationController.getMyNotifications();
    System.assertEquals(3, res.notifications.size());
    System.assertEquals(3, res.unreadCount);

    PortalNotificationController.markAsRead('');
    PortalNotificationController.markAsRead(n1.Id);
    System.assertEquals(
      2,
      PortalNotificationController.getUnreadNotificationCount()
    );

    PortalNotificationController.markAllAsRead();
    System.assertEquals(
      0,
      PortalNotificationController.getUnreadNotificationCount()
    );
    Test.stopTest();

    Map<Id, Notification__c> updatedMap = new Map<Id, Notification__c>(
      [
        SELECT Id, Lu__c
        FROM Notification__c
        WHERE Id IN :new List<Id>{ n1.Id, n2.Id, n3.Id }
      ]
    );
    System.assertEquals(true, updatedMap.get(n1.Id).Lu__c);
    System.assertEquals(true, updatedMap.get(n2.Id).Lu__c);
    System.assertEquals(true, updatedMap.get(n3.Id).Lu__c);
  }

  @IsTest
  static void testGetUnreadNotificationCount_IsolatesPerUser() {
    Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
    User otherUser = new User(
      Alias = 'othnot',
      Email = 'othnot@test.edu',
      EmailEncodingKey = 'UTF-8',
      LastName = 'OtherNotif',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Africa/Casablanca',
      UserName = 'othnot' + System.currentTimeMillis() + '@test.edu'
    );
    insert otherUser;

    PermissionSet studentPs = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'PFE_Student_Access'
      LIMIT 1
    ];
    insert new PermissionSetAssignment(
      AssigneeId = otherUser.Id,
      PermissionSetId = studentPs.Id
    );

    insert new List<Notification__c>{
      new Notification__c(
        Destinataire__c = UserInfo.getUserId(),
        Titre__c = 'Mine 1',
        Lu__c = false
      ),
      new Notification__c(
        Destinataire__c = UserInfo.getUserId(),
        Titre__c = 'Mine 2',
        Lu__c = false
      ),
      new Notification__c(
        Destinataire__c = otherUser.Id,
        Titre__c = 'Other 1',
        Lu__c = false
      )
    };

    System.assertEquals(
      2,
      PortalNotificationController.getUnreadNotificationCount()
    );
    System.runAs(otherUser) {
      System.assertEquals(
        true,
        Schema.sObjectType.Notification__c.isAccessible(),
        'Assigned PFE_Student_Access user must have Notification__c Read access.'
      );
      System.assertEquals(
        1,
        PortalNotificationController.getUnreadNotificationCount()
      );
    }
  }

  @IsTest
  static void testConnectNotificationsWithMock() {
    String payload = JSON.serialize(
      new Map<String, Object>{
        'notifications' => new List<Object>{
          new Map<String, Object>{
            'id' => 'connect-notif-1',
            'messageTitle' => 'Connect Title',
            'messageBody' => 'Connect Body',
            'lastModified' => '2026-12-16T10:00:00.000Z',
            'read' => false,
            'type' => 'Sujet',
            'target' => '/plateformePfe/student-proposals'
          },
          new Map<String, Object>{
            'id' => 'connect-notif-2',
            'messageTitle' => '',
            'messageBody' => 'Read Body',
            'read' => true,
            'type' => 'General',
            'target' => null
          }
        }
      }
    );

    Test.setMock(
      HttpCalloutMock.class,
      new ConnectNotificationsMock(200, payload, 200)
    );
    PortalNotificationController.allowConnectCalloutInTests = true;
    try {
      Test.startTest();
      PortalNotificationController.NotificationsResultDTO res = PortalNotificationController.getMyNotifications();
      System.assertEquals(2, res.notifications.size());
      System.assertEquals(1, res.unreadCount);
      System.assertEquals('Connect Title', res.notifications[0].title);
      System.assertEquals('General', res.notifications[1].title);

      PortalNotificationController.markAsRead('connect-notif-1');
      PortalNotificationController.markAllAsRead();

      // Error status handling (non-200 GET)
      Test.setMock(
        HttpCalloutMock.class,
        new ConnectNotificationsMock(500, '', 500)
      );
      PortalNotificationController.NotificationsResultDTO errRes = PortalNotificationController.getMyNotifications();
      System.assertEquals(0, errRes.notifications.size());
      Test.stopTest();
    } finally {
      PortalNotificationController.allowConnectCalloutInTests = false;
    }
  }

  @IsTest
  static void testGetRecentNotifications_SortingLimitsAndRoleIsolation() {
    Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
    Long ts = System.currentTimeMillis();
    User studentUser = new User(
      Alias = 'rnstu',
      Email = 'rnstu@test.edu',
      EmailEncodingKey = 'UTF-8',
      LastName = 'RecentStu',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Africa/Casablanca',
      UserName = 'rnstu' + ts + '@test.edu'
    );
    User teacherUser = new User(
      Alias = 'rntch',
      Email = 'rntch@test.edu',
      EmailEncodingKey = 'UTF-8',
      LastName = 'RecentTch',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Africa/Casablanca',
      UserName = 'rntch' + ts + '@test.edu'
    );
    User respUser = new User(
      Alias = 'rnrsp',
      Email = 'rnrsp@test.edu',
      EmailEncodingKey = 'UTF-8',
      LastName = 'RecentRsp',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Africa/Casablanca',
      UserName = 'rnrsp' + ts + '@test.edu'
    );
    User unauthUser = new User(
      Alias = 'rnuna',
      Email = 'rnuna@test.edu',
      EmailEncodingKey = 'UTF-8',
      LastName = 'RecentUna',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = p.Id,
      TimeZoneSidKey = 'Africa/Casablanca',
      UserName = 'rnuna' + ts + '@test.edu'
    );
    insert new List<User>{ studentUser, teacherUser, respUser, unauthUser };

    Map<String, Id> psByName = new Map<String, Id>();
    for (PermissionSet ps : [
      SELECT Id, Name
      FROM PermissionSet
      WHERE
        Name IN (
          'PFE_Student_Access',
          'PFE_Teacher_Access',
          'PFE_Responsable_Access'
        )
    ]) {
      psByName.put(ps.Name, ps.Id);
    }
    insert new List<PermissionSetAssignment>{
      new PermissionSetAssignment(
        AssigneeId = studentUser.Id,
        PermissionSetId = psByName.get('PFE_Student_Access')
      ),
      new PermissionSetAssignment(
        AssigneeId = teacherUser.Id,
        PermissionSetId = psByName.get('PFE_Teacher_Access')
      ),
      new PermissionSetAssignment(
        AssigneeId = respUser.Id,
        PermissionSetId = psByName.get('PFE_Responsable_Access')
      )
    };

    // 0 notifications initially for studentUser
    System.runAs(studentUser) {
      System.assertEquals(
        0,
        PortalNotificationController.getRecentNotifications(8).size()
      );
    }

    // Insert 12 notifications for studentUser, 2 for teacherUser, 1 for respUser
    List<Notification__c> toInsert = new List<Notification__c>();
    Datetime baseTime = System.now();
    for (Integer i = 1; i <= 12; i++) {
      toInsert.add(
        new Notification__c(
          Destinataire__c = studentUser.Id,
          Titre__c = 'Student Notif ' + i,
          Message__c = 'Msg ' + i,
          Date_Notification__c = baseTime.addMinutes(i),
          Lu__c = (i <= 2),
          Type_Notification__c = 'Sujet',
          Lien_Record__c = '/plateformePfe/student-proposals?recordId=a0I0000000000' +
            (i < 10 ? '0' + i : String.valueOf(i))
        )
      );
    }
    toInsert.add(
      new Notification__c(
        Destinataire__c = teacherUser.Id,
        Titre__c = 'Teacher Only 1',
        Date_Notification__c = baseTime.addHours(1),
        Lu__c = false,
        Type_Notification__c = 'Sujet',
        Lien_Record__c = '/plateformePfe/student-supervision-requests?recordId=a0I000000000099'
      )
    );
    toInsert.add(
      new Notification__c(
        Destinataire__c = teacherUser.Id,
        Titre__c = 'Teacher Only 2',
        Date_Notification__c = baseTime,
        Lu__c = true,
        Type_Notification__c = 'Autre'
      )
    );
    toInsert.add(
      new Notification__c(
        Destinataire__c = respUser.Id,
        Titre__c = 'Responsible Only 1',
        Date_Notification__c = baseTime.addHours(2),
        Lu__c = false,
        Type_Notification__c = 'Sujet',
        Lien_Record__c = '/plateformePfe/responsible-proposals?recordId=a0I000000000088'
      )
    );
    insert toInsert;

    Test.startTest();
    System.runAs(studentUser) {
      // Excessive limit capped at 10
      List<PortalNotificationController.NotificationDTO> capped = PortalNotificationController.getRecentNotifications(
        50
      );
      System.assertEquals(10, capped.size());
      System.assertEquals('Student Notif 12', capped[0].title);
      System.assertEquals('Student Notif 3', capped[9].title);
      System.assertEquals(false, capped[0].isRead);
      System.assertEquals('Sujet', capped[0].notificationType);

      // Null, 0, negative limits default to 5
      System.assertEquals(
        5,
        PortalNotificationController.getRecentNotifications(null).size()
      );
      System.assertEquals(
        5,
        PortalNotificationController.getRecentNotifications(0).size()
      );
      System.assertEquals(
        5,
        PortalNotificationController.getRecentNotifications(-5).size()
      );
    }

    System.runAs(teacherUser) {
      List<PortalNotificationController.NotificationDTO> teacherList = PortalNotificationController.getRecentNotifications(
        8
      );
      System.assertEquals(2, teacherList.size());
      System.assertEquals('Teacher Only 1', teacherList[0].title);
      System.assertEquals(false, teacherList[0].isRead);
      System.assertEquals(true, teacherList[1].isRead);
    }

    System.runAs(respUser) {
      List<PortalNotificationController.NotificationDTO> respList = PortalNotificationController.getRecentNotifications(
        8
      );
      System.assertEquals(1, respList.size());
      System.assertEquals('Responsible Only 1', respList[0].title);
    }

    System.runAs(unauthUser) {
      // Without Notification__c Read permission, returns empty list
      System.assertEquals(
        0,
        PortalNotificationController.getRecentNotifications(8).size()
      );
    }
    Test.stopTest();
  }
}
