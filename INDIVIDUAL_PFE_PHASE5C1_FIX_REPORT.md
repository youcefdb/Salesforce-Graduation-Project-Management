# Phase 5C.1 — Targeted Fixes & Verification Report

## 1. Executive Summary
The targeted local fixes identified in `INDIVIDUAL_PFE_PHASE5C_PRE_DEPLOYMENT_AUDIT_REPORT.md` have been applied:
1. **Student Read FLS (`PFE_Student_Access`):** Added Read-only FLS (`editable=false`, `readable=true`) for the 5 confirmed `Sujet_PFE__c` fields queried by `getPropositionActiveEtudiant()` and displayed in `c-student-pfe`.
2. **Responsible Notification Security (`PFE_Responsable_Access` + `ResponsiblePortalController`):** Removed direct `Notification__c` Create permission (`allowCreate=false`) and content-field Edit FLS (`editable=false`, preserving `Lu__c` `editable=true` for mark-as-read) from `PFE_Responsable_Access.permissionset-meta.xml`, and updated `ResponsiblePortalController.PrivilegedReader.insertNotification()` to use `Database.insert(notif, AccessLevel.SYSTEM_MODE)` after server-side Responsible authorization and server-resolved recipient lookup.
3. **Notification Security Tests:** Added `testResponsibleNotificationSecurityAndIsolation` in `PropositionSujetTest.cls` and `testSubmitProposalDecisionNotificationSecurity` in `ResponsiblePortalControllerTest.cls`.

**No deployment, validation deployment, Experience Cloud publication, or Org modification was performed.**

---

## 2. Initial Findings Reviewed
From `INDIVIDUAL_PFE_PHASE5C_PRE_DEPLOYMENT_AUDIT_REPORT.md`:
1. `PFE_Student_Access.permissionset-meta.xml` lacked Read FLS on `Sujet_PFE__c.Commentaire_responsable__c`, `Date_de_proposition__c`, `Encadrant__c`, `Probl_matique_du_sujet__c`, and `Statut__c`, which `getPropositionActiveEtudiant()` queries and passes through `Security.stripInaccessible(AccessType.READABLE, ...)`.
2. `PFE_Responsable_Access.permissionset-meta.xml` had `<allowCreate>true</allowCreate>` on `Notification__c` and `<editable>true</editable>` on `Date_Notification__c`, `Lien_Record__c`, `Message__c`, `Titre__c`, and `Type_Notification__c`, while `ResponsiblePortalController.submitProposalDecision()` gated notification insertion on `Schema.sObjectType.Notification__c.isCreateable()`.

---

## 3. Files Modified and Exact Changes

| File Path | Section / Method | Exact Implementation Details | Reason |
|---|---|---|---|
| `force-app/main/default/permissionsets/PFE_Student_Access.permissionset-meta.xml` | `fieldPermissions` (`lines 143–197`) | Added `readable=true, editable=false` for `Sujet_PFE__c.Commentaire_responsable__c`, `Date_de_proposition__c`, `Encadrant__c`, `Probl_matique_du_sujet__c`, `Statut__c` | Prevent `Security.stripInaccessible` in `getPropositionActiveEtudiant()` from stripping fields displayed in `studentPfe` |
| `force-app/main/default/permissionsets/PFE_Responsable_Access.permissionset-meta.xml` | `fieldPermissions` (`lines 91–123`), `objectPermissions` (`lines 359–368`) | Set `Notification__c.allowCreate=false` (kept `allowRead=true, allowEdit=true`); set `editable=false` on `Date_Notification__c`, `Lien_Record__c`, `Message__c`, `Titre__c`, `Type_Notification__c` (kept `Lu__c` `editable=true`, `Destinataire__c` `editable=false`) | Enforce least-privilege: block direct `Notification__c` creation/content editing by Responsible portal users |
| `force-app/main/default/classes/ResponsiblePortalController.cls` | `PrivilegedReader.insertNotification` (`lines 309–311`), `submitProposalDecision` (`line 853`) | Changed `insert notif;` to `Database.insert(notif, AccessLevel.SYSTEM_MODE);`; removed `&& Schema.sObjectType.Notification__c.isCreateable()` on `line 853` | Allow authorized server-side Responsible decisions to persist notifications without granting direct `Notification__c` Create to external users |
| `force-app/main/default/classes/PropositionSujetTest.cls` | `setupFixtures` (`lines 166–211`), `testResponsibleNotificationSecurityAndIsolation` (`lines 771–804`) | Added the 5 `Sujet_PFE__c` Read-only `FieldPermissions` to `testPs`; added test verifying cross-track ING Responsible denial (0 notifications) vs authorized LMD Responsible notification creation | Cover Student FLS in test fixture and Responsible track-isolated notification security |
| `force-app/main/default/classes/ResponsiblePortalControllerTest.cls` | `testSubmitProposalDecisionNotificationSecurity` (`lines 551–656`) | Added test verifying non-Responsible teacher denial (`AuraHandledException`, 0 notifications) and authorized Responsible notification creation for `etu.Utilisateur_Salesforce__c` | Cover `ResponsiblePortalController.submitProposalDecision()` notification security |

---

## 4. Student FLS Verification (`VERIFIED` via XML & Source Inspection; `NOT VERIFIED` at Org Runtime)
- **Source confirmation:** `PropositionSujetService.findActiveStudentProposal()` (`lines 81–106`) selects all 5 fields, and `studentPfe.html` (`lines 123–171`) / `studentPfe.js` (`lines 244–254`) render them.
- **XML verification (`VERIFIED`):** Parsed `PFE_Student_Access.permissionset-meta.xml` with `xml.etree.ElementTree`: all 12 `Sujet_PFE__c` fields (`Commentaire_responsable__c`, `D_cision_responsable__c`, `Date_de_proposition__c`, `Description__c`, `Encadrant__c`, `Etudiant_proposant__c`, `Objectifs_du_sujet__c`, `Probl_matique_du_sujet__c`, `Specialite__c`, `Statut__c`, `Technologies_utilisees__c`, `Validation_Encadrant__c`) have `read='true'` and `edit='false'`.
- **Runtime limitation (`NOT VERIFIED`):** XML inspection confirms metadata locally; live Org runtime execution with the updated `PFE_Student_Access` requires deployment.

---

## 5. Responsible Notification Security Analysis (`VERIFIED` via XML & Source Inspection)
- **XML verification (`VERIFIED`):** Parsed all three Permission Sets with `xml.etree.ElementTree`:
  - `PFE_Student_Access`: `Notification__c` `create='false', read='true', edit='true', delete='false'`.
  - `PFE_Teacher_Access`: `Notification__c` `create='false', read='true', edit='true', delete='false'`.
  - `PFE_Responsable_Access`: `Notification__c` `create='false', read='true', edit='true', delete='false'`; `Lu__c` `edit='true'`; `Date_Notification__c`, `Destinataire__c`, `Lien_Record__c`, `Message__c`, `Titre__c`, `Type_Notification__c` all `read='true', edit='false'`.
- **`PortalNotificationController.cls`:** Unchanged; continues to scope reads and mark-as-read strictly to `Destinataire__c = UserInfo.getUserId()`.

---

## 6. `SYSTEM_MODE` Usage & Authorization Trace (`ResponsiblePortalController.submitProposalDecision`)
1. `requireResponsibleContext()` (`line 768`) verifies the caller is an active `Enseignant__c` and `Responsable_c__c`.
2. Validates `proposalId != null`, `decision` is in `{Acceptée, Refusée, Modification demandée}`, `comment` is non-blank for rejection/modification, and `Schema.sObjectType.proposition_sujet__c.isUpdateable()` (`lines 770–790`).
3. Loads `existing` via `reader.findProposalForDecision(proposalId)` (`line 793`) and updates `proposition_sujet__c` (`line 814`).
4. Resolves recipient strictly server-side from `existing.getSObject('Etudiant_Propose__r').Utilisateur_Salesforce__c` or `existing.getSObject('Enseignant__r').Utilisateur_Salesforce__c` (`lines 854–863`). No client parameter can specify a recipient ID.
5. `PrivilegedReader.insertNotification()` (`lines 309–311`) executes `Database.insert(notif, AccessLevel.SYSTEM_MODE)` **only** for `Notification__c`. `updateProposal()` (`line 302`) and `insertCatalogueSubject()` (`line 306`) were **not** converted to `SYSTEM_MODE`.

---

## 7. Test Cases Added
- `PropositionSujetTest.testResponsibleNotificationSecurityAndIsolation` (`lines 771–804`): cross-track Responsible denied (0 notifications); authorized LMD Responsible creates 1 notification for `fx.studentUser.Id`.
- `ResponsiblePortalControllerTest.testSubmitProposalDecisionNotificationSecurity` (`lines 551–656`): unauthorized teacher denied (`AuraHandledException`, 0 notifications); authorized Responsible creates 1 notification for `studentUser.Id`.

---

## 8. Lint and Jest Results (`VERIFIED`)
- `npm run lint`: **Passed** (`0` ESLint errors).
- `npm run test:unit`: **Passed** — **18/18 suites passed, 44/44 tests passed** (mocked Apex).

---

## 9. Apex Test Results (`NOT EXECUTED / BLOCKED BY LOCAL-ONLY CONSTRAINT`)
- **Status:** **NOT VERIFIED** for the newly edited local Apex (`ResponsiblePortalController.cls`, `ResponsiblePortalControllerTest.cls`, `PropositionSujetTest.cls`).
- **Reason:** Running Apex tests against `pfe-new-dev-edition` requires deploying (or running a validation deployment of) the modified local Apex and Permission Set metadata first, which is explicitly prohibited in Phase 5C.1 (`Do not use a deployment command, even with a validation-only flag`).

---

## 10. External-User Notification Visibility (`NOT VERIFIED`)
- **Source Analysis (`VERIFIED`):** `Notification__c` has `externalSharingModel = Private`. `PortalNotificationController.getMyNotifications()` checks `Schema.sObjectType.Notification__c.isAccessible()` (`true` in all 3 Permission Sets), queries `NotificationReader.findByUser(currentUserId)` (`without sharing` + `Database.queryWithBinds(..., AccessLevel.SYSTEM_MODE)` filtered by `WHERE Destinataire__c = :userId`), and applies `Security.stripInaccessible(AccessType.READABLE, raw)`. `markAsRead()` uses `NotificationReader.findOneForUser((Id) notificationId, UserInfo.getUserId())` (`without sharing`) and updates only `Lu__c = true`.
- **Runtime Visibility (`NOT VERIFIED`):** Live Experience Cloud execution under external `CspLitePortal` Student/Teacher users has not been run.
- **Required Manual Integration Test (Post-Deployment):**
  1. Log into the published Experience Cloud portal as an external Teacher user and refuse a Student's proposal with a custom comment.
  2. Log in as that Student (`Student 1`) and verify `PortalNotificationController.getMyNotifications()` returns the notification with the custom comment, and `markAsRead()` marks `Lu__c = true`.
  3. Log in as a different external Student (`Student 2`) and verify `getMyNotifications()` does **not** return `Student 1`'s notification.

---

## 11. Final Git Diff Summary (`VERIFIED`)
`git diff --stat` shows 16 modified tracked files:
- Phase 5C.1 edits: `ResponsiblePortalController.cls`, `ResponsiblePortalControllerTest.cls`, `PropositionSujetTest.cls` (untracked), `PFE_Responsable_Access.permissionset-meta.xml`, `PFE_Student_Access.permissionset-meta.xml`.
- Existing Individual PFE work preserved: `StudentPortalController.cls`, `StudentPortalControllerTest.cls`, `portalNavigationConfig.js`, `portalSidebar.test.js`, `responsibleProposals.*`, `studentPfe.*`, `PFE_Teacher_Access.permissionset-meta.xml`.
- Out-of-scope pre-existing modification preserved: `new/force-app/main/default/classes/PropositionSujetService.cls` (must remain excluded from deployment).

---

## 12. Remaining Risks & Blockers
1. **Apex Execution Pending Deployment Authorization:** Newly added Apex tests (`testResponsibleNotificationSecurityAndIsolation`, `testSubmitProposalDecisionNotificationSecurity`) and updated `ResponsiblePortalController` / `PFE_Student_Access` / `PFE_Responsable_Access` have not yet been compiled/executed against Salesforce.
2. **External-User Runtime Visibility (`NOT VERIFIED`):** Requires post-deployment live verification in the Experience Cloud portal as described in Section 10.
