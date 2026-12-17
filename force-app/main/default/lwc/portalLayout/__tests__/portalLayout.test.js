import { createElement } from "@lwc/engine-dom";
import PortalLayout from "c/portalLayout";
import getPortalUserContext from "@salesforce/apex/PortalContextController.getPortalUserContext";
import getUnreadNotificationCount from "@salesforce/apex/PortalNotificationController.getUnreadNotificationCount";
import { CurrentPageReference } from "lightning/navigation";
import { refreshApex } from "@salesforce/apex";
import { REFRESH_DOMAIN, publishRefresh } from "c/portalRefreshBus";
import LightningConfirm from "lightning/confirm";

jest.mock(
  "@salesforce/apex/PortalContextController.getPortalUserContext",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

jest.mock(
  "@salesforce/apex/PortalNotificationController.getUnreadNotificationCount",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

jest.mock(
  "@salesforce/apex",
  () => ({ refreshApex: jest.fn(() => Promise.resolve()) }),
  { virtual: true }
);

jest.mock(
  "lightning/confirm",
  () => ({ __esModule: true, default: { open: jest.fn() } }),
  { virtual: true }
);

const DUAL_ROLE_CONTEXT = {
  userId: "005RESP00000001",
  displayName: "Mohamed Tadlaoui",
  academicIdentity: "teacher",
  portalType: "responsible",
  role: "responsible",
  roleLabel: "Teacher · Responsible",
  academicGrade: "MCA",
  hasTeacherRecord: true,
  isResponsible: true,
  canSwitchWorkspace: true,
  isStudent: false,
  isRoleResolved: true,
  hasRoleConflict: false,
  homePageName: "Responsible_Dashboard__c",
  allowedPages: [
    "Responsible_Dashboard__c",
    "Responsible_Proposals__c",
    "My_Supervised_Projects__c",
    "My_PFE_Subjects__c",
    "Notifications__c",
    "My_Profile__c"
  ]
};

const TEACHER_ONLY_CONTEXT = {
  userId: "005TCH000000001",
  displayName: "Karim Benali",
  academicIdentity: "teacher",
  portalType: "teacher",
  role: "teacher",
  roleLabel: "Teacher",
  academicGrade: "MCA",
  hasTeacherRecord: true,
  isResponsible: false,
  canSwitchWorkspace: false,
  isStudent: false,
  isRoleResolved: true,
  hasRoleConflict: false,
  homePageName: "Home",
  allowedPages: [
    "Home",
    "Teacher_Dashboard__c",
    "My_Supervised_Projects__c",
    "My_PFE_Subjects__c",
    "Notifications__c",
    "My_Profile__c"
  ]
};

const STUDENT_CONTEXT = {
  userId: "005STU000000001",
  displayName: "Adelice Van Hesteren",
  academicIdentity: "student",
  portalType: "student",
  role: "student",
  roleLabel: "Student · Master",
  hasTeacherRecord: false,
  isResponsible: false,
  canSwitchWorkspace: false,
  isStudent: true,
  isRoleResolved: true,
  hasRoleConflict: false,
  homePageName: "Student_Dashboard__c",
  allowedPages: [
    "Student_Dashboard__c",
    "Student_PFE__c",
    "Notifications__c",
    "Student_Profile__c"
  ]
};

describe("c-portal-layout dual workspace", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    window.sessionStorage.clear();
    window.localStorage.clear();
    jest.clearAllMocks();
  });

  it("Scenario A: shows workspace selector for dual-role user, switches modes, and persists preference", async () => {
    const element = createElement("c-portal-layout", { is: PortalLayout });
    document.body.appendChild(element);

    getPortalUserContext.emit(DUAL_ROLE_CONTEXT);
    await Promise.resolve();

    expect(
      element.shadowRoot.querySelector(".pl-workspace-card")
    ).not.toBeNull();
    const options = element.shadowRoot.querySelectorAll(".pl-workspace-option");
    expect(options.length).toBe(2);

    // Select Teacher workspace
    options[0].click();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector(".pl-workspace-card")).toBeNull();
    expect(
      window.sessionStorage.getItem("pfe_active_workspace_005RESP00000001")
    ).toBe("TEACHER");
    const sidebar = element.shadowRoot.querySelector("c-portal-sidebar");
    expect(sidebar.sectionLabel).toBe("Teacher Portal");
    expect(
      sidebar.navigationItems.some((i) => i.id === "responsible-dashboard")
    ).toBe(false);

    // Switch to Responsible workspace via header event
    const header = element.shadowRoot.querySelector("c-portal-header");
    expect(header.canSwitchWorkspace).toBe(true);
    expect(header.activeWorkspace).toBe("TEACHER");
    header.dispatchEvent(
      new CustomEvent("switchworkspace", {
        detail: { targetWorkspace: "RESPONSIBLE" }
      })
    );
    await Promise.resolve();

    expect(
      window.sessionStorage.getItem("pfe_active_workspace_005RESP00000001")
    ).toBe("RESPONSIBLE");
    expect(
      element.shadowRoot.querySelector("c-portal-sidebar").sectionLabel
    ).toBe("Responsible Portal");
    expect(
      element.shadowRoot
        .querySelector("c-portal-sidebar")
        .navigationItems.some((i) => i.id === "responsible-dashboard")
    ).toBe(true);

    // Logout clears session workspace so next login shows selector again
    header.dispatchEvent(new CustomEvent("logout"));
    await Promise.resolve();
    expect(
      window.sessionStorage.getItem("pfe_active_workspace_005RESP00000001")
    ).toBeNull();
  });

  it("Scenario B & D: ordinary Teacher skips selector and ignores tampered sessionStorage", async () => {
    window.sessionStorage.setItem(
      "pfe_active_workspace_005TCH000000001",
      "RESPONSIBLE"
    );
    const element = createElement("c-portal-layout", { is: PortalLayout });
    document.body.appendChild(element);

    getPortalUserContext.emit(TEACHER_ONLY_CONTEXT);
    await Promise.resolve();

    expect(element.shadowRoot.querySelector(".pl-workspace-card")).toBeNull();
    const header = element.shadowRoot.querySelector("c-portal-header");
    expect(header.canSwitchWorkspace).toBe(false);
    const sidebar = element.shadowRoot.querySelector("c-portal-sidebar");
    expect(sidebar.sectionLabel).toBe("Teacher Portal");
    expect(
      sidebar.navigationItems.some((i) => i.id === "responsible-proposals")
    ).toBe(false);
  });

  it("Scenario C: Student goes directly to Student portal with Student navigation", async () => {
    const element = createElement("c-portal-layout", { is: PortalLayout });
    document.body.appendChild(element);

    getPortalUserContext.emit(STUDENT_CONTEXT);
    await Promise.resolve();

    expect(element.shadowRoot.querySelector(".pl-workspace-card")).toBeNull();
    const header = element.shadowRoot.querySelector("c-portal-header");
    expect(header.canSwitchWorkspace).toBe(false);
    const sidebar = element.shadowRoot.querySelector("c-portal-sidebar");
    expect(sidebar.sectionLabel).toBe("Student Portal");
    expect(sidebar.navigationItems.map((i) => i.id)).toEqual([
      "student-dashboard",
      "student-pfe-group",
      "notifications",
      "student-profile"
    ]);
  });

  it("Scenario E: workspace preference is isolated per user", async () => {
    window.sessionStorage.setItem(
      "pfe_active_workspace_005RESP00000001",
      "TEACHER"
    );

    const element = createElement("c-portal-layout", { is: PortalLayout });
    document.body.appendChild(element);

    getPortalUserContext.emit({
      ...DUAL_ROLE_CONTEXT,
      userId: "005RESP00000002",
      displayName: "Second Responsible"
    });
    await Promise.resolve();

    expect(
      element.shadowRoot.querySelector(".pl-workspace-card")
    ).not.toBeNull();
  });

  it("confirms before switching away from an open page form", async () => {
    const openForm = document.createElement("div");
    openForm.className = "pg-modal-wrapper";
    document.body.appendChild(openForm);
    const element = createElement("c-portal-layout", { is: PortalLayout });
    document.body.appendChild(element);

    getPortalUserContext.emit(DUAL_ROLE_CONTEXT);
    await Promise.resolve();

    element.shadowRoot.querySelector(".pl-workspace-option").click();
    await Promise.resolve();

    const header = element.shadowRoot.querySelector("c-portal-header");
    expect(header.activeWorkspace).toBe("TEACHER");
    LightningConfirm.open.mockResolvedValue(false);
    header.dispatchEvent(
      new CustomEvent("switchworkspace", {
        detail: { targetWorkspace: "RESPONSIBLE" }
      })
    );
    await Promise.resolve();
    await Promise.resolve();

    expect(LightningConfirm.open).toHaveBeenCalledWith({
      label: "Discard unsaved changes?",
      message:
        "You have an open form or unsaved changes. Switch workspace and discard unsaved changes?",
      variant: "headerless"
    });
    expect(header.activeWorkspace).toBe("TEACHER");

    LightningConfirm.open.mockResolvedValue(true);
    header.dispatchEvent(
      new CustomEvent("switchworkspace", {
        detail: { targetWorkspace: "RESPONSIBLE" }
      })
    );
    await Promise.resolve();
    await Promise.resolve();

    expect(header.activeWorkspace).toBe("RESPONSIBLE");
  });

  it("wires unread notification count to header and refreshes on NOTIFICATIONS event and page navigation", async () => {
    const element = createElement("c-portal-layout", { is: PortalLayout });
    document.body.appendChild(element);

    getPortalUserContext.emit(STUDENT_CONTEXT);
    getUnreadNotificationCount.emit(4);
    await Promise.resolve();

    const header = element.shadowRoot.querySelector("c-portal-header");
    expect(header.unreadNotificationCount).toBe(4);

    refreshApex.mockClear();
    publishRefresh([REFRESH_DOMAIN.NOTIFICATIONS]);
    await Promise.resolve();
    expect(refreshApex).toHaveBeenCalledTimes(1);

    refreshApex.mockClear();
    CurrentPageReference.emit({ attributes: { name: "Student_PFE__c" } });
    await Promise.resolve();
    expect(refreshApex).toHaveBeenCalledTimes(1);

    getUnreadNotificationCount.emit(0);
    await Promise.resolve();
    expect(header.unreadNotificationCount).toBe(0);
  });
});
