@IsTest
private class PortalNotificationControllerTest {
    private class ConnectNotificationsMock implements HttpCalloutMock {
        private Integer getStatusCode;
        private String getBody;
        private Integer patchStatusCode;

        ConnectNotificationsMock(Integer getStatusCode, String getBody, Integer patchStatusCode) {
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
        System.assertEquals(3, PortalNotificationController.getUnreadNotificationCount());

        PortalNotificationController.NotificationsResultDTO res = PortalNotificationController.getMyNotifications();
        System.assertEquals(3, res.notifications.size());
        System.assertEquals(3, res.unreadCount);

        PortalNotificationController.markAsRead('');
        PortalNotificationController.markAsRead(n1.Id);
        System.assertEquals(2, PortalNotificationController.getUnreadNotificationCount());

        PortalNotificationController.markAllAsRead();
        System.assertEquals(0, PortalNotificationController.getUnreadNotificationCount());
        Test.stopTest();

        Map<Id, Notification__c> updatedMap = new Map<Id, Notification__c>([
            SELECT Id, Lu__c FROM Notification__c WHERE Id IN :new List<Id>{ n1.Id, n2.Id, n3.Id }
        ]);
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
            SELECT Id FROM PermissionSet WHERE Name = 'PFE_Student_Access' LIMIT 1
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

        System.assertEquals(2, PortalNotificationController.getUnreadNotificationCount());
        System.runAs(otherUser) {
            System.assertEquals(
                true,
                Schema.sObjectType.Notification__c.isAccessible(),
                'Assigned PFE_Student_Access user must have Notification__c Read access.'
            );
            System.assertEquals(1, PortalNotificationController.getUnreadNotificationCount());
        }
    }

    @IsTest
    static void testConnectNotificationsWithMock() {
        String payload = JSON.serialize(new Map<String, Object>{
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
        });

        Test.setMock(HttpCalloutMock.class, new ConnectNotificationsMock(200, payload, 200));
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
            Test.setMock(HttpCalloutMock.class, new ConnectNotificationsMock(500, '', 500));
            PortalNotificationController.NotificationsResultDTO errRes = PortalNotificationController.getMyNotifications();
            System.assertEquals(0, errRes.notifications.size());
            Test.stopTest();
        } finally {
            PortalNotificationController.allowConnectCalloutInTests = false;
        }
    }
}