# Phase 5B.3 — Permission & Notification Security Review Report

## 1. Student FLS Changes (Approved & Applied)

Added Read-only Field-Level Security (`<readable>true</readable>`, `<editable>false</editable>`) for:
- `Sujet_PFE__c.Validation_Encadrant__c`
- `Sujet_PFE__c.D_cision_responsable__c`

Applied in:
- `force-app/main/default/permissionsets/PFE_Student_Access.permissionset-meta.xml` (lines `143–147`, `173–177`)
- `force-app/main/default/classes/PropositionSujetTest.cls` (`setupFixtures()`, lines `166–181`)

No Edit or Create permissions were granted on these fields.

---

## 2. Notification__c Security Investigation (Read-Only Findings)

### 2.1 Object, Sharing, Fields, Triggers, and Flows
- **Object & Sharing Model** (`force-app/main/default/objects/Notification__c/Notification__c.object-meta.xml`, lines `155`, `164`):
  - `externalSharingModel`: `Private`
  - `sharingModel`: `ReadWrite`
- **Fields** (`force-app/main/default/objects/Notification__c/fields/`):
  - `Destinataire__c`, `Titre__c`, `Message__c`, `Date_Notification__c`, `Lu__c`, `Type_Notification__c`, `Lien_Record__c`
- **Validation Rules / Triggers:** None on `Notification__c`.
- **Flow:** `Create_Portal_Notification.flow-meta.xml` is an autolaunched subflow that creates a `Notification__c` record when `recipientUserId` is non-blank.
- **Permission Sets:**
  - `PFE_Student_Access.permissionset-meta.xml`: `<allowCreate>false</allowCreate>` on `Notification__c`.
  - `PFE_Teacher_Access.permissionset-meta.xml` (lines `57–90`, `249–258`): `<allowCreate>false</allowCreate>` on `Notification__c`; all fields except `Lu__c` (`editable = true`) have `editable = false`, `readable = true`.
  - `PFE_Responsable_Access.permissionset-meta.xml` (lines `365–373`): `<allowCreate>false</allowCreate>` on `Notification__c`.

### 2.2 Apex Producers & Consumers
- **Retrieval & Display:**
  - `PortalNotificationController.cls` (lines `27–60`, `77–90`) and `TeacherDashboardController.cls` (lines `251–258`, `433–465`) query `Notification__c` via `without sharing` readers scoped strictly to `Destinataire__c = :userId` and filter via `Security.stripInaccessible(AccessType.READABLE, ...)`.
  - `StudentPortalController.cls` (line `190`) counts unread notifications for `Destinataire__c = :userId`.
- **Creation:**
  - `PropositionSujetService.notifyStudentDecision()` (lines `715–744`) checks `Schema.sObjectType.Notification__c.isCreateable()` before calling `ProposalAccessReader.insertNotification(notif)` (inside `private without sharing class ProposalAccessReader`, lines `225–227`).
  - `ResponsiblePortalController.cls` (lines `853–905`) also checks `Schema.sObjectType.Notification__c.isCreateable()` before calling `reader.insertNotification(notif)`.
  - `PortalProvisioningService.cls` (lines `815–855`) creates admin alert notifications during provisioning.

### 2.3 Security Risk of Granting Direct `Create` to External Users
Granting `allowCreate = true` on `Notification__c` (plus Edit FLS on `Destinataire__c`, `Titre__c`, `Message__c`, `Lien_Record__c`) in `PFE_Teacher_Access` or `PFE_Responsable_Access` would allow authenticated external portal users (`CspLitePortal` / `PowerPartner`) to **bypass Apex business logic** and directly call Salesforce REST / UI API endpoints (`createRecord`) to **forge arbitrary `Notification__c` records for any `Destinataire__c` user** (students, teachers, or admins) with arbitrary titles, messages, and links.

---

## 3. Alternatives & Recommended Least-Privilege Solution

### Option A (NOT Recommended): Grant `Notification__c` Create + Field Edit in `PFE_Teacher_Access` / `PFE_Responsable_Access`
- **Security Impact:** Violates least privilege; exposes direct REST/UI API notification spoofing for any recipient user.

### Option B (RECOMMENDED — Least Privilege): Keep `allowCreate = false` on `Notification__c` and Insert System Notifications via Narrowly Scoped `AccessLevel.SYSTEM_MODE`
- **Mechanism:**
  1. Keep `<allowCreate>false</allowCreate>` and `<editable>false</editable>` on `Notification__c` content fields in `PFE_Student_Access`, `PFE_Teacher_Access`, and `PFE_Responsable_Access`.
  2. In `PropositionSujetService.notifyStudentDecision()` (and `ProposalAccessReader.insertNotification()`), remove the `Schema.sObjectType.Notification__c.isCreateable()` gate for system-triggered workflow notifications and execute `Database.insert(notif, AccessLevel.SYSTEM_MODE)` inside `ProposalAccessReader` — **strictly after** server-side authorization (`getEnseignantCourant()` + `s.Encadrant__c == ens.Id`, or `requireResponsibleTrack()` + track ownership) and **strictly targeting** `s.Etudiant_proposant__r.Utilisateur_Salesforce__c` resolved server-side.
  3. Keep `PortalNotificationController` and `TeacherDashboardController` read/mark-read operations unchanged (`Destinataire__c = UserInfo.getUserId()`, `Lu__c` only).
- **Security Benefit:** External users retain **zero** ability to create `Notification__c` records directly, while legitimate workflow transitions (`enseignantRefuse`, `responsableAccepte`, `responsableRefuse`, `responsableDemandeModification`) reliably persist notifications and refusal comments.

*(Note: Option C — invoking `Create_Portal_Notification` Flow in System Context — achieves a similar security boundary, but `Database.insert(..., AccessLevel.SYSTEM_MODE)` in `ProposalAccessReader` avoids Flow interview overhead and keeps transaction atomicity in Apex.)*

---

## 4. Modified Files
- `force-app/main/default/permissionsets/PFE_Student_Access.permissionset-meta.xml` (Read FLS for `Sujet_PFE__c.Validation_Encadrant__c` and `Sujet_PFE__c.D_cision_responsable__c`)
- `force-app/main/default/classes/PropositionSujetTest.cls` (Read FLS added to `setupFixtures()` dynamic PermissionSet)

No `Notification__c` permissions or Apex notification logic were modified.

---

## 5. Test Results

- **ESLint (`npm run lint`):** Passed (0 errors).
- **LWC Jest (`npm run test:unit`):** Passed (**18/18 suites, 44/44 tests**).
- **Apex Dry-Run Validation (`pfe-new-dev-edition`, ID `0AfgK00000eEtgjSAC`):**
  - **12** tests run, **11** passed, **1** failed.
  - **Passed (11/12):**
    - `PropositionSujetTest.testTeacherRefusalDashboardAndSupervisorChangeSequence` (Bug A regression test — **NOW PASSES** with Student Read FLS!)
    - All 8 pre-existing `PropositionSujetTest` tests
    - Both `StudentPortalControllerTest` tests (`testStudentDashboardAndPfeData`, `testIndividualPfeCompatibility`)
  - **Failed (1/12 — expected until Notification__c decision):**
    - `PropositionSujetTest.testTeacherRefusalNotificationCommentAndResponsibleRejection` (line `734`):
      `System.AssertException: Assertion Failed: Expected: 1, Actual: 0` — because `notifyStudentDecision()` checks `Schema.sObjectType.Notification__c.isCreateable()`, which is `false` without `Notification__c` Create permission.
  - **Code Coverage:**
    - `StudentPortalController`: `151/196` (`77.0%`)
    - `PropositionSujetController`: `117/119` (`98.3%`)
    - `PropositionSujetService`: `302/381` (`79.3%`)

---

## 6. Remaining Blockers
- Approval is required to implement **Option B** (`Database.insert(notif, AccessLevel.SYSTEM_MODE)` inside `PropositionSujetService.ProposalAccessReader.insertNotification()` without requiring external-user `Notification__c.isCreateable()`), so that `enseignantRefuse()` and `responsable*()` system notifications persist while keeping `Notification__c` `allowCreate = false` on external Permission Sets.
