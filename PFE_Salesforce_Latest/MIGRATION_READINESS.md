# Salesforce migration readiness

## Current state

- Salesforce DX package directory: `force-app`.
- Source API version: `68.0` (`sfdx-project.json`). The generated manifest uses the same API version.
- No target org was authenticated or contacted during preparation.
- No deployment was attempted.
- The full local-source manifest is `manifest/package-complete.xml`. It was generated from `force-app` by Salesforce CLI and lists 5,026 metadata members across 28 metadata types. It includes the source names as found in this project, including all Apex classes, triggers, Aura bundles, and LWC bundles.
- Existing manifests were retained unchanged. `manifest/package.xml` is incomplete (missing six Apex classes and seven LWC bundles). `manifest-pfe/package.xml` has a broad and inconsistent scope, including many standard metadata members and seven `devedapp__`-prefixed LWC names that do not correspond to local bundle directory names. `manifest-pfe/package-pfe-validation.xml` is a 13-member subset, not a project-wide manifest.

## Local checks completed

- `npm test -- --runInBand`: passed, 2 suites and 5 tests. npm emitted an option warning because the script forwards `--runInBand` to npm rather than directly to Jest; Jest still ran both suites.
- The initial XML parse found seven files containing the literal placeholder `(hidden)` instead of XML. Those LWC bundle descriptors were replaced with minimal private bundle metadata at API 68.0. All project metadata XML files now parse as well-formed XML.
- `sfdx-project.json`, `package.json`, and `config/project-scratch-def.json` parse as JSON. `.vscode/launch.json` contains comments and is VS Code JSONC, so a strict JSON parser rejects it by design.
- `sf project convert source --root-dir force-app --output-dir /tmp/pfe-salesforce-metadata-check`: succeeded locally. Source conversion does not compile or execute Apex or LWC JavaScript.
- `npm run lint`: failed with 59 ESLint errors in Aura/LWC JavaScript. Errors include literal `(hidden)` bodies in seven LWC JavaScript files, legacy Aura callback/variable rules, and existing LWC warnings such as a browser `confirm` call and document-level selector. Business logic was left unchanged.
- Salesforce CLI source-to-manifest generation completed locally. It does not contact an org.
- Apex tests cannot be executed by LWC Jest. Salesforce server-side Apex tests, schema validation, feature availability, and Experience Cloud provisioning must be checked against the new org.

## Known source blockers that need original source recovery

The literal `(hidden)` appears in the contents of 17 LWC JavaScript/HTML/CSS files and three Apex class files (`devedapp__DeveloperEditionUtils.cls`, `devedapp__DeveloperEditionUtilsTest.cls`, and `devedapp__PostInstallScriptTest.cls`). These files are included in the complete manifest. They cannot be reconstructed safely from local files, and replacing them with empty stubs would lose source. Recover the intended contents from the original source export or source control before relying on a full-project validation. The backup preserves the current local files exactly.

Fourteen Apex test classes use `SeeAllData=true`; several cover Site/Experience Cloud login and registration. Their results may depend on portal/site configuration or data and need review on the target org. `sf project convert source` does not detect these runtime dependencies.

## Important scope and target-org checks

The complete source manifest is mechanically complete for the local source tree, but it is very broad: the source includes 425 object directories, about 3,741 field entries in the generated manifest, 238 sharing-rule entries, 53 profiles, and many standard Salesforce applications, layouts, and standard-object components. A new Developer Edition org may not support every feature represented by this retrieved metadata. Confirm the target accepts API 68.0 and review validation for feature, license, namespace, and standard-object errors before attempting deployment.

There are `devedapp__`-namespaced source components, including Apex classes and an application. The project namespace is blank. Confirm that the package providing namespace `devedapp` is installed or that these components are intentionally part of the migration; local files cannot establish this. Do not remove or rename them as part of migration preparation without resolving that dependency.

Experience Cloud is represented by a Network, Digital Experience configuration and bundle, branding, routes, and site assets. The target org must have the required Experience Cloud capability and licenses. The site domain, guest-user configuration, user access, and any post-deployment site activation or publishing may require Setup steps in the target org.

## Suggested deployment order

The manifest is a single complete package. Salesforce resolves many metadata dependencies during deployment, but if validation identifies ordering or missing-component errors, split the deployment in this order:

1. Schema and shared definitions: custom objects, fields, record types, field sets, tabs, and value sets.
2. Server-side and client-side code: Apex classes, triggers, Aura bundles, and LWC bundles.
3. UI and automation: layouts, quick actions, flexipages, flows, validation rules, workflows, reports, and dashboards.
4. Access and app configuration: permission sets, profiles, applications, and network branding.
5. Experience Cloud site metadata and final site setup/publishing, after referenced schema, code, pages, and permissions exist.

Treat this as a troubleshooting order, not proof that each group is independently deployable. Components can reference later-stage items, and the Salesforce validation result is authoritative for the target org.

## Local dependency map

- Portal LWCs import Apex methods directly: student pages use `StudentPortalController`; responsible-user pages use `ResponsiblePortalController` and `ResponsibleSubjectsController`; teacher pages use `TeacherPortalController` and `MyPFESubjectsController`; `portalLayout` uses `PortalContextController` and `PortalNotificationController`; photo upload uses `ProfilePhotoController`.
- Those controllers and triggers depend on the project data model, including `Etudiant__c`, `Enseignant__c`, `Responsable_c__c`, `PFE__c`, `Sujet_PFE__c`, `proposition_sujet__c`, `Groupe_PFE__c`, `Membre_Groupe__c`, `Preference_Sujet__c`, and `Notification__c`, plus their fields, record types, validation rules, and relationships.
- Flows reference these custom objects and standard `User`/`Contact` records. Permission sets and profiles must grant access to the objects, fields, Apex classes, and Experience Cloud pages used by the portal.
- Experience Cloud routes, pages, theme/branding, and network configuration depend on the Experience Cloud site and on the pages, LWCs, Apex controllers, and access configuration being present.
- Apex tests exercise custom schema and role/profile behavior. Fourteen classes set `SeeAllData=true`, and portal test cases call `Site` APIs; these dependencies need target-org runtime validation.

## Authenticate, validate, and deploy later

After creating the new Developer Edition org, authenticate it with an alias:

```sh
sf org login web --instance-url https://login.salesforce.com --alias pfe-new-de
```

Run a dry-run deployment with Apex tests against that org:

```sh
sf project deploy start --manifest manifest/package-complete.xml --target-org pfe-new-de --dry-run --test-level RunLocalTests
```

If validation succeeds and the reviewed scope is intended, deploy the same manifest by removing `--dry-run`:

```sh
sf project deploy start --manifest manifest/package-complete.xml --target-org pfe-new-de --test-level RunLocalTests
```

Do not use the complete manifest blindly if the dry run reports unsupported standard metadata, missing namespace dependencies, or unneeded org-wide settings. Resolve the scope and revalidate first. A successful local check or dry run does not guarantee that subsequent changes to the target org will deploy successfully.

## Deployment checklist

- [ ] Create the new Developer Edition org and confirm it has the required features and licenses.
- [ ] Confirm the new org supports the project's API version, 68.0.
- [ ] Authenticate with the command above and confirm the `pfe-new-de` alias refers to the new org.
- [ ] Review the manifest scope, especially standard metadata, profiles, sharing rules, and namespaced `devedapp__` components.
- [ ] Run the dry-run deployment and `RunLocalTests`; inspect all component errors and Apex test failures.
- [ ] Resolve target-org-only requirements, including package installation, Experience Cloud availability, profiles/permissions, site setup, and org-specific URLs.
- [ ] Re-run dry-run validation until it passes and review the exact component list.
- [ ] Deploy using the same manifest and test level.
- [ ] Complete Experience Cloud activation/publishing and any documented Setup steps.
- [ ] Run post-deployment smoke checks for portal registration/login, student/teacher/responsible workflows, notifications, and permissions.

## Org-specific references and items not changed

- `force-app/main/default/objects/Case/webLinks/UpsellCrosssellOpportunity.webLink-meta.xml` contains the legacy instance URL `https://na1.salesforce.com/...`.
- `force-app/main/default/classes/LightningSelfRegisterControllerTest.cls` contains hardcoded Salesforce domains used in test inputs (`portaleu1-developer-edition.eu11.force.com` and `my.company.salesforce.com`). These were left unchanged to avoid altering test behavior without confirming intent.
- `sfdx-project.json` uses the generic Salesforce login endpoint, not an old org URL. `config/project-scratch-def.json` contains a local scratch-org name and does not identify the new target org.
- `validation-report.json` is a prior validation artifact and contains org/user/component IDs. It is not included in the deployment manifest and was left unchanged.
- No deployment can establish whether the new org has the required package namespace, features, licenses, existing metadata, Experience Cloud setup, or target-specific Apex test prerequisites.

## Files changed by preparation

- Added `manifest/package-complete.xml`, generated from the local `force-app` source by Salesforce CLI. Existing manifests were not replaced.
- Replaced the `(hidden)` placeholder in seven LWC `*-meta.xml` files with valid, private bundle descriptors at API 68.0. The JavaScript, HTML, CSS, and business logic files were not changed.
- No contents were changed in the 19 LWC files or three Apex class files that still contain `(hidden)`; their original source must be recovered before a full-project deployment can be considered ready.
- Added `MIGRATION_READINESS.md` with the findings, commands, deployment order, checklist, and target-org dependencies.
- Added `migration-backup/preparation-original-20261213.tar.gz`, a restorable archive of the pre-preparation project files. It excludes only `node_modules`, `.sfdx`, `.sf`, and the backup directory itself; dependencies are reproducible from `package-lock.json`, and the Salesforce CLI cache may contain local credentials or generated files.
