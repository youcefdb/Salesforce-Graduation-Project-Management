public with sharing class PortalNotificationService {
    private static final String PORTAL_BASE_PATH = '/plateformePfe/';

    @TestVisible
    private static Boolean simulateNotificationFailure = false;

    private static String buildRoute(String slug, Id recordId) {
        return PORTAL_BASE_PATH + slug + '?recordId=' + String.valueOf(recordId);
    }

    private without sharing class NotificationWriter {
        public void insertNotifications(List<Notification__c> records) {
            if (records == null || records.isEmpty()) {
                return;
            }
            Database.insert(records, false, AccessLevel.SYSTEM_MODE);
        }

        public List<Responsable_c__c> findResponsiblesByType(String respType) {
            if (String.isBlank(respType)) {
                return new List<Responsable_c__c>();
            }
            return Database.queryWithBinds(
                'SELECT Id, User__c, User__r.Email, User__r.Name ' +
                'FROM Responsable_c__c ' +
                'WHERE Type_responsable__c = :respType AND User__c != null',
                new Map<String, Object>{ 'respType' => respType },
                AccessLevel.SYSTEM_MODE
            );
        }
    }

    public static void notifyTeacherNewRequest(
        proposition_sujet__c prop,
        Etudiant__c student,
        Enseignant__c teacher
    ) {
        if (prop == null || teacher == null) {
            return;
        }
        String studentName = joinName(student != null ? student.Prenom__c : null, student != null ? student.Nom__c : null);
        String title = 'New PFE Supervision Request';
        String body = (String.isNotBlank(studentName) ? studentName : 'A student') +
            ' has requested your supervision for the PFE proposition "' + prop.Name + '".';
        String route = buildRoute('teacher-requests', prop.Id);

        sendSingle(
            teacher.Utilisateur_Salesforce__c,
            resolveTeacherEmail(teacher),
            joinName(teacher.Prenom__c, teacher.Nom__c),
            title,
            body,
            'Sujet',
            route,
            'New PFE Supervision Request: ' + prop.Name
        );
    }

    public static void notifyTeacherChanged(
        proposition_sujet__c prop,
        Etudiant__c student,
        Enseignant__c newTeacher
    ) {
        notifyTeacherNewRequest(prop, student, newTeacher);
    }

    public static void notifyTeacherDecision(
        proposition_sujet__c prop,
        Etudiant__c student,
        Enseignant__c teacher,
        Boolean accepted,
        String comment
    ) {
        if (prop == null || student == null) {
            return;
        }
        String teacherName = teacher != null ? joinName(teacher.Prenom__c, teacher.Nom__c) : 'Your requested supervisor';
        String title = accepted ? 'Supervision Request Accepted' : 'Supervision Request Declined';
        String body = accepted
            ? teacherName + ' accepted to supervise your proposition "' + prop.Name + '".'
            : teacherName + ' declined to supervise your proposition "' + prop.Name + '".' +
              (String.isNotBlank(comment) ? ' Comment: ' + comment : '') +
              ' You may select another supervisor if the proposition has not been rejected.';
        String route = buildRoute('student-pfe', prop.Id);

        sendSingle(
            student.Utilisateur_Salesforce__c,
            resolveStudentEmail(student),
            joinName(student.Prenom__c, student.Nom__c),
            title,
            body,
            'Sujet',
            route,
            title + ': ' + prop.Name
        );
    }

    public static void notifyResponsibleDecision(
        proposition_sujet__c prop,
        Etudiant__c student,
        Enseignant__c teacher,
        String decision,
        String comment,
        Boolean isFullyApproved
    ) {
        if (prop == null) {
            return;
        }
        String title;
        String body;
        if (decision == 'Acceptée') {
            title = isFullyApproved
                ? 'PFE Subject Proposition Fully Approved'
                : 'PFE Subject Proposition Approved by Responsible';
            body = isFullyApproved
                ? 'Your PFE subject proposition "' + prop.Name + '" has been approved by both the Responsible and your supervisor and confirmed as your PFE subject.'
                : 'Your PFE subject proposition "' + prop.Name + '" has been approved by the Responsible. It is now awaiting supervisor approval.';
            if (String.isNotBlank(comment)) {
                body += ' Comment: ' + comment;
            }
        } else if (decision == 'Refusée') {
            title = 'PFE Subject Proposition Rejected';
            body = 'Your PFE subject proposition "' + prop.Name + '" has been rejected by the Responsible.' +
                (String.isNotBlank(comment) ? ' Reason: ' + comment : '');
        } else {
            title = 'PFE Subject Modification Requested';
            body = 'Modifications have been requested for your PFE subject proposition "' + prop.Name + '".' +
                (String.isNotBlank(comment) ? ' Comment: ' + comment : '');
        }

        Boolean isStudentProposal = student != null;
        Id recipientUserId = isStudentProposal
            ? student.Utilisateur_Salesforce__c
            : (teacher != null ? teacher.Utilisateur_Salesforce__c : null);
        String recipientEmail = isStudentProposal
            ? resolveStudentEmail(student)
            : (teacher != null ? resolveTeacherEmail(teacher) : null);
        String recipientName = isStudentProposal
            ? joinName(student.Prenom__c, student.Nom__c)
            : (teacher != null ? joinName(teacher.Prenom__c, teacher.Nom__c) : null);
        String route = isStudentProposal
            ? buildRoute('student-pfe', prop.Id)
            : buildRoute('my-pfe-subjects', prop.Id);

        sendSingle(recipientUserId, recipientEmail, recipientName, title, body, 'Sujet', route, title + ': ' + prop.Name);

        if (isStudentProposal && isFullyApproved && teacher != null && teacher.Utilisateur_Salesforce__c != null) {
            String teacherBody = 'The student proposition "' + prop.Name + '" has now been approved by both you and the Responsible and is now a confirmed private student PFE subject.';
            sendSingle(
                teacher.Utilisateur_Salesforce__c,
                resolveTeacherEmail(teacher),
                joinName(teacher.Prenom__c, teacher.Nom__c),
                'PFE Subject Proposition Fully Approved',
                teacherBody,
                'Sujet',
                buildRoute('teacher-requests', prop.Id),
                'PFE Subject Proposition Fully Approved: ' + prop.Name
            );
        }
    }

    public static void notifyStudentResubmitted(
        proposition_sujet__c prop,
        Etudiant__c student,
        Enseignant__c teacher
    ) {
        if (prop == null) {
            return;
        }
        String studentName = joinName(student != null ? student.Prenom__c : null, student != null ? student.Nom__c : null);
        List<Notification__c> notifs = new List<Notification__c>();
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        Set<Id> seenUsers = new Set<Id>();

        if (teacher != null && teacher.Utilisateur_Salesforce__c != null) {
            seenUsers.add(teacher.Utilisateur_Salesforce__c);
            String tBody = (String.isNotBlank(studentName) ? studentName : 'A student') +
                ' has updated and resubmitted the proposition "' + prop.Name + '" for your review.';
            notifs.add(buildNotification(
                teacher.Utilisateur_Salesforce__c,
                'PFE Proposition Resubmitted',
                tBody,
                'Sujet',
                buildRoute('teacher-requests', prop.Id)
            ));
            String tEmail = resolveTeacherEmail(teacher);
            if (String.isNotBlank(tEmail)) {
                emails.add(buildEmail(tEmail, joinName(teacher.Prenom__c, teacher.Nom__c), 'PFE Proposition Resubmitted: ' + prop.Name, tBody));
            }
        }

        String respType = null;
        if (student != null && student.Type_Etudiant__c == 'Master') {
            respType = 'LMD';
        } else if (student != null && student.Type_Etudiant__c == 'Ingenieur') {
            respType = 'INGENIEUR';
        }
        if (respType != null) {
            for (Responsable_c__c resp : new NotificationWriter().findResponsiblesByType(respType)) {
                if (resp.User__c == null || seenUsers.contains(resp.User__c)) {
                    continue;
                }
                seenUsers.add(resp.User__c);
                String rBody = (String.isNotBlank(studentName) ? studentName : 'A student') +
                    ' has updated and resubmitted the proposition "' + prop.Name + '" for review.';
                notifs.add(buildNotification(
                    resp.User__c,
                    'PFE Proposition Resubmitted',
                    rBody,
                    'Sujet',
                    buildRoute('responsible-proposals', prop.Id)
                ));
                if (resp.User__r != null && String.isNotBlank(resp.User__r.Email)) {
                    emails.add(buildEmail(resp.User__r.Email, resp.User__r.Name, 'PFE Proposition Resubmitted: ' + prop.Name, rBody));
                }
            }
        }

        dispatchSafe(notifs, emails);
    }

    public static void notifyTeamInvitationSent(
        Id inviteeUserId,
        String inviteeEmail,
        String inviteeName,
        String leaderName,
        String subjectTitle,
        Id invitationId
    ) {
        String title = 'PFE Team Invitation';
        String body = (String.isNotBlank(leaderName) ? leaderName : 'A student') +
            ' has invited you to join their Binôme PFE team for the confirmed subject "' + subjectTitle + '".';
        sendSingle(
            inviteeUserId,
            inviteeEmail,
            inviteeName,
            title,
            body,
            'Sujet',
            buildRoute('student-pfe', invitationId),
            title + ': ' + subjectTitle
        );
    }

    public static void notifyTeamInvitationResponse(
        Id leaderUserId,
        String leaderEmail,
        String leaderName,
        String studentName,
        String subjectTitle,
        Boolean accepted,
        Boolean pfeCreated,
        Id subjectId
    ) {
        String who = String.isNotBlank(studentName) ? studentName : 'The invited student';
        String title;
        String body;
        if (accepted && pfeCreated) {
            title = 'PFE Team Complete & Project Assigned';
            body = who + ' accepted your invitation for "' + subjectTitle + '". Your Binôme team is now complete and your PFE project has been created.';
        } else if (accepted) {
            title = 'PFE Team Invitation Accepted';
            body = who + ' accepted your invitation to join "' + subjectTitle + '".';
        } else {
            title = 'PFE Team Invitation Declined';
            body = who + ' declined your invitation to join "' + subjectTitle + '". You may invite another eligible student.';
        }
        sendSingle(
            leaderUserId,
            leaderEmail,
            leaderName,
            title,
            body,
            'Sujet',
            buildRoute('student-pfe', subjectId),
            title + ': ' + subjectTitle
        );
    }

    public static void notifyTeamInvitationCancelled(
        Id inviteeUserId,
        String inviteeEmail,
        String inviteeName,
        String leaderName,
        String subjectTitle,
        Id invitationId
    ) {
        String title = 'PFE Team Invitation Cancelled';
        String body = (String.isNotBlank(leaderName) ? leaderName : 'The team leader') +
            ' has cancelled your invitation to join the PFE team for "' + subjectTitle + '".';
        sendSingle(
            inviteeUserId,
            inviteeEmail,
            inviteeName,
            title,
            body,
            'Sujet',
            buildRoute('student-pfe', invitationId),
            title + ': ' + subjectTitle
        );
    }

    private static void sendSingle(
        Id recipientUserId,
        String recipientEmail,
        String recipientName,
        String title,
        String body,
        String notifType,
        String route,
        String emailSubject
    ) {
        List<Notification__c> notifs = new List<Notification__c>();
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        if (recipientUserId != null) {
            notifs.add(buildNotification(recipientUserId, title, body, notifType, route));
        }
        if (String.isNotBlank(recipientEmail)) {
            emails.add(buildEmail(recipientEmail, recipientName, emailSubject, body));
        }
        dispatchSafe(notifs, emails);
    }

    private static Notification__c buildNotification(
        Id recipientUserId,
        String title,
        String message,
        String notifType,
        String route
    ) {
        return new Notification__c(
            Destinataire__c = recipientUserId,
            Titre__c = title,
            Message__c = message,
            Date_Notification__c = System.now(),
            Lu__c = false,
            Type_Notification__c = notifType,
            Lien_Record__c = route
        );
    }

    private static Messaging.SingleEmailMessage buildEmail(
        String emailAddress,
        String recipientName,
        String subject,
        String bodyText
    ) {
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ emailAddress });
        mail.setSubject(subject);
        String greeting = String.isNotBlank(recipientName) ? 'Hello ' + recipientName + ',\n\n' : 'Hello,\n\n';
        mail.setPlainTextBody(greeting + bodyText + '\n\nRegards,\nThe Missing Piece - PFE Platform');
        mail.setSaveAsActivity(false);
        return mail;
    }

    private static void dispatchSafe(List<Notification__c> notifs, List<Messaging.SingleEmailMessage> emails) {
        try {
            if (simulateNotificationFailure) {
                throw new CalloutException('Simulated notification failure');
            }
            if (!notifs.isEmpty()) {
                new NotificationWriter().insertNotifications(notifs);
            }
            if (!emails.isEmpty()) {
                Messaging.sendEmail(emails, false);
            }
        } catch (Exception ex) {
            System.debug(LoggingLevel.WARN, 'PortalNotificationService non-fatal error: ' + ex.getMessage());
        }
    }

    private static String resolveStudentEmail(Etudiant__c student) {
        if (student == null) {
            return null;
        }
        if (student.isSet('Email__c') && String.isNotBlank(student.Email__c)) {
            return student.Email__c;
        }
        User u = (User) student.getSObject('Utilisateur_Salesforce__r');
        return (u != null && String.isNotBlank(u.Email)) ? u.Email : null;
    }

    private static String resolveTeacherEmail(Enseignant__c teacher) {
        if (teacher == null) {
            return null;
        }
        if (teacher.isSet('Email__c') && String.isNotBlank(teacher.Email__c)) {
            return teacher.Email__c;
        }
        User u = (User) teacher.getSObject('Utilisateur_Salesforce__r');
        return (u != null && String.isNotBlank(u.Email)) ? u.Email : null;
    }

    private static String joinName(String firstName, String lastName) {
        List<String> parts = new List<String>();
        if (String.isNotBlank(firstName)) {
            parts.add(firstName.trim());
        }
        if (String.isNotBlank(lastName)) {
            parts.add(lastName.trim());
        }
        return String.join(parts, ' ');
    }
}