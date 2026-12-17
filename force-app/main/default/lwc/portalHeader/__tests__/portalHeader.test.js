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
});
