# Salesforce deployment readiness

## Verdict

**EXPERIENCE CLOUD LIVE; APEX VALIDATION BLOCKED**

Core metadata was deployed non-destructively to the authorized Developer Edition with `NoTestRun` (Deploy ID `0AfgK00000dnRtSSAU`, 311/311 components). The Experience Cloud site is live and published per the project owner’s latest deployment status. Apex validation is currently blocked: the latest executed target-org RunLocalTests suite has 24 failures out of 60, 43% test-run coverage, and 36% org-wide coverage. See the dated Apex investigation below for exact results. No deployment was performed during the Apex investigation.

## Target organization

Validated explicitly against alias `pfe-new-dev-edition`:

- Org ID: `00DgK00000jl8MnUAI`
- Edition: Developer Edition; not a sandbox
- Username: `youcefdabouz013@gmail.com`
- Instance: `CAN96` (`https://orgfarm-75de77f6fd-dev-ed.develop.my.salesforce.com`)
- API version: 68.0
- CLI status: Connected
- Active target `System Administrator` user: `youcefdabouz013@gmail.com`

The org has available external/community license SKUs, including Customer Community, Customer Community Plus, Customer Community Login, Customer Community Plus Login, External Apps Login, and portal-manager licenses. This establishes license availability only; PFE-specific user creation and site licensing still require configuration. No Network or PFE custom objects are currently present. The org has 44 profiles; relevant available profiles include System Administrator, Standard User, Customer Community User, Customer Community Plus User, Customer Community Login User, Customer Community Plus Login User, Customer Portal Manager profiles, and External Apps Login User. Experience Cloud domain/site readiness was not confirmed by the discovery results.

The target contains no PFE permission sets or permission set groups. It has an `Experience_Profile_Manager` permission set. It also has the Developer Edition managed package (`devedapp`, version `0.9.0.2`); repository search found no PFE dependency on that namespace.

## Experience Builder missing view

Two files for `studentCatalogue` are zero bytes:

- `force-app/main/default/digitalExperiences/site/Plateforme_PFE1/sfdc_cms__view/studentCatalogue/_meta.json`
- `force-app/main/default/digitalExperiences/site/Plateforme_PFE1/sfdc_cms__view/studentCatalogue/content.json`

The expected `_meta.json` is the view descriptor (API name, `sfdc_cms__view` type, and `views` path). `content.json` is the Builder view definition, including its page/component layout and URL name. Git history shows both were already empty in commit `6800bd9`; no matching component or route was found elsewhere in the project. Their original page implementation cannot be recovered, so no content was invented. The existing student catalogue functionality is available through the complete `studentPfe` view (`Student_PFE__c` route). The two empty files remain in the workspace and are excluded from Salesforce source operations by `.forceignore`. If a distinct catalogue route is required, author the page in Experience Builder after the destination site is configured.

## Network profiles, email, and Site users

The eight prior Network profile membership entries were reviewed against the connected target. Six nonexistent profiles were removed locally because the Network already contains role-specific PFE permission-set memberships; the existing external-app and administrator entries were changed to the actual target profile names. This preserves the defined PFE permission-set membership while avoiding nonexistent old-org profiles. The eight prior entries were:

| Old profile reference      | Target finding                    | Safe mapping status                                                  |
| -------------------------- | --------------------------------- | -------------------------------------------------------------------- |
| `admin`                    | `System Administrator` exists     | Candidate only; owner must confirm membership intent and permissions |
| `enseignant`               | No matching PFE profile           | Unresolved; preserve role separation and configure equivalent access |
| `enseignant ext`           | No matching PFE profile           | Unresolved; confirm external license and access                      |
| `responsablepfe`           | No matching PFE profile           | Unresolved; preserve responsible-role access                         |
| `external apps login user` | `External Apps Login User` exists | Name match only; confirm license and required access                 |
| `etudiant ext`             | No matching PFE profile           | Unresolved; confirm external license and access                      |
| `platformportal`           | No matching PFE profile           | Unresolved; confirm whether this old membership is still required    |
| `responsablepfe_ext`       | No matching PFE profile           | Unresolved; preserve responsible external access                     |

There are **zero Profile metadata files** in the source tree, despite the supplied task referring to 53. The Network also names four locally included PFE permission sets, none currently exists in the target. The profile references cannot be safely substituted until target access and permission design is approved. The target currently has no PFE permission set groups either.

`khiri.kamarmanel13@gmail.com` is the desired notification inbox, not a sender setting. The app stores notification rows against `Notification__c.Destinataire__c` (a Salesforce user lookup); it does not route them to that email address, and no code references the supplied inbox. The Network sender is a separate configuration (`Network.emailSenderAddress`), which remains the prior old-org value `meriem2026@yahoo.com` because no replacement sender was authorized. The target query found no OrgWideEmailAddress entry for the supplied inbox; no claim is made that it is verified or eligible as a sender. To receive app notices by email, the project needs an owner-approved recipient email field/routing design; Network email is for Salesforce-generated Network messages, not this custom notification recipient.

The previous Site usernames were old-org-specific. Based on target queries, the active authenticated System Administrator `youcefdabouz013@gmail.com` has the Salesforce license and Modify All Data permission; local `siteAdmin` and guest owner now reference this user. This is a defensible target-compatible owner for guest-created records in this Developer Edition. Backups are in `deployment/backups/`.

`Network.status` is `Live` in source. Preserve Network/site functionality; resolve the membership, sender, and Site username references before validating this package. Salesforce documents the Network sender and site administrator/guest owner semantics in [Network metadata](https://developer.salesforce.com/docs/platform/api-metadata/references/meta-types/metadata-network.html) and [CustomSite metadata](https://developer.salesforce.com/docs/platform/api-metadata/references/meta-types/metadata-customsite.html).

## Core manifest and package dependencies

`manifest/package.xml` targets API 68.0 and includes wildcard Apex classes, Apex triggers, and Lightning component bundles; all 22 local PFE custom objects; 11 named application flows; 22 custom-object layouts; five permission sets; three permission set groups; `portalLogo`; and `PFE_Subject_Decision`. The source tree has no Profile metadata and no standard-object customization files, so there are no local standard-object customizations omitted from this manifest. No `(hidden)` source files or `devedapp` namespace dependencies were found in the deployable source. The Developer Edition package installed in the target is unrelated based on current source references.

The first target dry-run caught malformed `<flow>` permission values in `PFE_Responsable_Access`; those entries now name `Create_Portal_Notification` and `Proposition_Sujet_PFE_Enseignant` exactly, with the trailing semicolons and whitespace removed. The initial component staging error was resolved; all 311 core components now stage successfully before tests fail.

## LWC Jest and ESLint

- Jest: **15 suites passed, 35 tests passed**.
- ESLint: **passed**, including the prior two `portalLayout.js` errors.
- Existing assertions were retained; selector/wire fixtures, async test timing, a missing Community base-path Jest stub, and the confirmation test were corrected in the prior preparation.

## Apex test inspection and target dry-run

The project contains 26 Apex test classes; 13 use `SeeAllData=true`. These tests rely on existing Site/Network runtime configuration, login and self-registration settings, an existing portal user in `MyProfilePageControllerTest`, or org user context. Other tests depend on named standard/PFE profiles, external-user licensing, assigned permission sets/groups, and usable object/field permissions. Specifically, `TeacherPortalControllerTest` and `PortalProvisioningE2ETest` query profile `responsablePFE`; the target has no such profile. `PortalProvisioningAudit` also identifies portal roles partly by old profile names (`Etudiant EXT`, `Enseignant EXT`, `responsablePFE_EXT`, and `responsablePFE`). Do not claim org-independent test results for these classes.

Core deployment preview (`sf project deploy preview --manifest manifest/package.xml --target-org pfe-new-dev-edition`) could not run because this Developer Edition has no source tracking (`NonSourceTrackedOrgError`). After the failed test validation, Core metadata was deployed using the nonproduction `NoTestRun` strategy. Deploy ID: `0AfgK00000dnRtSSAU`; status Succeeded, 311/311 components, tests skipped. This is deployment evidence, not a passing Apex test result.

Core dry-run (`sf project deploy start --manifest manifest/package.xml --target-org pfe-new-dev-edition --dry-run --test-level RunLocalTests --wait 60`) staged **311/311 components**. The first run found malformed Flow values in `PFE_Responsable_Access`; the semicolon/whitespace was removed without changing the two flow permission names. The second run then staged all components and executed 60 Apex tests: **39 passed, 21 failed**, with average coverage **42%**. The errors include:

- Missing `responsablePFE` profile in `TeacherPortalControllerTest` and three provisioning tests.
- Missing field access/field behavior in PFE test records and failures from the target user’s current permissions.
- Role-resolution tests receiving `internal_admin` because test users inherit the current administrator profile.
- Relationship query-field access errors in `ResponsiblePortalController` and `StudentPortalController` tests.
- A `PortalProvisioningAudit` SOQL bind error (`tmpVar1`). A source change replaced map-derived and inline bind expressions with explicit local collections. The follow-up dry-run still failed at `PortalProvisioningAudit.runScanAndRepair` with `Variable does not exist: tmpVar1` (reported at line 111), so this issue remains unresolved and needs targeted Apex investigation. The 21-test failure set and 42% coverage remained unchanged.

The 21 failing test methods were: `TeacherPortalControllerTest.testCreateSubjectAsResponsableUser`, `ResponsiblePortalControllerTest.testDashboardAndDecisionWorkflow`, all three `PortalProvisioningE2ETest.testEndToEnd_*` role variants, `TeacherPortalControllerTest.testGetProposalsAndProjects`, three `ResponsibleProfileControllerTest` methods, `StudentProfileControllerTest.testGetStudentProfile_MasterStudent`, `TeacherDashboardControllerTest.testGetTeacherDashboardData_MissingTeacherHandledGracefully`, two `ResponsibleSubjectsControllerTest` methods, four `PortalContextControllerTest` methods, `PortalProvisioningAuditTest.testRunScanAndRepairAsAdmin`, `StudentPortalControllerTest.testStudentDashboardAndPfeData`, and `MyPFESubjectsControllerTest.testTeacherOwnershipAndArchiveIsolation`.

These failures are not treated as passed, and no assertions were removed or weakened. Apex tests must be rerun after target profile, permission set/group, and object/field access configuration is prepared. The test results from this Developer Edition do not establish readiness of a production destination.

## Experience Cloud deployment gate

`manifest/experience-package.xml` includes Network, CustomSite, and DigitalExperienceBundle metadata. Experience preview and dry-run were **not run** because the required settings are not confirmed: the sender address is not verified in the target; six Network memberships have no equivalent target profile; the Site admin username is old-org-specific; and the guest record owner is unknown. The target has no Network/site and no PFE permission sets/groups. Do not create or publish the site as part of this validation.

## Final local validation

- Jest: 15/15 suites, 35/35 tests passed.
- ESLint: passed.
- Salesforce source conversion: passed after the latest Apex source edit.
- XML: 792 metadata/manifest XML files parsed successfully.
- Experience JSON: 112 files found; all non-empty Experience JSON parsed successfully. The two empty orphan view files remain ignored. All 14 custom LWC component references found in the 56 Experience route/view JSON files resolve to local LWC bundles; no missing component bundles were found.
- Core manifest conversion and Experience manifest conversion passed again after the latest Apex source edits.

## Required manual configuration and deployment order

1. In Salesforce Setup, confirm Experience Cloud is available, configure the domain, and enable the required site features.
2. Verify `khiri.kamarmanel13@gmail.com` as a Salesforce Network sender before the first Network/site deployment.
3. Confirm a target Site administrator (the active System Administrator is a candidate) and an approved least-privilege guest record owner.
4. Define target profile/license mappings for all Network memberships, with PFE role separation and equivalent object/field/Apex/tab/app access. Confirm whether each old membership is still needed.
5. Deploy core objects, Apex, flows, permission sets/groups, and related app metadata; resolve test failures and reach Salesforce coverage requirements.
6. Re-run core validation. Then validate Experience metadata after all profile, sender, site-user, and domain settings are confirmed.
7. Deploy Network/Site/Experience metadata only after approval; activate/publish the site only as a separately approved step; run post-deployment user/access checks.

Suggested commands for future validation (no Experience deployment performed):

```bash
sf project deploy preview --manifest manifest/package.xml --target-org pfe-new-dev-edition
sf project deploy start --manifest manifest/package.xml --target-org pfe-new-dev-edition --dry-run --test-level RunLocalTests --wait 60
sf project deploy preview --manifest manifest/experience-package.xml --target-org pfe-new-dev-edition
sf project deploy start --manifest manifest/experience-package.xml --target-org pfe-new-dev-edition --dry-run --test-level RunLocalTests --wait 60
```

The core preview is unavailable on this target because source tracking is disabled; a failed source-tracking preview should not be mistaken for a deployment validation. The latest core dry-run (Deploy ID `0AfgK00000dnXPNSA2`) completed staging 311/311 components but failed its tests: 39 passed, 21 failed, average coverage 42%.

## Notification delivery findings (follow-up)

- `Notification__c.Destinataire__c` is an optional lookup to `User` (`referenceTo=User`, `deleteConstraint=SetNull`). Consumers resolve the current user with `UserInfo.getUserId()` and query only rows whose `Destinataire__c` equals that user ID.
- Creation paths found: `Create_Portal_Notification` autolaunched Flow inserts a custom notification; `ResponsiblePortalController` inserts a row for the proposal recipient resolved by that controller; `PortalProvisioningService.notifyAdminsOfFailure` inserts rows for active users with the `System Administrator` profile. Tests and admin/setup routines also insert rows as test data.
- Delivery is through the in-app custom `Notification__c` feed rendered by `PortalNotificationController` and dashboard controllers. `PortalNotificationController` additionally fetches Salesforce Custom Notifications through the Connect REST notifications endpoint. The code search found no `Messaging.sendEmail`, `Messaging.SingleEmailMessage`, or email dispatch for these custom rows. The custom notification type metadata exists, but `Notification__c` insertion itself does not send email or Salesforce Custom Notifications.
- A row is addressed by Salesforce User ID, not email. `User.Email` does not affect lookup, display, or delivery of these custom rows. To have the intended user receive app rows, the relevant creator must set `Destinataire__c` to that user's ID. To use `khiri.kamarmanel13@gmail.com`, an approved user account must have that `User.Email`, and the creator must resolve that user and assign their ID; no current project configuration routes all notifications to that address. This requires deciding which user/notification categories should receive them. No such routing change was made.
- `Network.emailSenderAddress` remains `meriem2026@yahoo.com` in source and was not changed in this investigation. It is independent from the desired inbox. The target query returned no matching `OrgWideEmailAddress` for `khiri.kamarmanel13@gmail.com`; no verification or eligibility is claimed.
- The target has active profiles named `System Administrator`, `Standard User`, external/community user profiles, and others listed in the target discovery above; it has no PFE role profiles. Profile name similarity alone is insufficient to map six PFE memberships without permission/FLS equivalence evidence. Old `CustomSite` usernames remain unassigned because no approved mapping was established.

No Apex tests were rerun during the deployment follow-up. Latest Salesforce test evidence remains 39/60 passing, 21/60 failing, 42% average coverage. The Core deployment was authorized and succeeded with tests skipped. No Experience metadata was deployed; all source changes made before that deployment were preserved.

## Latest Experience deployment attempt

Target discovery confirms three active internal System Administrator users, including the authenticated target user `youcefdabouz013@gmail.com` with Salesforce license and `PermissionsModifyAllData=true`. The org has no existing Site or Network. External/community license SKUs have availability, but no external users exist. `CustomSite.siteType` is `ChatterNetwork`; the bundle source is a DigitalExperienceBundle in `digitalExperiences/site/Plateforme_PFE1`.

Local backups created before edits: `deployment/backups/Plateforme_PFE.site-meta.xml.pre-experience` and `deployment/backups/Plateforme PFE.network-meta.xml.pre-experience`. Local metadata changes: Site admin and guest owner set to the authenticated active administrator; the six unmatched profile entries removed from Network while retaining the PFE permission sets; `admin` and `external apps login user` normalized to actual target profile names. Network sender was not changed.

Experience preview is unavailable because this org has no source tracking. Experience dry-run (`0AfgK00000dnaLdSAI`) failed without changing the org: Network error `In field: PicassoSite - no SiteDotCom named Plateforme_PFE1 found`; CustomSite error `In field: Name - no Network named Plateforme PFE found`. The manifest dry-run processed only the two Network/CustomSite components; the expected DigitalExperienceBundle was not included in the validation job. This is a metadata dependency/order/manifest issue and must be resolved before actual site deployment. No site URL or publication status can be reported.

## Architecture diagnosis and latest source-directory dry-run

The site source is Enhanced LWR, not Aura or traditional LWR: `digitalExperiences/site/Plateforme_PFE1/Plateforme_PFE1.digitalExperience-meta.xml` is a DigitalExperienceBundle component, the workspace contains `sfdc_cms__*` Enhanced LWR content types and a Build Your Own LWR branding set, and the Salesforce documentation requires DigitalExperienceBundle plus DigitalExperienceConfig for Enhanced LWR. The project has `digitalExperiences/` but initially had no `digitalExperienceConfigs/`, no ExperienceBundle, and no `siteDotComSites/`. Salesforce documentation states SiteDotCom is not the deployment type for Enhanced LWR.

The previous manifest validation omitted DigitalExperienceBundle because `sf project convert source --manifest manifest/experience-package.xml` converted only Network and CustomSite (observed output contained only `networks/` and `sites/`). Salesforce docs designate Enhanced LWR deployment through SFDX source commands; the subsequent source-directory dry-run included 59 components, including DigitalExperienceBundle and DigitalExperienceConfig. The manifest now lists all four required types: Network, CustomSite, DigitalExperienceBundle, and DigitalExperienceConfig.

Before edits, backups were made under `deployment/backups/`. Evidence-based changes: removed stale `<picassoSite>Plateforme_PFE1</picassoSite>` (the obsolete SiteDotCom dependency); aligned the Enhanced LWR bundle label with Network name `Plateforme PFE`; added DigitalExperienceConfig `Plateforme_PFE1` using existing Network URL prefix `plateformePfevforcesite` and workspace `site/Plateforme_PFE1`; updated the manifest. The prior source-directory dry-run then reported: (1) Network profile `System Administrator` unresolved by metadata deployment; (2) DigitalExperienceConfig rejected because target/source site types must match and target site must be upgraded to Enhanced LWR; (3) `newsDetail` failed because `sfdc_cms__news` content type is unavailable. Deploy ID `0AfgK00000dnbETSAY`, 56/59 components, failed. No site was created or published.

The first two failures require target/setup or membership configuration. The third requires investigation of whether the target supports the source News module or whether that page depends on CMS functionality absent from this target. The project architecture and component source are not sufficient evidence to delete that page or replace its behavior. The target still has no Network/Site records. Experience deployment and publication remain blocked.

## Final Enhanced LWR follow-up (target state after CLI site creation)

Before site creation, target queries confirmed no Site or Network records, so there was no pre-existing non-enhanced site to upgrade. `sf community template list` confirmed `Build Your Own (LWR)` is available. Under the user's explicit authorization to create the needed site, CLI job `08PgK00001VwA4kUAF` completed successfully for name `Plateforme PFE`, path argument `plateformePfevforcesite`, template Build Your Own (LWR), authenticated access. The operation created target Network `0DBgK000002jfkDWAQ` (`Plateforme PFE`, UnderConstruction) and two Site rows:

- `Plateforme_PFE`, SiteType `ChatterNetwork`, Active, prefix `plateformePfevforcesitevforcesite`.
- `Plateforme_PFE1`, SiteType `ChatterNetworkPicasso`, Active, prefix `plateformePfe`.

Both rows have AdminId and GuestRecordDefaultOwnerId set to authenticated active admin `005gK0000BFEcW7QQL`. No site was published. The created target URL prefix does not match source prefix; this mismatch requires resolution because existing routes use the source path. Do not silently change either URL.

After creation, source-directory dry-run `0AfgK00000dneQrSAI` included the Enhanced LWR content and configuration (59 components), passed the previous Network profile-reference error and the prior target type mismatch, but failed DigitalExperienceConfig because `urlPathPrefix` is invalid for the target. The earlier error for `newsDetail` (`sfdc_cms__news` content type unavailable) was not shown in this subsequent run, but this does not establish the News route is deployed or functional. DigitalExperienceConfig `Plateforme_PFE1` now exists in target as a result of site creation; DigitalExperienceBundle `site/Plateforme_PFE1` is also present in metadata listing.

A focused Network-only dry-run before site creation failed because it requires CustomSite `Plateforme_PFE`; it did not isolate a profile-specific validation. In the full dry-run after the profile entries were removed, no profile resolution error remained. Four PFE permission-set memberships are retained in source. CMS currently exposes only an `Asset Library` ContentWorkspace, no CMS workspace/content record was found by the attempted queries, and no authoritative evidence confirms `sfdc_cms__news` support or a configured news channel. Experience deployment remains blocked on URL-prefix alignment and target CMS/news support. No Experience metadata deployment or publication has occurred; no live URL is available.

## URL reconciliation, Experience deployment, and publication (2026-12-14)

Source inspection confirmed `DigitalExperienceConfig`, `Network`, and `CustomSite` initially carried the same source prefix `plateformePfevforcesite`; the source also had hardcoded Apex links with that prefix. Target Sites were not guessed by display label alone: `Plateforme_PFE1` is the `ChatterNetworkPicasso` Experience Builder row, and `Plateforme_PFE` is the `ChatterNetwork` Community/CustomSite row. Before final reconciliation both target URL fields differed: the Builder row had `plateformePfe`, and the Community row had `plateformePfevforcesitevforcesite`. The published enhanced site uses the Builder prefix `plateformePfe`; the Community login endpoint redirects through its generated `vforcesite` path. Source DigitalExperienceConfig, Network, and CustomSite now consistently use `plateformePfe`. The two proposal notification links in `ResponsiblePortalController` were updated to that prefix. Other LWC navigation is site-relative and required no prefix edits.

Backups for this reconciliation are in `deployment/backups/url-prefix/`. Source conversion passed with no warnings. The full source-directory Enhanced LWR dry-run passed **60/60 components**, Deploy ID `0AfgK00000dnh8bSAA` (tests skipped). A focused Network/CustomSite dry-run using profile metadata API name `Admin` passed **2/2**, ID `0AfgK00000dnimDSAQ`; the standard profile UI label `System Administrator` had failed metadata resolution. PFE permission-set memberships remain in Network metadata. The Network and CustomSite update deployed successfully as `0AfgK00000dniuHSAQ` (2/2, tests skipped). The complete Enhanced LWR source deployment succeeded as `0AfgK00000dnhVBSAY` (60/60, tests skipped). No Core redeployment occurred.

Publish command `sf community publish --name 'Plateforme PFE' --target-org pfe-new-dev-edition` returned status Live and URL `https://orgfarm-75de77f6fd-dev-ed.develop.my.site.com/plateformePfevforcesitevforcesite`; publish job `08PgK00001VwVEFUA3` completed without error. Target Network is Live, and both Site rows are Active with URL prefix `plateformePfe`. The Enhanced LWR public Builder route is `https://orgfarm-75de77f6fd-dev-ed.develop.my.site.com/plateformePfe/`; unauthenticated requests redirect to the login endpoint at the generated Community `vforcesite` path. HTTP checks for root, login, student `student-pfe`, teacher `my-pfe-subjects` and `my-supervised-projects`, and News `News_Detail__c` all returned HTTP 200 after login redirects. These checks confirm routing/login response, not successful authenticated portal operation; no external student/teacher/responsible test users were created.

Branding verification is partial: the deployed bundle uses the Build Your Own LWR branding set and existing `portalLogo` asset, but source `mainAppPage` still has the generic HTML title `Welcome to LWC Communities!`; the exact text `The Missing Piece` is not present in the digital experience bundle. No additional branding changes were made during URL reconciliation. Verify/update the displayed branding title in Experience Builder before claiming the full brand requirement is met.

## HTML document title update (2026-12-14)

The generic title was in `force-app/main/default/digitalExperiences/site/Plateforme_PFE1/sfdc_cms__appPage/mainAppPage/content.json`, inside `contentBody.headMarkup`. The only content change is `<title>The Missing Piece | Academic Portal</title>`. A pre-change copy is at `deployment/backups/document-title/mainAppPage.content.json.before-title`.

Focused Enhanced LWR dry-run succeeded (`0AfgK00000dnh0YSAQ`, 1 DigitalExperience app-page component); the single app-page component deployed successfully (`0AfgK00000dnLw6SAE`). Publish completed with status Live, job `08PgK00001Vvl2VUAR`. The public unauthenticated root URL redirects to Salesforce’s standard login document; its observed document title is `Login | Plateforme PFE`. Therefore the unauthenticated browser response does not expose the app-page title. The source of the authenticated app shell now contains the requested exact title, and it was included in the successful DigitalExperience deployment, but browser-level verification of the authenticated app shell was unavailable without an authenticated site user. No header, logo, site branding, routes, or business logic was changed.

## Apex reliability investigation — authoritative baseline (2026-12-14)

This section supersedes the older Apex counts above for the latest executed run. The Apex test run was executed against connected alias `pfe-new-dev-edition` (org `00DgK00000jl8MnUAI`, username `youcefdabouz013@gmail.com`) using `RunLocalTests` and code coverage. Test Run ID: `707gK00001DTWn8`. No deploy or metadata validation occurred.

### Baseline results

- Tests: **36 passed, 24 failed, 60 total** (60% pass rate).
- Test-run coverage: **43%** (967/2245 lines).
- Target org-wide coverage: **36%**.
- This is an executed Salesforce result, not a result for un-deployed local edits.

### Individual failures and root-cause assessment

The exact method, exception/assertion message, and stack location below are copied from the CLI result. “Assessment” identifies the evidence-based leading cause; cases marked unresolved require additional target permission/schema evidence or execution of candidate fixes.

#### `ResponsibleProfileControllerTest.testGetResponsibleProfile_FullDataWithMultipleDepartments`

- Result: `System.DmlException: Operation failed due to fields being inaccessible on Sobject Responsable_c__c, check errors on Exception or Result!`
- Stack: `Class.ResponsibleProfileControllerTest.testGetResponsibleProfile_FullDataWithMultipleDepartments: line 64, column 1`
- Assessment: Test fixture DML is rejected by target-org field access during setup (test line 64/140/169); likely permission/FLS or user-mode trigger behavior, not yet isolated to a production defect.

#### `ResponsibleProfileControllerTest.testGetResponsibleProfile_TeacherWithoutDepartmentsAndDuplicates`

- Result: `System.DmlException: Operation failed due to fields being inaccessible on Sobject Responsable_c__c, check errors on Exception or Result!`
- Stack: `Class.ResponsibleProfileControllerTest.testGetResponsibleProfile_TeacherWithoutDepartmentsAndDuplicates: line 140, column 1`
- Assessment: Test fixture DML is rejected by target-org field access during setup (test line 64/140/169); likely permission/FLS or user-mode trigger behavior, not yet isolated to a production defect.

#### `ResponsibleProfileControllerTest.testGetResponsibleProfile_UserIsolation`

- Result: `System.DmlException: Operation failed due to fields being inaccessible on Sobject Responsable_c__c, check errors on Exception or Result!`
- Stack: `Class.ResponsibleProfileControllerTest.testGetResponsibleProfile_UserIsolation: line 169, column 1`
- Assessment: Test fixture DML is rejected by target-org field access during setup (test line 64/140/169); likely permission/FLS or user-mode trigger behavior, not yet isolated to a production defect.

#### `ResponsiblePortalControllerTest.testDashboardAndDecisionWorkflow`

- Result: `System.SObjectException: SObject row was retrieved via SOQL without querying the requested field: proposition_sujet__c.Enseignant__r`
- Stack: `Class.ResponsiblePortalController.mapProposal: line 938, column 1
Class.ResponsiblePortalController.getResponsibleDashboardData: line 697, column 1
Class.ResponsiblePortalControllerTest.testDashboardAndDecisionWorkflow: line 107, column 1`
- Assessment: The dashboard exception is a production robustness defect candidate: relationship `Enseignant__r` is read after `stripInaccessible` even when unavailable. Verify via safe relationship presence handling and regression test.

#### `ResponsiblePortalControllerTest.testStudyPathAnalytics_AllHistogramBoundaries`

- Result: `System.DmlException: Insert failed. First exception on row 0; first error: MIXED_DML_OPERATION, DML operation on setup object is not permitted after you have updated a non-setup object (or vice versa): PermissionSetAssignment, original object: Academic_Year__c: []`
- Stack: `Class.ResponsiblePortalControllerTest.createResponsibleSetup: line 195, column 1
Class.ResponsiblePortalControllerTest.testStudyPathAnalytics_AllHistogramBoundaries: line 439, column 1`
- Assessment: Confirmed test setup defect: setup-object PermissionSetAssignment is inserted after non-setup Academic_Year__c in the same transaction (MIXED_DML_OPERATION).

#### `ResponsiblePortalControllerTest.testStudyPathAnalytics_EmptyDatasets`

- Result: `System.DmlException: Insert failed. First exception on row 0; first error: MIXED_DML_OPERATION, DML operation on setup object is not permitted after you have updated a non-setup object (or vice versa): PermissionSetAssignment, original object: Academic_Year__c: []`
- Stack: `Class.ResponsiblePortalControllerTest.createResponsibleSetup: line 195, column 1
Class.ResponsiblePortalControllerTest.testStudyPathAnalytics_EmptyDatasets: line 204, column 1`
- Assessment: Confirmed test setup defect: setup-object PermissionSetAssignment is inserted after non-setup Academic_Year__c in the same transaction (MIXED_DML_OPERATION).

#### `ResponsiblePortalControllerTest.testStudyPathAnalytics_LmdAndIngIsolation_GroupAndLatestPv`

- Result: `System.DmlException: Insert failed. First exception on row 0; first error: MIXED_DML_OPERATION, DML operation on setup object is not permitted after you have updated a non-setup object (or vice versa): PermissionSetAssignment, original object: Academic_Year__c: []`
- Stack: `Class.ResponsiblePortalControllerTest.createResponsibleSetup: line 195, column 1
Class.ResponsiblePortalControllerTest.testStudyPathAnalytics_LmdAndIngIsolation_GroupAndLatestPv: line 238, column 1`
- Assessment: Confirmed test setup defect: setup-object PermissionSetAssignment is inserted after non-setup Academic_Year__c in the same transaction (MIXED_DML_OPERATION).

#### `PortalContextControllerTest.testResponsibleRoleResolution`

- Result: `System.AssertException: Assertion Failed: Expected: responsible, Actual: internal_admin`
- Stack: `Class.PortalContextControllerTest.testResponsibleRoleResolution: line 140, column 1`
- Assessment: Confirmed invalid fixture assumption: test users use the executing admin ProfileId, while production correctly classifies admin-capable users as `internal_admin`. Use a least-privilege standard profile selected by license/permissions, without a hardcoded profile label.

#### `PortalContextControllerTest.testResponsibleWithoutTeacherFailsClosed`

- Result: `System.AssertException: Assertion Failed: Expected: unresolved, Actual: internal_admin`
- Stack: `Class.PortalContextControllerTest.testResponsibleWithoutTeacherFailsClosed: line 190, column 1`
- Assessment: Confirmed invalid fixture assumption: test users use the executing admin ProfileId, while production correctly classifies admin-capable users as `internal_admin`. Use a least-privilege standard profile selected by license/permissions, without a hardcoded profile label.

#### `PortalContextControllerTest.testRoleConflict_StudentAndTeacher`

- Result: `System.AssertException: Assertion Failed: Expected: true, Actual: false`
- Stack: `Class.PortalContextControllerTest.testRoleConflict_StudentAndTeacher: line 250, column 1`
- Assessment: Confirmed invalid fixture assumption: test users use the executing admin ProfileId, while production correctly classifies admin-capable users as `internal_admin`. Use a least-privilege standard profile selected by license/permissions, without a hardcoded profile label.

#### `PortalContextControllerTest.testStudentRoleResolution`

- Result: `System.AssertException: Assertion Failed: Expected: student, Actual: internal_admin`
- Stack: `Class.PortalContextControllerTest.testStudentRoleResolution: line 46, column 1`
- Assessment: Confirmed invalid fixture assumption: test users use the executing admin ProfileId, while production correctly classifies admin-capable users as `internal_admin`. Use a least-privilege standard profile selected by license/permissions, without a hardcoded profile label.

#### `PortalContextControllerTest.testTeacherRoleResolution`

- Result: `System.AssertException: Assertion Failed: Expected: teacher, Actual: internal_admin`
- Stack: `Class.PortalContextControllerTest.testTeacherRoleResolution: line 85, column 1`
- Assessment: Confirmed invalid fixture assumption: test users use the executing admin ProfileId, while production correctly classifies admin-capable users as `internal_admin`. Use a least-privilege standard profile selected by license/permissions, without a hardcoded profile label.

#### `PortalProvisioningE2ETest.testEndToEnd_NewResponsableUser`

- Result: `System.QueryException: List has no rows for assignment to SObject`
- Stack: `Class.PortalProvisioningE2ETest.createMinimalUser: line 4, column 1
Class.PortalProvisioningE2ETest.testEndToEnd_NewResponsableUser: line 162, column 1`
- Assessment: Confirmed old-org test dependency: fixture queries a profile named `responsablePFE`, absent from target. Replace with a compatible target-independent standard internal profile only if tests are intended to test Apex logic rather than external-user provisioning; otherwise external-user license/site setup is required.

#### `PortalProvisioningE2ETest.testEndToEnd_NewStudentUser`

- Result: `System.QueryException: List has no rows for assignment to SObject`
- Stack: `Class.PortalProvisioningE2ETest.createMinimalUser: line 4, column 1
Class.PortalProvisioningE2ETest.testEndToEnd_NewStudentUser: line 39, column 1`
- Assessment: Confirmed old-org test dependency: fixture queries a profile named `responsablePFE`, absent from target. Replace with a compatible target-independent standard internal profile only if tests are intended to test Apex logic rather than external-user provisioning; otherwise external-user license/site setup is required.

#### `PortalProvisioningE2ETest.testEndToEnd_NewTeacherUser`

- Result: `System.QueryException: List has no rows for assignment to SObject`
- Stack: `Class.PortalProvisioningE2ETest.createMinimalUser: line 4, column 1
Class.PortalProvisioningE2ETest.testEndToEnd_NewTeacherUser: line 91, column 1`
- Assessment: Confirmed old-org test dependency: fixture queries a profile named `responsablePFE`, absent from target. Replace with a compatible target-independent standard internal profile only if tests are intended to test Apex logic rather than external-user provisioning; otherwise external-user license/site setup is required.

#### `TeacherPortalControllerTest.testCreateSubjectAsResponsableUser`

- Result: `System.QueryException: List has no rows for assignment to SObject`
- Stack: `Class.TeacherPortalControllerTest.testCreateSubjectAsResponsableUser: line 70, column 1`
- Assessment: Confirmed old-org profile-name dependency (`responsablePFE`) in fixture; this failure is setup, not evidence of production behavior.

#### `TeacherPortalControllerTest.testGetProposalsAndProjects`

- Result: `System.AssertException: Assertion Failed: Expected: 1, Actual: 0`
- Stack: `Class.TeacherPortalControllerTest.testGetProposalsAndProjects: line 62, column 1`
- Assessment: Assertion expected one proposal but received none. Likely test-context/record ownership or production filter mismatch; requires complete test setup and query predicate comparison before selecting fix.

#### `ResponsibleSubjectsControllerTest.testResponsibleOwnershipAndCrossUserIsolation`

- Result: `System.DmlException: Operation failed due to fields being inaccessible on Sobject Enseignant__c, check errors on Exception or Result!`
- Stack: `Class.ResponsibleSubjectsControllerTest.testResponsibleOwnershipAndCrossUserIsolation: line 96, column 1`
- Assessment: Test fixture DML on Enseignant__c fails because fields are inaccessible in target execution context; likely target FLS/permission dependency or test data setup. Exact inaccessible fields are not returned in the abbreviated test result.

#### `ResponsibleSubjectsControllerTest.testValidationEdgeCasesAndDependencies`

- Result: `System.DmlException: Operation failed due to fields being inaccessible on Sobject Enseignant__c, check errors on Exception or Result!`
- Stack: `Class.ResponsibleSubjectsControllerTest.testValidationEdgeCasesAndDependencies: line 481, column 1`
- Assessment: Test fixture DML on Enseignant__c fails because fields are inaccessible in target execution context; likely target FLS/permission dependency or test data setup. Exact inaccessible fields are not returned in the abbreviated test result.

#### `StudentProfileControllerTest.testGetStudentProfile_MasterStudent`

- Result: `System.AssertException: Assertion Failed: Expected: true, Actual: false`
- Stack: `Class.StudentProfileControllerTest.testGetStudentProfile_MasterStudent: line 47, column 1`
- Assessment: Assertion expected a true profile/role condition. The test uses target profile/access assumptions; inspect returned DTO and setup against target permissions before deciding whether fixture or application behavior is wrong.

#### `MyPFESubjectsControllerTest.testTeacherOwnershipAndArchiveIsolation`

- Result: `System.DmlException: Operation failed due to fields being inaccessible on Sobject Enseignant__c, check errors on Exception or Result!`
- Stack: `Class.MyPFESubjectsControllerTest.testTeacherOwnershipAndArchiveIsolation: line 59, column 1`
- Assessment: Test fixture DML on Enseignant__c fails on target field accessibility; permission/setup dependency unresolved.

#### `StudentPortalControllerTest.testStudentDashboardAndPfeData`

- Result: `System.SObjectException: SObject row was retrieved via SOQL without querying the requested field: PFE__c.Sujet__r`
- Stack: `Class.StudentPortalController.getStudentDashboardData: line 172, column 1
Class.StudentPortalControllerTest.testStudentDashboardAndPfeData: line 71, column 1`
- Assessment: Production robustness defect candidate: `Sujet__r` is dereferenced after `stripInaccessible`, which can remove relationship fields under target FLS. Guard unavailable relationships or preserve secure data handling.

#### `TeacherDashboardControllerTest.testGetTeacherDashboardData_MissingTeacherHandledGracefully`

- Result: `System.AuraHandledException: Script-thrown exception`
- Stack: `Class.TeacherDashboardController.getTeacherDashboardData: line 87, column 1
Class.TeacherDashboardControllerTest.testGetTeacherDashboardData_MissingTeacherHandledGracefully: line 270, column 1`
- Assessment: The method wraps query/permission exceptions as AuraHandledException. The test expected graceful no-teacher behavior; target standard-profile access may fail earlier in `loadUserInfo` (WITH USER_MODE). Need inspect exact target FLS before changing security behavior.

#### `PortalProvisioningAuditTest.testRunScanAndRepairAsAdmin`

- Result: `System.QueryException: Variable does not exist: tmpVar1`
- Stack: `Class.PortalProvisioningAudit.runScanAndRepair: line 111, column 1
Class.PortalProvisioningAuditTest.testRunScanAndRepairAsAdmin: line 7, column 1`
- Assessment: Confirmed unresolved production/runtime issue: Salesforce reports `Variable does not exist: tmpVar1` at the local-list bind SOQL line. The source already uses a local `List<Id>` bind; replacing map-derived binds previously did not clear the target failure. Candidate remediation needs focused Apex compile/runtime validation; do not classify this as an invalid test assumption.

### Per-class coverage (target test run)

Percentages below are calculated from returned line coverage records for each class. The platform summary is authoritative for aggregate percentages; class numbers describe coverage observed in this run, not org-wide class coverage.

| Apex class                            | Covered / total lines | Coverage |
| ------------------------------------- | --------------------: | -------: |
| `ChangePasswordController`            |                 6 / 6 |   100.0% |
| `CommunitiesLandingController`        |                 3 / 3 |   100.0% |
| `CommunitiesLoginController`          |                 5 / 5 |   100.0% |
| `CommunitiesSelfRegConfirmController` |                 1 / 1 |   100.0% |
| `CommunitiesSelfRegController`        |               32 / 42 |    76.2% |
| `EnseignantTrigger`                   |                 4 / 4 |   100.0% |
| `EtudiantTrigger`                     |                 4 / 4 |   100.0% |
| `ForgotPasswordController`            |                 8 / 9 |    88.9% |
| `LightningForgotPasswordController`   |                9 / 18 |    50.0% |
| `LightningLoginFormController`        |               15 / 33 |    45.5% |
| `LightningSelfRegisterController`     |               56 / 77 |    72.7% |
| `MicrobatchSelfRegController`         |               32 / 40 |    80.0% |
| `MyProfilePageController`             |               21 / 24 |    87.5% |
| `PortalContextController`             |              57 / 203 |    28.1% |
| `PortalNotificationController`        |              65 / 121 |    53.7% |
| `PortalProvisioningAudit`             |              29 / 167 |    17.4% |
| `PortalProvisioningService`           |              79 / 222 |    35.6% |
| `ProfilePhotoController`              |               13 / 26 |    50.0% |
| `ResponsableTrigger`                  |                 2 / 2 |   100.0% |
| `ResponsiblePortalController`         |             117 / 530 |    22.1% |
| `ResponsibleProfileController`        |              43 / 138 |    31.2% |
| `SiteLoginController`                 |                 6 / 6 |   100.0% |
| `SiteRegisterController`              |               22 / 27 |    81.5% |
| `StudentPortalController`             |              49 / 154 |    31.8% |
| `StudentProfileController`            |               32 / 83 |    38.6% |
| `TeacherDashboardController`          |             165 / 198 |    83.3% |
| `TeacherPortalController`             |              90 / 100 |    90.0% |
| `UserTrigger`                         |                 2 / 2 |   100.0% |

Classes below 75% in this run: `LightningForgotPasswordController`, `LightningLoginFormController`, `LightningSelfRegisterController`, `PortalContextController`, `PortalNotificationController`, `PortalProvisioningAudit`, `PortalProvisioningService`, `ProfilePhotoController`, `ResponsiblePortalController`, `ResponsibleProfileController`, `StudentPortalController`, `StudentProfileController`. The API result includes 28 production classes; it does not establish an org-wide class-level coverage report beyond the listed run records.

### Work performed and validation limits

- No Apex production or test source was modified during this investigation pass. This preserves the existing uncommitted work while the failure causes are being isolated. A backup of the pre-investigation readiness report and `PortalProvisioningAudit.cls` is stored under `deployment/backups/apex-investigation-2026-12-14/`.
- No Apex fixes can be executed against local source without deploying them. Salesforce CLI Apex test execution runs the org’s deployed classes. Per the strict no-deploy restriction, this report does not claim local source fixes or regressions are verified.
- No additional test run was made after the baseline; running unchanged target code again would not validate local candidate fixes. Focused and full regression runs remain mandatory after an approved deployment/validation workflow is available.
- Deployment readiness for Salesforce validation: **not ready**. Current target test evidence is 24 failures and 36% org-wide coverage. Several classes are below 75%, and `PortalProvisioningAudit.tmpVar1` remains unresolved.

## Apex local repair phase (2026-12-14)

### Failure-to-root-cause map and repair status

The 24 baseline failures group into the following 24 individual methods. The CLI provides only the exception/assertion text and first Apex stack location; target-side detailed DML causes and post-fix behavior cannot be confirmed without executing the modified code. Assessments below distinguish a source-level defect or test-fixture cause from items that still require Salesforce runtime evidence.

| Failing method                                                                                      | Finding                                                                                                                                                                                             | Local action                                                                                                                                                                                                                                                                                   |
| --------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ResponsibleProfileControllerTest.testGetResponsibleProfile_FullDataWithMultipleDepartments`        | Test fixture failed on insertion of `Responsable_c__c` under target execution access. This was setup DML, before the controller assertion.                                                          | Changed fixture record creation to explicit `SYSTEM_MODE`; test users now receive the app’s teacher/responsible access permission sets. Runtime confirmation pending.                                                                                                                          |
| `ResponsibleProfileControllerTest.testGetResponsibleProfile_TeacherWithoutDepartmentsAndDuplicates` | Same fixture DML failure, during responsible-record setup.                                                                                                                                          | Same fixture correction; runtime confirmation pending.                                                                                                                                                                                                                                         |
| `ResponsibleProfileControllerTest.testGetResponsibleProfile_UserIsolation`                          | Same fixture DML failure, during setup of the second user’s responsible record.                                                                                                                     | Same fixture correction; runtime confirmation pending.                                                                                                                                                                                                                                         |
| `ResponsiblePortalControllerTest.testDashboardAndDecisionWorkflow`                                  | Production mapped an `Enseignant__r` relationship after `stripInaccessible`; FLS may strip that parent relationship while leaving the proposal row.                                                 | Added populated-relationship checks before reading parent SObjects. Added an assertion that both pending rows still map.                                                                                                                                                                       |
| `ResponsiblePortalControllerTest.testStudyPathAnalytics_AllHistogramBoundaries`                     | Confirmed test defect: `PermissionSetAssignment` setup DML followed `Academic_Year__c` non-setup DML in the same transaction.                                                                       | Isolated permission assignment in `System.runAs`; business data remains unchanged.                                                                                                                                                                                                             |
| `ResponsiblePortalControllerTest.testStudyPathAnalytics_EmptyDatasets`                              | Same confirmed mixed-DML test defect.                                                                                                                                                               | Same correction.                                                                                                                                                                                                                                                                               |
| `ResponsiblePortalControllerTest.testStudyPathAnalytics_LmdAndIngIsolation_GroupAndLatestPv`        | Same confirmed mixed-DML test defect.                                                                                                                                                               | Same correction.                                                                                                                                                                                                                                                                               |
| `PortalContextControllerTest.testResponsibleRoleResolution`                                         | Fixture created a portal-role test user with the running administrator profile, conflicting with the production internal-admin classification and not modeling intended user permissions.           | Uses a target-independent non-admin Standard profile and assigns the Teacher and Responsible app permission sets.                                                                                                                                                                              |
| `PortalContextControllerTest.testResponsibleWithoutTeacherFailsClosed`                              | Same administrator-profile fixture mismatch; intended missing-teacher case was not being exercised as a standard portal-role user.                                                                  | Uses non-admin Standard profile plus the Responsible permission set, retaining the fail-closed assertions.                                                                                                                                                                                     |
| `PortalContextControllerTest.testRoleConflict_StudentAndTeacher`                                    | Same profile mismatch, with no explicit role permission fixture.                                                                                                                                    | Uses non-admin Standard profile plus Student and Teacher permission sets; conflict assertions retained.                                                                                                                                                                                        |
| `PortalContextControllerTest.testStudentRoleResolution`                                             | Same profile mismatch, with no explicit Student access fixture.                                                                                                                                     | Uses non-admin Standard profile plus Student permission set.                                                                                                                                                                                                                                   |
| `PortalContextControllerTest.testTeacherRoleResolution`                                             | Same profile mismatch, with no explicit Teacher access fixture.                                                                                                                                     | Uses non-admin Standard profile plus Teacher permission set.                                                                                                                                                                                                                                   |
| `PortalProvisioningE2ETest.testEndToEnd_NewResponsableUser`                                         | Fixture queried obsolete target profile name `responsablePFE`; target has no such profile.                                                                                                          | Replaced name lookup with a non-admin Standard profile selected by `UserType` and Modify All Data permission.                                                                                                                                                                                  |
| `PortalProvisioningE2ETest.testEndToEnd_NewStudentUser`                                             | Same obsolete profile-name dependency.                                                                                                                                                              | Same correction.                                                                                                                                                                                                                                                                               |
| `PortalProvisioningE2ETest.testEndToEnd_NewTeacherUser`                                             | Same obsolete profile-name dependency.                                                                                                                                                              | Same correction.                                                                                                                                                                                                                                                                               |
| `TeacherPortalControllerTest.testCreateSubjectAsResponsableUser`                                    | Fixture queried obsolete profile name `responsablePFE`.                                                                                                                                             | Replaced it with a non-admin Standard profile selected by permission capability; role access remains explicitly assigned.                                                                                                                                                                      |
| `TeacherPortalControllerTest.testGetProposalsAndProjects`                                           | Project row was returned, but its active count was zero because the expected status value was unavailable after user-mode FLS stripping.                                                            | Test now runs as a synthetic non-admin teacher with `PFE_Teacher_Access`; relationship mapping also handles stripped parent records safely.                                                                                                                                                    |
| `ResponsibleSubjectsControllerTest.testResponsibleOwnershipAndCrossUserIsolation`                   | Failure occurred while inserting test-owned `Enseignant__c` fixture rows, not in the ownership assertion.                                                                                           | Fixture insert now explicitly uses `SYSTEM_MODE`. Runtime confirmation pending.                                                                                                                                                                                                                |
| `ResponsibleSubjectsControllerTest.testValidationEdgeCasesAndDependencies`                          | Same fixture DML access failure during `Enseignant__c` setup.                                                                                                                                       | Same correction.                                                                                                                                                                                                                                                                               |
| `StudentProfileControllerTest.testGetStudentProfile_MasterStudent`                                  | Test used the admin profile instead of a least-privilege role user; target execution did not resolve the student record as expected.                                                                | Uses a non-admin Standard profile and assigns `PFE_Student_Access`; profile assertions remain intact.                                                                                                                                                                                          |
| `MyPFESubjectsControllerTest.testTeacherOwnershipAndArchiveIsolation`                               | Failure occurred on test fixture `Enseignant__c` insertion before the controller assertions.                                                                                                        | Fixture insert now explicitly uses `SYSTEM_MODE`. Runtime confirmation pending.                                                                                                                                                                                                                |
| `StudentPortalControllerTest.testStudentDashboardAndPfeData`                                        | Production dereferenced a parent relationship after `stripInaccessible`; Salesforce raised `SObject row was retrieved via SOQL without querying ... Sujet__r`.                                      | Guarded subject, group, and supervisor relationship reads in both dashboard and PFE methods; added a fallback-title assertion.                                                                                                                                                                 |
| `TeacherDashboardControllerTest.testGetTeacherDashboardData_MissingTeacherHandledGracefully`        | Optional User/photo field access could throw before the missing-teacher path completed; a fallback User query could also throw.                                                                     | Kept `USER_MODE`; missing User detail access now adds a warning and lets the dashboard return its missing-teacher result.                                                                                                                                                                      |
| `PortalProvisioningAuditTest.testRunScanAndRepairAsAdmin`                                           | Failure is at a collection bind in the audit’s linked-student query (`Variable does not exist: tmpVar1`), not at a test assertion. Old profile-name filters also made the scanner target-dependent. | Replaced collection-bound static queries in the audit with named `Database.queryWithBinds` bindings; admin detection now uses `PermissionsModifyAllData`; removed old profile-name filters. The denial test selects a non-admin Standard profile by permissions. Runtime confirmation pending. |

### Files modified in this local repair phase

- Production Apex: `PortalProvisioningAudit.cls`, `ResponsiblePortalController.cls`, `ResponsibleProfileController.cls`, `ResponsibleSubjectsController.cls`, `StudentPortalController.cls`, `TeacherDashboardController.cls`, `TeacherPortalController.cls`.
- Apex tests: `PortalProvisioningAuditTest.cls`, `PortalContextControllerTest.cls`, `PortalProvisioningE2ETest.cls`, `ResponsiblePortalControllerTest.cls`, `ResponsibleProfileControllerTest.cls`, `ResponsibleSubjectsControllerTest.cls`, `StudentPortalControllerTest.cls`, `StudentProfileControllerTest.cls`, `TeacherPortalControllerTest.cls`, `MyPFESubjectsControllerTest.cls`.
- Backups are stored in `deployment/backups/apex-local-repair-2026-12-14/`; the earlier investigation backups remain preserved in `deployment/backups/apex-investigation-2026-12-14/`.
- No Experience Cloud metadata, live site configuration, or PFE business rules were changed. No `SeeAllData=true` was added; no test or assertion was removed. Existing meaningful assertions were retained and two relationship-fallback assertions were added.

### Isolated execution and validation

- Dev Hub check: **no authenticated Dev Hub is available**. `sf org list --all` reports `pfe-new-dev-edition` as a Developer Edition (`isDevHub: false`, `isScratch: false`); the other cached Developer Edition sessions are expired. The configured `target-dev-hub` key has no username value. Therefore no isolated scratch org could be created, and no scratch-org deployment or test run was attempted.
- Salesforce source conversion after the edits: **passed**, `sf project convert source --root-dir force-app --output-dir /tmp/pfe-apex-source-conversion-final2` (CLI JSON status 0, run after the latest edits); `git diff --check` also passed. This converts metadata; it does not compile Apex or execute tests.
- Apex tests after local edits: **not executed**. Running `sf apex run test` against `pfe-new-dev-edition` would execute the previously deployed code, not these local edits. Deploying the edits to that org is explicitly prohibited. No post-edit passing result is claimed.
- The last executed Salesforce Apex results remain the baseline above: **36/60 passed, 24/60 failed; 43% test-run coverage; 36% org-wide coverage**. Coverage after local edits is **unknown**. The 12 classes below 75% remain unresolved until a test run against the modified code produces new coverage records.

### Readiness after local repairs

**Local repair work is implemented but unverified. The project is not yet ready for Salesforce deployment validation.** A Dev Hub or a suitable isolated org is still required to compile the changed Apex, run affected tests and the complete suite, inspect actual DML/FLS outcomes, and measure updated class and deployment coverage. The `tmpVar1` workaround, relationship fallbacks, profile-independent fixtures, and coverage gains must not be treated as verified until that execution occurs.

## Isolated Apex test environment investigation (2026-12-14)

### Authentication and Dev Hub state

Read-only Salesforce CLI inspection (`sf org list --all --json`) found:

- `pfe-new-dev-edition` (`00DgK00000jl8MnUAI`) is the only connected org. It is a Developer Edition, `isDevHub: false`, `isScratch: false`.
- The authenticated user `youcefdabouz013@gmail.com` is `System Administrator` and has `PermissionsModifyAllData = true`.
- The two cached connections for the prior org (`00Dg700000NYHKXEA5`) are expired. They do not provide a usable isolated environment.
- No scratch org is currently authenticated or listed.
- The CLI `target-dev-hub` setting is unset; there is no configured Dev Hub username.

The current Developer Edition is **eligible** to be enabled as a Dev Hub. Salesforce lists Developer Edition among the supported Dev Hub editions and says a System Administrator enables it in Setup under **Dev Hub**. Salesforce also states that Dev Hub enablement cannot be disabled after it is enabled. I did not enable it: that would be a permanent org-level configuration change, and the user asked to check eligibility rather than explicitly authorize that irreversible change. See [Salesforce: Select and Enable a Dev Hub Org](https://developer.salesforce.com/docs/platform/sfdx-dev/guide/sfdx-setup-enable-devhub.html).

A scratch org cannot be created in the current state because Salesforce CLI requires an authenticated Dev Hub and none is available. I did not attempt scratch creation and did not deploy to any org.

### Project and dependency assessment

`sfdx-project.json` uses source API 68.0, one package directory (`force-app`), no namespace, and the project name `PFE_Profile_Photo`. An existing definition exists at `config/project-scratch-def.json`: Developer Edition with `EnableSetPasswordInApi`, Lightning Experience, and mobile settings. It currently has **no `Communities` feature and no `communitiesSettings.enableNetworksEnabled` setting**.

The project contains 52 Apex class files (including tests), 4 triggers, 22 custom objects with 146 custom field files, 12 flow files, and PFE permission sets/groups. A useful isolated Apex deployment manifest can include Apex classes/triggers, custom objects and their fields, flows, the PFE permission sets/groups, and the custom notification type. Lightning Web Components and Experience Builder metadata are not needed to compile Apex or execute Apex tests that do not invoke LWC code.

The project already separates its deployment packages: `manifest/package.xml` is the Core package; `manifest/experience-package.xml` separately names Network, CustomSite, DigitalExperienceBundle, and DigitalExperienceConfig. Thus **Enhanced LWR bundle/config metadata can be excluded from an Apex-only scratch deployment**. Apex references Salesforce’s standard `Site`/`Network` APIs, which do not themselves require deploying the LWR bundle. `PortalProvisioningAudit` additionally queries `Network`/`NetworkMember`; the site-specific test behavior will need to be checked in the scratch org.

Thirteen test classes have `SeeAllData=true`; several call `Site`/`Network` methods, read `AuthConfiguration`, or branch on existing portal users. Those are dependencies on Experience Cloud runtime/configuration, authentication settings, and/or org users. They do not by themselves prove the Enhanced LWR bundle must be deployed. A Communities-enabled scratch org is the appropriate candidate: Salesforce’s scratch-org guide specifies the `Communities` feature together with `settings.communitiesSettings.enableNetworksEnabled`. See [Scratch Org Definition Configuration Values](https://developer.salesforce.com/docs/platform/sfdx-dev/guide/sfdx-dev-scratch-orgs-def-file-config-values.html) and [Salesforce CLI: Create a Scratch Org](https://developer.salesforce.com/docs/platform/salesforce-cli-reference/guide/cli_reference_org_create_scratch.html). A successful test run will determine whether the existing tests need a Network/Site fixture or further isolation; no Enhanced LWR metadata is required for Apex compilation itself.

### Other isolated environments

No other usable connected environment is available in the CLI. The cached previous Developer Edition is expired and is not an acceptable substitute for a newly created scratch org. No active sandbox or scratch org was listed.

### Next required action

The minimum blocker is an authenticated Dev Hub. Two safe paths are available:

1. The account owner enables Dev Hub in the current Developer Edition through **Setup → Dev Hub → Enable**. This action is permanent; once done, I can authenticate it as the hub, create a disposable Communities-enabled scratch org, deploy only the Apex dependencies, and execute the suite there.
2. The account owner provides a separate Developer Edition/production Dev Hub already enabled for scratch orgs, or explicitly authorizes enabling a new eligible Developer Edition as a Dev Hub.

The current target org remains untouched by this investigation. No Apex tests or coverage run was performed because there is no isolated org to execute the local edits against. Source conversion and the previously documented baseline are not substitutes for post-edit Apex execution. The modified Apex remains **unverified**, and the last Salesforce test results/coverage remain 36/60 passed, 24 failed, 43% test-run coverage, and 36% org-wide coverage.
