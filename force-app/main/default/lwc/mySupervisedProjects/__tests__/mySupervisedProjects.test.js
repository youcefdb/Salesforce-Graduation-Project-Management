import { createElement } from "@lwc/engine-dom";
import MySupervisedProjects from "c/mySupervisedProjects";

describe("c-my-supervised-projects", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it("renders page header, 3 stat placeholders, filters, and empty state", () => {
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
    ).not.toBeNull();
    expect(element.shadowRoot.querySelector(".pg-empty-state")).not.toBeNull();
  });
});
