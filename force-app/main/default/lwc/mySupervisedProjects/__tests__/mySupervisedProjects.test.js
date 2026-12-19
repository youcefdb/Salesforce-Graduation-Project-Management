import { createElement } from "@lwc/engine-dom";
import MySupervisedProjects from "c/mySupervisedProjects";
import getSupervisedProjects from "@salesforce/apex/TeacherPortalController.getSupervisedProjects";

jest.mock(
  "@salesforce/apex/TeacherPortalController.getSupervisedProjects",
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

describe("c-my-supervised-projects", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("renders page header, 3 stat placeholders, Search and Status filters without Academic Year, and empty state", () => {
    const element = createElement("c-my-supervised-projects", {
      is: MySupervisedProjects
    });
    document.body.appendChild(element);

    expect(element.shadowRoot.querySelector(".mp-page-title").textContent).toBe(
      "My Supervised Projects"
    );
    expect(element.shadowRoot.querySelectorAll(".pg-stat-card").length).toBe(3);
    expect(
      element.shadowRoot.querySelector('input[type="search"]')
    ).not.toBeNull();
    expect(
      element.shadowRoot.querySelector('select[aria-label="Filter by status"]')
    ).not.toBeNull();
    expect(
      element.shadowRoot.querySelector(
        'select[aria-label="Filter by academic year"]'
      )
    ).toBeNull();
    expect(element.shadowRoot.querySelector("#project-year")).toBeNull();
    expect(element.shadowRoot.querySelector(".pg-empty-state")).not.toBeNull();
  });

  it("keeps Search, Status filter, and project counters functional after removing Academic Year", async () => {
    const element = createElement("c-my-supervised-projects", {
      is: MySupervisedProjects
    });
    document.body.appendChild(element);

    getSupervisedProjects.emit({
      totalCount: 2,
      activeCount: 1,
      completedCount: 1,
      projects: [
        {
          id: "p1",
          title: "Cloud Security Portal",
          groupName: "G1",
          teamLeaderName: "Manel Khiri",
          status: "En cours",
          startDate: "2026-01-10"
        },
        {
          id: "p2",
          title: "AI Recommendation Engine",
          groupName: "G2",
          teamLeaderName: "Ali Mansouri",
          status: "Terminé",
          startDate: "2026-01-12"
        }
      ]
    });
    await Promise.resolve();

    expect(
      Array.from(element.shadowRoot.querySelectorAll(".pg-stat-value")).map(
        (el) => el.textContent
      )
    ).toEqual(["2", "1", "1"]);
    expect(element.shadowRoot.querySelectorAll("article strong").length).toBe(
      2
    );

    const statusSelect = element.shadowRoot.querySelector(
      'select[aria-label="Filter by status"]'
    );
    statusSelect.value = "Terminé";
    statusSelect.dispatchEvent(new CustomEvent("change"));
    await Promise.resolve();

    let visibleTitles = Array.from(
      element.shadowRoot.querySelectorAll("article strong")
    ).map((el) => el.textContent);
    expect(visibleTitles).toEqual(["AI Recommendation Engine"]);

    statusSelect.value = "";
    statusSelect.dispatchEvent(new CustomEvent("change"));
    const searchInput = element.shadowRoot.querySelector(
      'input[type="search"]'
    );
    searchInput.value = "Manel";
    searchInput.dispatchEvent(new CustomEvent("input"));
    await Promise.resolve();

    visibleTitles = Array.from(
      element.shadowRoot.querySelectorAll("article strong")
    ).map((el) => el.textContent);
    expect(visibleTitles).toEqual(["Cloud Security Portal"]);
  });
});
