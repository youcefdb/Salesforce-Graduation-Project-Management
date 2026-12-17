# Phase 5C — Individual PFE Pre-Deployment Audit Report (READ-ONLY)

## 1. Executive Summary

This read-only audit evaluates the Individual PFE implementation across Phases 4, 5A, 5B, 5B.2, and 5B.3 against the actual local source code and metadata.

- **Apex Architecture & Business Rules:** All 13 core Individual PFE and Group PFE compatibility requirements **PASS**. `Sujet_PFE__c` and `PFE__c` are used exclusively; `Statut__c` becomes `'Réservé'` only when both `Validation_Encadrant__c = 'Approuvé'` and `D_cision_responsable__c = 'Accepté'`; `PFE__c` is created idempotently once.
- **Notification Security:** `PropositionSujetService.ProposalAccessReader.insertNotification()` uses `Database.insert(notif, AccessLevel.SYSTEM_MODE)` narrowly after server-side role/ownership validation and server-resolved recipient lookup, and `PortalNotificationController` retrieves/marks-read `Notification__c` scoped to `Destinataire__c = UserInfo.getUserId()`. However, `PFE_Responsable_Access.permissionset-meta.xml` still has pre-existing `<allowCreate>true</allowCreate>` and editable content fields on `Notification__c` (**FAIL** against the all-3-roles non-creatable/non-editable criterion).
- **Student FLS:** `PFE_Student_Access` grants Read-only FLS for `Sujet_PFE__c.Validation_Encadrant__c` and `D_cision_responsable__c`, but omits Read FLS for other `Sujet_PFE__c` fields read by `getPropositionActiveEtudiant()` (`Commentaire_responsable__c`, `Probl_matique_du_sujet__c`, `Statut__c`, `Encadrant__c`, `Date_de_proposition__c`).
- **Final Verdict:** **READY AFTER SPECIFIC FIXES**

---

## 2. Files Inspected

- Apex:
  - `force-app/main/default/classes/PropositionSujetService.cls`
  - `force-app/main/default/classes/PropositionSujetController.cls`
  - `force-app/main/default/classes/StudentPortalController.cls`
  - `force-app/main/default/classes/PortalNotificationController.cls`
  - `force-app/main/default/classes/PropositionSujetTest.cls`
  - `force-app/main/default/classes/StudentPortalControllerTest.cls`
- LWC & Navigation:
  - `force-app/main/default/lwc/studentPfe/studentPfe.html`, `.js`, `.css`, `__tests__/studentPfe.test.js`
  - `force-app/main/default/lwc/teacherSupervisionRequests/teacherSupervisionRequests.html`, `.js`, `.js-meta.xml`, `__tests__/teacherSupervisionRequests.test.js`
  - `force-app/main/default/lwc/responsibleProposals/responsibleProposals.html`, `.js`, `.css`, `__tests__/responsibleProposals.test.js`
  - `force-app/main/default/lwc/portalNavigationConfig/portalNavigationConfig.js`
- Experience Cloud & Permissions:
  - `force-app/main/default/digitalExperiences/site/Plateforme_PFE1/sfdc_cms__route/Teacher_Supervision_Requests__c/content.json`
  - `force-app/main/default/digitalExperiences/site/Plateforme_PFE1/sfdc_cms__view/teacherSupervisionRequests/content.json`
  - `force-app/main/default/objects/Notification__c/Notification__c.object-meta.xml`
  - `force-app/main/default/permissionsets/PFE_Student_Access.permissionset-meta.xml`
  - `force-app/main/default/permissionsets/PFE_Teacher_Access.permissionset-meta.xml`
  - `force-app/main/default/permissionsets/PFE_Responsable_Access.permissionset-meta.xml`

---

## 3. Apex Architecture Findings

- **PASS (Low/Info)** — `PropositionSujetService.cls` (`lines 7–29`, `37–228`, `341–746`):
  - Uses `with sharing` on `PropositionSujetService` and `PropositionSujetController`, with narrowly scoped `private without sharing class ProposalAccessReader` for external portal queries/DML.
  - Enforces `Schema.sObjectType` CRUD checks (`isAccessible`, `isCreateable`, `isUpdateable`) and `Security.stripInaccessible(AccessType.READABLE, ...)` on student, teacher, and responsible reads.
  - Uses `FOR UPDATE` in `findProposalForUpdate()` (`lines 170–195`) and idempotency check `findActivePfeForStudentOrSubject()` (`lines 197–211`, `672–678`) before inserting `PFE__c`.
- **PASS (Low/Info)** — `StudentPortalController.cls` (`lines 114–137`, `240–246`, `295–301`, `399–414`):
  - `findStudentPfe()` queries `WHERE Etudiant__c = :studentId OR Groupe__r.Chef_equipe__c = :studentId ORDER BY CreatedDate DESC LIMIT 1`.
  - `resolvePfeTitle()` resolves `Sujet_PFE__r.Name`, then `Sujet__r.Name`, then `pfe.Name`, preserving Group PFE compatibility.

---

## 4. Business-Rule Compliance Matrix

| # | Rule | Evidence (File & Lines) | Status |
|---|---|---|---|
| 1 | Student proposal creation uses `Sujet_PFE__c` | `PropositionSujetService.cls:372–388` | **PASS** |
| 2 | No `proposition_sujet__c` dependency in Individual PFE | 0 matches in `PropositionSujetService.cls`, `PropositionSujetController.cls`, `studentPfe`, `teacherSupervisionRequests`, `responsibleProposals` | **PASS** |
| 3 | Student active-proposal restriction enforced | `PropositionSujetService.cls:359–364`, `100–106` | **PASS** |
| 4 | Student can modify/resubmit on Responsible modification request | `PropositionSujetService.cls:395–442`; `studentPfe.js:206–212, 352–387` | **PASS** |
| 5 | Student can change supervisor after Teacher refusal | `PropositionSujetService.cls:100–106, 444–485`; `studentPfe.js:214–216, 389–421` | **PASS** |
| 6 | Teacher has exactly 2 actions: Accept & Refuse | `PropositionSujetController.cls:116–142`; `teacherSupervisionRequests.html:101–122` | **PASS** |
| 7 | Responsible has exactly 3 actions: Accept, Refuse, Request Modification | `PropositionSujetController.cls:154–199`; `responsibleProposals.js:49–53, 268–280` | **PASS** |
| 8 | Teacher & Responsible decisions stored independently | `Validation_Encadrant__c` (`line 514, 539`) vs `D_cision_responsable__c` (`line 569, 590, 610`) | **PASS** |
| 9 | Both approvals mandatory before final approval | `PropositionSujetService.cls:643–645` | **PASS** |
| 10 | `Sujet_PFE__c.Statut__c` becomes `'Réservé'` only after both approvals | `PropositionSujetService.cls:9, 647–649` | **PASS** |
| 11 | `PFE__c` created exactly once | `PropositionSujetService.cls:657–691` | **PASS** |
| 12 | Repeated approvals cannot create duplicate `PFE__c` | `findProposalForUpdate` (`FOR UPDATE`, `line 192`) + `findActivePfeForStudentOrSubject` (`lines 672–678`) | **PASS** |
| 13 | Existing Group PFE behavior remains compatible | `StudentPortalController.cls:114–137, 399–414`; `StudentPortalControllerTest.cls:4–87` | **PASS** |

---

## 5. Notification Security Findings

- **PASS (Low)** — Narrow `SYSTEM_MODE` insertion:
  - `ProposalAccessReader.insertNotification()` (`PropositionSujetService.cls:225–227`) executes `Database.insert(notif, AccessLevel.SYSTEM_MODE)`.
  - No unrelated DML operations in `ProposalAccessReader` (`insertProposal`, `updateProposal`, `insertFinalPfe`, `lines 213–223`) were converted to `AccessLevel.SYSTEM_MODE`.
  - Server-side authorization occurs before notification insertion (`enseignantRefuse` checks `getEnseignantCourant()` + `s.Encadrant__c == ens.Id` at `lines 530–538`; `responsable*` methods call `loadProposalForResponsible()` at `lines 693–713`).
  - Recipient is resolved server-side from `s.Etudiant_proposant__r.Utilisateur_Salesforce__c` (`lines 722–729`); no controller parameter accepts a recipient ID.
- **PASS (Low)** — Retrieval & mark-read isolation:
  - `PortalNotificationController.NotificationReader.findByUser()` (`lines 27–37`) uses `without sharing` + `Database.queryWithBinds(..., AccessLevel.SYSTEM_MODE)` scoped strictly to `WHERE Destinataire__c = :userId`.
  - `markAsRead()` (`lines 102–119`) and `markAllAsRead()` (`lines 125–138`) filter by `Destinataire__c = :UserInfo.getUserId()` and only modify `Lu__c = true`.
- **Critical Visibility Check (`Notification__c` `externalSharingModel = Private`):**
  - Source inspection of `PortalNotificationController.cls` (`lines 26–37, 77–96`) shows `getMyNotifications()` checks `Schema.sObjectType.Notification__c.isAccessible()` (`true` in `PFE_Student_Access` line `244`), queries `WHERE Destinataire__c = :userId` in `without sharing` + `AccessLevel.SYSTEM_MODE`, and applies `Security.stripInaccessible(AccessType.READABLE, raw)` (all fields are `readable=true` in `PFE_Student_Access` lines `79–112`).
  - **Status: NOT VERIFIED (Runtime)** — Source logic supports Student visibility despite `Private` external sharing, but live runtime retrieval by an external `CspLitePortal` Student user in `pfe-new-dev-edition` has not been executed. Required integration test: execute `enseignantRefuse()` as an external Teacher user, then call `PortalNotificationController.getMyNotifications()` and `markAsRead()` as the external Student user in the target Experience Cloud site.

---

## 6. Permission Set & CRUD/FLS Findings

### 6.1 `PFE_Student_Access.permissionset-meta.xml`
- **PASS** — `Sujet_PFE__c.Validation_Encadrant__c` (`lines 173–177`) and `Sujet_PFE__c.D_cision_responsable__c` (`lines 143–147`) are Read-only (`readable=true`, `editable=false`).
- **PASS** — `Notification__c` has `allowCreate=false`, `allowEdit=true`, `allowRead=true` (`lines 240–249`), and all content fields have `editable=false` except `Lu__c` (`lines 79–112`).
- **FAIL (Medium)** — Missing Read FLS on `Sujet_PFE__c` fields read by `getPropositionActiveEtudiant()` + `Security.stripInaccessible(AccessType.READABLE, ...)`:
  - `Sujet_PFE__c.Commentaire_responsable__c`, `Probl_matique_du_sujet__c`, `Statut__c`, `Encadrant__c`, `Date_de_proposition__c` are not listed in `PFE_Student_Access.permissionset-meta.xml` (`lines 143–177`). Unless granted by the Student's base profile, `stripInaccessible` will strip them at runtime.

### 6.2 `PFE_Teacher_Access.permissionset-meta.xml`
- **PASS** — `Notification__c` has `allowCreate=false` (`line 250`), `editable=false` on all content fields (`lines 57–90`, except `Lu__c`). `PropositionSujetController` (`line 16`) and `PFE__c` `allowCreate=true` (`line 260`) are present.

### 6.3 `PFE_Responsable_Access.permissionset-meta.xml`
- **FAIL (High)** — `Notification__c` has pre-existing `<allowCreate>true</allowCreate>` (`line 360`) and `<editable>true</editable>` on `Date_Notification__c`, `Lien_Record__c`, `Message__c`, `Titre__c`, `Type_Notification__c` (`lines 91–123`). This allows direct Notification creation/editing by Responsible portal users (unlike Student and Teacher). Note: `ResponsiblePortalController.cls:853` still checks `Schema.sObjectType.Notification__c.isCreateable()`, so removing `allowCreate` from `PFE_Responsable_Access` requires updating `ResponsiblePortalController` to system-mode notification insertion as well.

---

## 7. Student UI Findings (`c-student-pfe`)

- **PASS** — Create Subject Proposal, Active Proposal + independent `Validation_Encadrant__c` & `D_cision_responsable__c` badges, Responsible `Commentaire_responsable__c`, Modify & Resubmit (`isModificationRequested`), and Change Supervisor (`isSupervisorRefused`) are all inside `section="proposals"` (`studentPfe.html:77–308`, `studentPfe.js:206–421`).
- **PASS** — `section="assigned"` and `section="subjects"` remain intact (`studentPfe.html:45–75, 310–371`), loading/error/success states are handled, and zero `proposition_sujet__c` dependencies exist in `c-student-pfe`.

---

## 8. Teacher UI Findings (`c-teacher-supervision-requests`)

- **PASS** — Independent component (`teacherSupervisionRequests.html/.js/.js-meta.xml`) exposed for `lightningCommunity__Page` / `lightningCommunity__Default`, not embedded in Teacher Dashboard or `c-my-pfe-subjects`.
- **PASS** — Linked from `TEACHER_NAVIGATION` (`portalNavigationConfig.js:69–74`) as `Student Supervision Requests` (`Teacher_Supervision_Requests__c`).
- **PASS** — Only **Accept** and **Refuse** actions exist (`teacherSupervisionRequests.html:101–122`); refusal comments are passed to `enseignantRefuse(sujetId, commentaire)` and persisted in `Notification__c.Message__c`.

---

## 9. Responsible UI Findings (`c-responsible-proposals`)

- **PASS** — Individual PFE proposals from `Sujet_PFE__c` load via `PropositionSujetController.toutesPropositions` into `Pending Review` and `Reviewed` tabs while preserving `Approved Catalogue` (`responsibleProposals.js:49–53, 80–106, 158–178, 251–298`).
- **PASS** — Three Responsible decisions (`Accepté`, `Modification demandée`, `Refusé`) map to `responsableAccepte`, `responsableDemandeModification`, and `responsableRefuse`; track ownership is enforced server-side (`PropositionSujetService.loadProposalForResponsible`); `c-responsible-dashboard` and `c-responsible-analytics` are untouched.

---

## 10. Experience Cloud & Metadata Findings

- **PASS** — Route `Teacher_Supervision_Requests__c` (`urlPrefix: "student-supervision-requests"`, `activeViewId: "teacherSupervisionRequests"`, `pageAccess: "RequiresLogin"`) and view `teacherSupervisionRequests` (`c:teacherSupervisionRequests`) match `portalNavigationConfig.js:69–74` with no duplicate entries or missing components.

---

## 11. Test Evidence & Coverage

- **Verified Historical Outputs (from Phase 5B.3 execution):**
  - `npm run lint`: 0 errors.
  - `npm run test:unit`: 18/18 Jest suites, 44/44 tests passed (mocked Apex).
  - Apex Dry-Run (`0AfgK00000eEdLqSAK` on `pfe-new-dev-edition`): 12/12 tests passed (`PropositionSujetTest` + `StudentPortalControllerTest`); coverage: `PropositionSujetService` `82.6%` (`314/380`), `PropositionSujetController` `98.3%` (`117/119`), `StudentPortalController` `77.0%` (`151/196`).
- **Untested / Missing Scenarios:**
  - Live external-user (`CspLitePortal`) end-to-end runtime tests in `pfe-new-dev-edition` for Student, Teacher, and Responsible flows (including `PortalNotificationController.getMyNotifications()` visibility under `Private` external sharing).
  - `PropositionSujetTest.setupFixtures()` uses a dynamic `PermissionSet` rather than assigning `PFE_Student_Access` / `PFE_Teacher_Access` / `PFE_Responsable_Access` directly, so missing `PFE_Student_Access` FLS on `Commentaire_responsable__c` / `Probl_matique_du_sujet__c` / `Statut__c` was not caught by Apex unit tests.

---

## 12. Git & Change-Scope Findings

- **Individual PFE Modified Files (13 in `force-app/`):**
  - `StudentPortalController.cls`, `StudentPortalControllerTest.cls`
  - `portalNavigationConfig.js`, `portalSidebar/__tests__/portalSidebar.test.js`
  - `responsibleProposals.html`, `.js`, `.css`
  - `studentPfe.html`, `.js`, `.css`
  - `PFE_Responsable_Access.permissionset-meta.xml`, `PFE_Student_Access.permissionset-meta.xml`, `PFE_Teacher_Access.permissionset-meta.xml`
- **Newly Created Individual PFE Files:**
  - `PropositionSujetController.cls` (+ `-meta.xml`), `PropositionSujetService.cls` (+ `-meta.xml`), `PropositionSujetTest.cls` (+ `-meta.xml`)
  - `lwc/teacherSupervisionRequests/` (including `__tests__/teacherSupervisionRequests.test.js`)
  - `lwc/studentPfe/__tests__/`, `lwc/responsibleProposals/__tests__/`
  - `sfdc_cms__route/Teacher_Supervision_Requests__c/`, `sfdc_cms__view/teacherSupervisionRequests/`
- **Out-of-Scope / Exclude from Deployment:**
  - `M new/force-app/main/default/classes/PropositionSujetService.cls` (reference folder modification — do NOT deploy).
  - Markdown audit/fix reports (`INDIVIDUAL_PFE_PHASE5B*.md`).

---

## 13. Deployment Dependencies

All of the following must be deployed together (followed by Experience Cloud site publication for the new Teacher route/view/LWC):
- Apex: `PropositionSujetService`, `PropositionSujetController`, `PropositionSujetTest`, `StudentPortalController`, `StudentPortalControllerTest`
- LWC: `studentPfe`, `teacherSupervisionRequests`, `responsibleProposals`, `portalNavigationConfig`
- Experience Cloud (`Plateforme_PFE1`): route `Teacher_Supervision_Requests__c`, view `teacherSupervisionRequests`
- Permission Sets: `PFE_Student_Access`, `PFE_Teacher_Access`, `PFE_Responsable_Access`

---

## 14. Remaining Risks & Blockers

1. **Medium (FLS):** `PFE_Student_Access.permissionset-meta.xml` lacks Read FLS for `Sujet_PFE__c.Commentaire_responsable__c`, `Probl_matique_du_sujet__c`, `Statut__c`, `Encadrant__c`, and `Date_de_proposition__c`.
2. **High (Least Privilege):** `PFE_Responsable_Access.permissionset-meta.xml` still grants `Notification__c` `allowCreate=true` and `editable=true` on content fields.
3. **NOT VERIFIED (Runtime):** External `CspLitePortal` Student retrieval of system-mode `Notification__c` records under `Private` external sharing has not been tested in the live site.

---

## 15. Final Deployment Readiness Verdict

**READY AFTER SPECIFIC FIXES**
