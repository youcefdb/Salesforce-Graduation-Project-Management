import { createElement } from "@lwc/engine-dom";
import fs from "fs";
import path from "path";
import PortalHeader from "c/portalHeader";

describe("c-portal-header", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it("renders platform name, logo, user name, and initials fallback", () => {
    const element = createElement("c-portal-header", {
      is: PortalHeader
    });
    element.platformName = "The Missing Piece";
    element.userName = "Karim Benali";
    element.roleLabel = "Teacher · Professeur";
    element.hasCustomPhoto = false;
    document.body.appendChild(element);

    expect(
      element.shadowRoot.querySelector(".ph-platform-name").textContent
    ).toBe("The Missing Piece");
    expect(element.shadowRoot.querySelector(".ph-logo")).not.toBeNull();
    expect(element.shadowRoot.querySelector(".ph-user-name").textContent).toBe(
      "Karim Benali"
    );
    expect(
      element.shadowRoot.querySelector(".ph-avatar-initials").textContent
    ).toBe("KB");
  });

  it("dispatches togglemenu when mobile menu button is clicked", () => {
    const element = createElement("c-portal-header", {
      is: PortalHeader
    });
    element.showPortalActions = true;
    document.body.appendChild(element);

    const toggleHandler = jest.fn();
    element.addEventListener("togglemenu", toggleHandler);

    element.shadowRoot.querySelector(".ph-menu-toggle").click();
    expect(toggleHandler).toHaveBeenCalledTimes(1);
  });

  it("renders workspace switcher dropdown for dual-role user and dispatches switchworkspace", async () => {
    const element = createElement("c-portal-header", {
      is: PortalHeader
    });
    element.showPortalActions = true;
    element.canSwitchWorkspace = true;
    element.activeWorkspace = "TEACHER";
    element.profilePageName = "My_Profile__c";
    document.body.appendChild(element);

    element.shadowRoot.querySelector(".ph-user-trigger").click();
    await Promise.resolve();

    expect(
      element.shadowRoot.querySelector(".ph-menu-mode-value").textContent
    ).toBe("Teacher");
    const switchBtn = element.shadowRoot.querySelector(".ph-menu-switch");
    expect(switchBtn.textContent).toContain("Switch to Responsible");

    const switchHandler = jest.fn();
    element.addEventListener("switchworkspace", switchHandler);
    switchBtn.click();

    expect(switchHandler).toHaveBeenCalledTimes(1);
    expect(switchHandler.mock.calls[0][0].detail).toEqual({
      targetWorkspace: "RESPONSIBLE"
    });
  });

  it("navigates directly to profile for non-dual-role user without showing switcher", () => {
    const element = createElement("c-portal-header", {
      is: PortalHeader
    });
    element.showPortalActions = true;
    element.canSwitchWorkspace = false;
    element.profilePageName = "Student_Profile__c";
    document.body.appendChild(element);

    const navHandler = jest.fn();
    element.addEventListener("navigate", navHandler);
    element.shadowRoot.querySelector(".ph-user-trigger").click();

    expect(element.shadowRoot.querySelector(".ph-account-menu")).toBeNull();
    expect(navHandler).toHaveBeenCalledTimes(1);
    expect(navHandler.mock.calls[0][0].detail).toEqual({
      pageName: "Student_Profile__c"
    });
  });

  it("keeps :host sticky on portalHeader and avoids overflow:hidden in portalLayout", () => {
    const headerCss = fs.readFileSync(
      path.resolve(__dirname, "../portalHeader.css"),
      "utf8"
    );
    const layoutCss = fs.readFileSync(
      path.resolve(__dirname, "../../portalLayout/portalLayout.css"),
      "utf8"
    );

    expect(headerCss).toMatch(/:host\s*\{[^}]*position:\s*sticky;/s);
    expect(headerCss).toMatch(/:host\s*\{[^}]*top:\s*0;/s);
    expect(headerCss).toMatch(/:host\s*\{[^}]*display:\s*block;/s);
    expect(layoutCss).not.toMatch(
      /\.pl-shell\s*\{[^}]*overflow(-x)?:\s*hidden;/s
    );
  });

  it("displays unread badge for 1, multiple, 99+, and hides when 0", async () => {
    const element = createElement("c-portal-header", {
      is: PortalHeader
    });
    element.showPortalActions = true;
    element.unreadNotificationCount = 0;
    document.body.appendChild(element);

    expect(element.shadowRoot.querySelector(".ph-notif-badge")).toBeNull();

    element.unreadNotificationCount = 1;
    await Promise.resolve();
    expect(
      element.shadowRoot.querySelector(".ph-notif-badge").textContent
    ).toBe("1");

    element.unreadNotificationCount = 12;
    await Promise.resolve();
    expect(
      element.shadowRoot.querySelector(".ph-notif-badge").textContent
    ).toBe("12");

    element.unreadNotificationCount = 120;
    await Promise.resolve();
    expect(
      element.shadowRoot.querySelector(".ph-notif-badge").textContent
    ).toBe("99+");
  });

  it("toggles notification dropdown, handles outside click, Escape, account menu exclusion, and actions", async () => {
    const element = createElement("c-portal-header", {
      is: PortalHeader
    });
    element.showPortalActions = true;
    element.canSwitchWorkspace = true;
    element.activeWorkspace = "TEACHER";
    element.unreadNotificationCount = 1;
    element.recentNotifications = [
      {
        id: "n1",
        title: "New Proposal",
        message: "Review required",
        isRead: false,
        notificationType: "Sujet",
        linkedRecordId:
          "/plateformePfe/student-supervision-requests?recordId=a0I1"
      },
      {
        id: "n2",
        title: "Older Notice",
        message: "Read item",
        isRead: true,
        notificationType: "Autre",
        linkedRecordId: null
      }
    ];
    document.body.appendChild(element);

    const bell = element.shadowRoot.querySelector(".ph-icon-btn");
    expect(bell.getAttribute("aria-expanded")).toBe("false");
    expect(element.shadowRoot.querySelector(".ph-notif-dropdown")).toBeNull();

    // Open notification dropdown
    bell.click();
    await Promise.resolve();
    expect(bell.getAttribute("aria-expanded")).toBe("true");
    expect(
      element.shadowRoot.querySelector(".ph-notif-dropdown")
    ).not.toBeNull();
    expect(element.shadowRoot.querySelectorAll(".ph-notif-item").length).toBe(
      2
    );
    expect(
      element.shadowRoot.querySelectorAll(".ph-notif-unread-dot").length
    ).toBe(1);

    // Opening account menu closes notification dropdown
    element.shadowRoot.querySelector(".ph-user-trigger").click();
    await Promise.resolve();
    expect(element.shadowRoot.querySelector(".ph-notif-dropdown")).toBeNull();
    expect(element.shadowRoot.querySelector(".ph-account-menu")).not.toBeNull();

    // Opening notification dropdown closes account menu
    bell.click();
    await Promise.resolve();
    expect(element.shadowRoot.querySelector(".ph-account-menu")).toBeNull();
    expect(
      element.shadowRoot.querySelector(".ph-notif-dropdown")
    ).not.toBeNull();

    // Mark single notification read
    const markOneHandler = jest.fn();
    element.addEventListener("marknotificationread", markOneHandler);
    element.shadowRoot.querySelector(".ph-notif-mark-one").click();
    expect(markOneHandler).toHaveBeenCalledTimes(1);
    expect(markOneHandler.mock.calls[0][0].detail).toEqual({ id: "n1" });

    // Mark all read
    const markAllHandler = jest.fn();
    element.addEventListener("markallnotificationsread", markAllHandler);
    element.shadowRoot.querySelector(".ph-notif-mark-all").click();
    expect(markAllHandler).toHaveBeenCalledTimes(1);

    // View All Notifications navigates to Notifications__c
    const navHandler = jest.fn();
    element.addEventListener("navigate", navHandler);
    element.shadowRoot.querySelector(".ph-notif-view-all").click();
    await Promise.resolve();
    expect(element.shadowRoot.querySelector(".ph-notif-dropdown")).toBeNull();
    expect(navHandler.mock.calls[0][0].detail).toEqual({
      pageName: "Notifications__c"
    });

    // Reopen and test item click, outside backdrop click, and Escape
    bell.click();
    await Promise.resolve();
    const openHandler = jest.fn();
    element.addEventListener("opennotification", openHandler);
    element.shadowRoot.querySelector(".ph-notif-item-btn").click();
    await Promise.resolve();
    expect(openHandler).toHaveBeenCalledTimes(1);
    expect(openHandler.mock.calls[0][0].detail).toEqual({
      id: "n1",
      url: "/plateformePfe/student-supervision-requests?recordId=a0I1",
      isRead: false
    });

    bell.click();
    await Promise.resolve();
    element.shadowRoot.querySelector(".ph-menu-backdrop").click();
    await Promise.resolve();
    expect(element.shadowRoot.querySelector(".ph-notif-dropdown")).toBeNull();

    bell.click();
    await Promise.resolve();
    element.shadowRoot
      .querySelector(".ph-header")
      .dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }));
    await Promise.resolve();
    expect(element.shadowRoot.querySelector(".ph-notif-dropdown")).toBeNull();
  });

  it("renders empty state in notification dropdown when user has zero notifications", async () => {
    const element = createElement("c-portal-header", {
      is: PortalHeader
    });
    element.showPortalActions = true;
    element.unreadNotificationCount = 0;
    element.recentNotifications = [];
    document.body.appendChild(element);

    element.shadowRoot.querySelector(".ph-icon-btn").click();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector(".ph-notif-empty")).not.toBeNull();
    expect(element.shadowRoot.querySelector(".ph-notif-mark-all")).toBeNull();
    expect(
      element.shadowRoot.querySelector(".ph-notif-unread-pill").textContent
    ).toBe("All caught up");
  });

  it("renders error state distinct from empty state when hasNotificationsError is true", async () => {
    const element = createElement("c-portal-header", {
      is: PortalHeader
    });
    element.showPortalActions = true;
    element.unreadNotificationCount = 0;
    element.recentNotifications = [];
    element.isNotificationsLoading = false;
    element.hasNotificationsError = true;
    document.body.appendChild(element);

    element.shadowRoot.querySelector(".ph-icon-btn").click();
    await Promise.resolve();

    const errorEl = element.shadowRoot.querySelector(".ph-notif-error");
    expect(errorEl).not.toBeNull();
    expect(errorEl.textContent).toContain(
      "Unable to load notifications right now."
    );
    expect(element.shadowRoot.textContent).not.toContain(
      "No notifications yet."
    );
  });
});
