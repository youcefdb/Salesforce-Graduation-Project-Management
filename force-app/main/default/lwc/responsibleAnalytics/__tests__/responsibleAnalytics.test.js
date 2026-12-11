import { createElement } from "@lwc/engine-dom";
import ResponsibleAnalytics from "c/responsibleAnalytics";
import getStudyPathAnalytics from "@salesforce/apex/ResponsiblePortalController.getStudyPathAnalytics";

jest.mock(
  "@salesforce/apex/ResponsiblePortalController.getStudyPathAnalytics",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

const MOCK_ANALYTICS = {
  studyPathLabel: "LMD",
  studentTrack: "Master",
  totalGraduatedStudents: 3,
  totalBranchStudents: 4,
  scoreHistogram: [
    { label: "0–5", count: 0 },
    { label: "5–8", count: 0 },
    { label: "8–10", count: 0 },
    { label: "10–12", count: 0 },
    { label: "12–14", count: 0 },
    { label: "14–16", count: 2 },
    { label: "16–18", count: 1 },
    { label: "18–20", count: 0 }
  ],
  branchDistribution: [
    {
      shortLabel: "SE",
      fullName: "Software Engineering",
      count: 2,
      percentage: 50.0
    },
    {
      shortLabel: "AI",
      fullName: "Artificial Intelligence",
      count: 1,
      percentage: 25.0
    },
    { shortLabel: "NET", fullName: "Networks", count: 1, percentage: 25.0 }
  ],
  warnings: []
};

describe("c-responsible-analytics", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("renders three horizontal charts with SE, AI, NET legend and full-name tooltips", async () => {
    const element = createElement("c-responsible-analytics", {
      is: ResponsibleAnalytics
    });
    document.body.appendChild(element);

    getStudyPathAnalytics.emit(MOCK_ANALYTICS);
    await Promise.resolve();

    expect(
      element.shadowRoot.querySelector(".ra-section-title").textContent
    ).toBe("Study Path Analytics");
    expect(element.shadowRoot.querySelectorAll(".ra-chart-card").length).toBe(
      3
    );

    const legendItems = element.shadowRoot.querySelectorAll(".ra-legend-item");
    expect(legendItems.length).toBe(3);
    expect(legendItems[0].getAttribute("title")).toBe("Software Engineering");
    expect(legendItems[0].querySelector(".ra-legend-code").textContent).toBe(
      "SE"
    );
    expect(legendItems[1].getAttribute("title")).toBe(
      "Artificial Intelligence"
    );
    expect(legendItems[1].querySelector(".ra-legend-code").textContent).toBe(
      "AI"
    );
    expect(legendItems[2].getAttribute("title")).toBe("Networks");
    expect(legendItems[2].querySelector(".ra-legend-code").textContent).toBe(
      "NET"
    );
  });

  it("renders empty states when graduated and branch counts are zero", async () => {
    const element = createElement("c-responsible-analytics", {
      is: ResponsibleAnalytics
    });
    document.body.appendChild(element);

    getStudyPathAnalytics.emit({
      studyPathLabel: "INGENIEUR",
      studentTrack: "Ingenieur",
      totalGraduatedStudents: 0,
      totalBranchStudents: 0,
      scoreHistogram: MOCK_ANALYTICS.scoreHistogram.map((b) => ({
        ...b,
        count: 0
      })),
      branchDistribution: [
        {
          shortLabel: "SE",
          fullName: "Software Engineering",
          count: 0,
          percentage: 0
        },
        {
          shortLabel: "AI",
          fullName: "Artificial Intelligence",
          count: 0,
          percentage: 0
        },
        { shortLabel: "NET", fullName: "Networks", count: 0, percentage: 0 }
      ],
      warnings: []
    });
    await Promise.resolve();

    expect(
      element.shadowRoot.querySelectorAll(".ra-empty-compact").length
    ).toBe(2);
  });
});
