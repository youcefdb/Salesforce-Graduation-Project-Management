---
trigger: always_on
---

# PFE Portal Architecture & Permission Rules

1. **One shared codebase & design system**: Never create per-user or per-profile LWC components, CSS files, Apex classes, or themes. Differences between users must come only from data and permissions.
2. **Permissions live ONLY in Permission Sets & Permission Set Groups**: Never put portal permissions in Profiles. Group role Permission Sets into `PFE_Student`, `PFE_Teacher`, and `PFE_Responsable`.
3. **Keep Permission Sets in sync on every change**: Whenever adding or modifying an object, field, Apex class, Flow, or LWC, update the affected role Permission Sets in the same change (object CRUD, FLS for every field used, Apex class access, Flow access, and `RunFlow` where needed).
4. **Never use `without sharing` to hide an access problem**: Only use `without sharing` + `AccessLevel.SYSTEM_MODE` on narrowly scoped self-record lookups where platform license limits (`CspLitePortal`) prevent standard sharing, and never to bypass missing CRUD/FLS/sharing.
5. **Automate user & record provisioning**: Ownership (`OwnerId`), Permission Set Group assignment, and record linking must be automated by trigger/Flow—never left as manual post-creation steps.
6. **Fix root causes across all roles**: When fixing a bug for one role or user, check whether the same defect exists for Student, Teacher, and Responsable, and fix them all in the same change.
