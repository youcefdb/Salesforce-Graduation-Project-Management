# Phase 5B.2 — Targeted Bug Fixes & Local Verification Report

## 1. Bug A — Student Change Supervisor After Teacher Refusal

### Root Cause
In `force-app/main/default/classes/PropositionSujetService.cls`:
- `enseignantRefuse()` (lines `539–540`) sets `Validation_Encadrant__c = 'Refusé'` and `Statut__c = 'Refusé'`.
- `findActiveStudentProposal()` (lines `100–106`) previously filtered `Statut__c != :STATUT_REFUSE`, which excluded Teacher-refused proposals from `etudiantDashboard()`. As a result, `propositionActive` was returned as `null`, making the Change Supervisor panel in `studentPfe.html` unreachable.

### Correction Applied
Updated `PropositionSujetService.findActiveStudentProposal(Id studentId)` (`force-app/main/default/classes/PropositionSujetService.cls`, lines `100–106`):
```apex
WHERE
  Etudiant_proposant__c = :studentId
  AND Type_de_proposition__c = :TYPE_ETUDIANT
  AND D_cision_responsable__c != :DECISION_REFUSE
  AND (Statut__c != :STATUT_REFUSE
  OR Validation_Encadrant__c = :VALIDATION_REFUSE)
ORDER BY CreatedDate DESC
```
- A Teacher-refused proposal remains retrievable by its student as long as the Responsible has not refused it (`D_cision_responsable__c != 'Refusé'`).
- A Responsible-rejected proposal (`D_cision_responsable__c = 'Refusé'`) is excluded and not treated as active.
- The single-active-proposal restriction remains enforced while awaiting supervisor change or a new supervisor's decision.

---

## 2. Bug B — Teacher Refusal Comment Persistence

### Root Cause
In `PropositionSujetService.enseignantRefuse(Id sujetId, String commentaire)` (`force-app/main/default/classes/PropositionSujetService.cls`, lines `546–551`), `commentaire` was ignored and a hardcoded message (`'L\'enseignant a refusé votre demande d\'encadrement.'`) was passed to `notifyStudentDecision()`.

### Correction Applied
Updated `PropositionSujetService.enseignantRefuse()` (`force-app/main/default/classes/PropositionSujetService.cls`, lines `548–556`):
```apex
String refusalMessage = String.isBlank(commentaire)
  ? 'L\'enseignant a refusé votre demande d\'encadrement.'
  : commentaire.trim();
notifyStudentDecision(
  s,
  'Demande d\'encadrement refusée',
  refusalMessage,
  reader
);
```
- Non-blank comments are passed to `notifyStudentDecision()` as `Notification__c.Message__c`.
- Blank comments preserve the existing default refusal message.

---

## 3. Exact Modified Files
- `force-app/main/default/classes/PropositionSujetService.cls` (lines `100–106`, `548–556`)
- `force-app/main/default/classes/PropositionSujetTest.cls` (added `testTeacherRefusalDashboardAndSupervisorChangeSequence` and `testTeacherRefusalNotificationCommentAndResponsibleRejection`, lines `625–769`)

No Permission Sets, `StudentPortalController`, Responsible Portal, Teacher navigation/route metadata, or LWC files were modified.

---

## 4. Tests Added (`PropositionSujetTest.cls`)
1. `testTeacherRefusalDashboardAndSupervisorChangeSequence`:
   - Creates a student proposal, executes `enseignantRefuse()`, calls `etudiantDashboard()` as the student, verifies `propositionActive` is returned with `Validation_Encadrant__c = 'Refusé'`, verifies duplicate creation is blocked, calls `changerEnseignant()`, verifies only 1 `Sujet_PFE__c` record exists and is reset to `'En attente'`, and verifies duplicate creation remains blocked.
2. `testTeacherRefusalNotificationCommentAndResponsibleRejection`:
   - Verifies non-blank Teacher refusal comment reaches `Notification__c.Message__c`, blank comment falls back to `'L\'enseignant a refusé votre demande d\'encadrement.'`, and Responsible rejection (`responsableRefuse()`) causes `etudiantDashboard()` to return `propositionActive = null`.

---

## 5. Local Verification & Apex Dry-Run Validation Results

### ESLint & LWC Jest
- `npm run lint`: **Passed** (0 errors).
- `npm run test:unit`: **Passed** — **18/18 suites passed, 44/44 tests passed**.

### Apex Dry-Run Validation (`pfe-new-dev-edition`)
- **Validation ID:** `0AfgK00000eEQ22SAG`
- **Status:** **Failed** (`12` tests run, `10` passed, `2` failed)
- **Passed (10/12):**
  - All 8 pre-existing tests in `PropositionSujetTest`
  - Both tests in `StudentPortalControllerTest` (`testStudentDashboardAndPfeData`, `testIndividualPfeCompatibility`)
- **Failed (2/12 — both newly added tests):**
  1. `PropositionSujetTest.testTeacherRefusalDashboardAndSupervisorChangeSequence` (line `647`):
     `System.SObjectException: SObject row was retrieved via SOQL without querying the requested field: Sujet_PFE__c.Validation_Encadrant__c`
     - **Diagnosis:** `getPropositionActiveEtudiant()` runs `Security.stripInaccessible(AccessType.READABLE, lst)`. In `PropositionSujetTest.setupFixtures()`, the dynamic `PermissionSet` (`Test_IndPfe_...`) grants `ObjectPermissions` only without `FieldPermissions` on `Sujet_PFE__c.Validation_Encadrant__c` / `D_cision_responsable__c` (and `PFE_Student_Access.permissionset-meta.xml` also lacks FLS on `Validation_Encadrant__c`). Thus `stripInaccessible` strips `Validation_Encadrant__c` from the returned `SObject`.
  2. `PropositionSujetTest.testTeacherRefusalNotificationCommentAndResponsibleRejection` (line `718`):
     `System.AssertException: Assertion Failed: Expected: 1, Actual: 0` (querying `Notification__c`)
     - **Diagnosis:** `PropositionSujetService.notifyStudentDecision()` (line `722`) checks `if (!Schema.sObjectType.Notification__c.isCreateable() ...) return;`. Neither `PropositionSujetTest.setupFixtures()` nor `PFE_Teacher_Access.permissionset-meta.xml` (`<allowCreate>false</allowCreate>` on `Notification__c`, line `250`) grants `Notification__c` Create permission. Consequently, `notifyStudentDecision()` exits early and creates 0 `Notification__c` records.
- **Code Coverage:**
  - `StudentPortalController`: `151/196` (`77.0%`)
  - `PropositionSujetService`: `302/381` (`79.3%`)
  - `PropositionSujetController`: `117/119` (`98.3%`)

---

## 6. Approved Business Rules & Deployment Status
- **Approved business rules unchanged:** `STATUT_RESERVE = 'Réservé'` and dual-approval (`Validation_Encadrant__c = 'Approuvé'` + `D_cision_responsable__c = 'Accepté'`) remain intact.
- **No deployment or publication occurred:** All changes remain local only.

---

## 7. Remaining Limitations (Permission Set Approval Required)
1. **Teacher Refusal Notification Creation:** `PFE_Teacher_Access.permissionset-meta.xml` (line `250`) currently sets `<allowCreate>false</allowCreate>` on `Notification__c` (and `PFE_Responsable_Access.permissionset-meta.xml` line `370` also has `<allowCreate>false</allowCreate>` on `Notification__c`). While `Schema.sObjectType.Notification__c.isCreateable()` is enforced in `notifyStudentDecision()`, Teacher/Responsible refusal notifications cannot be created for portal users without granting `Notification__c` Create permission (or refactoring notification creation with explicit approval).
2. **Student FLS on Decision Fields:** `PFE_Student_Access.permissionset-meta.xml` is missing Read FLS on `Sujet_PFE__c.Validation_Encadrant__c`, causing `Security.stripInaccessible(AccessType.READABLE, ...)` in `getPropositionActiveEtudiant()` to strip `Validation_Encadrant__c` for Students. Permission Set updates require explicit approval per scope rules.
