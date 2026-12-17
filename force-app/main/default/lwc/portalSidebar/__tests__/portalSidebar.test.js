import { createElement } from "@lwc/engine-dom";
import PortalSidebar from "c/portalSidebar";
import { getNavigationItems } from "c/portalNavigationConfig";

describe("c-portal-sidebar", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it("renders all 5 teacher navigation items in order and highlights the active item", () => {
    const element = createElement("c-portal-sidebar", {
      is: PortalSidebar
    });
    element.navigationItems = getNavigationItems("teacher");
    element.activeNavId = "my-profile";
    document.body.appendChild(element);

    const labels = Array.from(
      element.shadowRoot.querySelectorAll(".ps-nav-label")
    ).map((el) => el.textContent.trim());
    expect(labels).toEqual([
      "Dashboard",
      "My Supervised Projects",
      "Supervision Requests",
      "My PFE Subjects",
      "My Archives",
      "Notifications",
      "My Profile"
    ]);

    const activeItems = element.shadowRoot.querySelectorAll(
      ".ps-nav-item-active"
    );
    expect(activeItems.length).toBe(1);
    expect(activeItems[0].dataset.id).toBe("my-profile");
  });

  it("dispatches navigate and logout events", () => {
    const element = createElement("c-portal-sidebar", {
      is: PortalSidebar
    });
    element.navigationItems = getNavigationItems("teacher");
    document.body.appendChild(element);

    const navHandler = jest.fn();
    const logoutHandler = jest.fn();
    element.addEventListener("navigate", navHandler);
    element.addEventListener("logout", logoutHandler);

    const firstNav = element.shadowRoot.querySelector(".ps-nav-item");
    firstNav.click();
    expect(navHandler).toHaveBeenCalledTimes(1);
    expect(navHandler.mock.calls[0][0].detail.pageName).toBe("Home");

    const logoutBtn = element.shadowRoot.querySelector(".ps-logout-btn");
    logoutBtn.click();
    expect(logoutHandler).toHaveBeenCalledTimes(1);
  });

  it("renders expandable My PFE menu for students, toggles submenu, and auto-expands on active child", async () => {
    const element = createElement("c-portal-sidebar", {
      is: PortalSidebar
    });
    element.sectionLabel = "Student Portal";
    element.navigationItems = getNavigationItems("student");
    element.activeNavId = "student-dashboard";
    document.body.appendChild(element);

    const groupBtn = element.shadowRoot.querySelector(
      '[data-id="student-pfe-group"]'
    );
    expect(groupBtn).not.toBeNull();
    expect(groupBtn.getAttribute("aria-expanded")).toBe("false");
    expect(element.shadowRoot.querySelector(".ps-submenu")).toBeNull();

    groupBtn.click();
    await Promise.resolve();
    expect(groupBtn.getAttribute("aria-expanded")).toBe("true");
    const subLabels = Array.from(
      element.shadowRoot.querySelectorAll(".ps-subnav-item .ps-nav-label")
    ).map((el) => el.textContent.trim());
    expect(subLabels).toEqual([
      "Assigned Project",
      "My Subject Proposals",
      "My Subject Preferences",
      "Available Subjects"
    ]);

    const navHandler = jest.fn();
    element.addEventListener("navigate", navHandler);
    element.shadowRoot.querySelector('[data-id="student-proposals"]').click();
    expect(navHandler).toHaveBeenCalledTimes(1);
    expect(navHandler.mock.calls[0][0].detail).toEqual({
      pageName: "Student_Proposals__c",
      navId: "student-proposals"
    });

    groupBtn.click();
    await Promise.resolve();
    expect(groupBtn.getAttribute("aria-expanded")).toBe("false");

    element.activeNavId = "student-available-subjects";
    await Promise.resolve();
    expect(groupBtn.getAttribute("aria-expanded")).toBe("true");
    const activeSub = element.shadowRoot.querySelector(
      '[data-id="student-available-subjects"]'
    );
    expect(activeSub.classList.contains("ps-nav-item-active")).toBe(true);
    expect(activeSub.getAttribute("aria-current")).toBe("page");
  });
});
