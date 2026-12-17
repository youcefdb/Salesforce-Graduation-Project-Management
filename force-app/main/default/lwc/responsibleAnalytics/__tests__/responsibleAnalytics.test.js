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
  totalPerformanceStudents: 3,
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
  graduationScoresByBranch: [
    {
      shortLabel: "SE",
      fullName: "Software Engineering",
      averageScore: 16.5,
      studentCount: 1
    },
    {
      shortLabel: "AI",
      fullName: "Artificial Intelligence",
      averageScore: 14.5,
      studentCount: 1
    },
    {
      shortLabel: "NET",
      fullName: "Networks",
      averageScore: 14.5,
      studentCount: 1
    },
    {
      shortLabel: "SEC",
      fullName: "Security",
      averageScore: 0,
      studentCount: 0
    }
  ],
  performanceByBranch: [
    {
      shortLabel: "SE",
      fullName: "Software Engineering",
      averageScore: 15.0,
      studentCount: 2
    },
    {
      shortLabel: "AI",
      fullName: "Artificial Intelligence",
      averageScore: 0,
      studentCount: 0
    },
    {
      shortLabel: "NET",
      fullName: "Networks",
      averageScore: 0,
      studentCount: 0
    },
    {
      shortLabel: "SEC",
      fullName: "Security",
      averageScore: 17.0,
      studentCount: 1
    }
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
    { shortLabel: "NET", fullName: "Networks", count: 1, percentage: 25.0 },
    { shortLabel: "SEC", fullName: "Security", count: 0, percentage: 0 }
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
    expect(legendItems.length).toBe(4);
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
    expect(legendItems[3].getAttribute("title")).toBe("Security");
    expect(legendItems[3].querySelector(".ra-legend-code").textContent).toBe(
      "SEC"
    );

    const gradCols = element.shadowRoot.querySelectorAll(
      ".ra-grad-plot .ra-bar-col"
    );
    expect(gradCols.length).toBe(8);
    expect(gradCols[0].querySelector(".ra-bar-xlabel").textContent).toBe("SE");
    expect(gradCols[0].querySelector(".ra-bar-count").textContent).toBe(
      "15.00"
    );
    expect(gradCols[3].querySelector(".ra-bar-xlabel").textContent).toBe("SEC");
    expect(gradCols[3].querySelector(".ra-bar-count").textContent).toBe(
      "17.00"
    );
    expect(gradCols[4].querySelector(".ra-bar-xlabel").textContent).toBe("SE");
    expect(gradCols[4].querySelector(".ra-bar-count").textContent).toBe(
      "16.50"
    );
    expect(gradCols[4].querySelector(".ra-bar-fill").getAttribute("style")).toBe(
      "height: 83%;"
    );
    expect(gradCols[7].querySelector(".ra-bar-xlabel").textContent).toBe("SEC");
    expect(gradCols[7].querySelector(".ra-bar-count").textContent).toBe("—");
  });

  it("renders 3 specialization columns (no SEC) for INGENIEUR", async () => {
    const element = createElement("c-responsible-analytics", {
      is: ResponsibleAnalytics
    });
    document.body.appendChild(element);

    getStudyPathAnalytics.emit({
      ...MOCK_ANALYTICS,
      studyPathLabel: "INGENIEUR",
      studentTrack: "Ingenieur",
      performanceByBranch: [
        {
          shortLabel: "SE",
          fullName: "Software Engineering",
          averageScore: 14.0,
          studentCount: 1
        },
        {
          shortLabel: "AI",
          fullName: "Artificial Intelligence",
          averageScore: 16.0,
          studentCount: 2
        },
        {
          shortLabel: "NET",
          fullName: "Networks",
          averageScore: 12.0,
          studentCount: 1
        }
      ],
      graduationScoresByBranch: [
        {
          shortLabel: "SE",
          fullName: "Software Engineering",
          averageScore: 18.0,
          studentCount: 1
        },
        {
          shortLabel: "AI",
          fullName: "Artificial Intelligence",
          averageScore: 15.0,
          studentCount: 1
        },
        {
          shortLabel: "NET",
          fullName: "Networks",
          averageScore: 10.0,
          studentCount: 1
        }
      ]
    });
    await Promise.resolve();

    const gradCols = element.shadowRoot.querySelectorAll(
      ".ra-grad-plot .ra-bar-col"
    );
    expect(gradCols.length).toBe(6);
    expect(gradCols[1].querySelector(".ra-bar-count").textContent).toBe(
      "16.00"
    );
    expect(gradCols[3].querySelector(".ra-bar-fill").getAttribute("style")).toBe(
      "height: 90%;"
    );
    expect(gradCols[5].querySelector(".ra-bar-fill").getAttribute("style")).toBe(
      "height: 50%;"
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
      graduationScoresByBranch: [
        {
          shortLabel: "SE",
          fullName: "Software Engineering",
          averageScore: 0,
          studentCount: 0
        },
        {
          shortLabel: "AI",
          fullName: "Artificial Intelligence",
          averageScore: 0,
          studentCount: 0
        },
        { shortLabel: "NET", fullName: "Networks", averageScore: 0, studentCount: 0 }
      ],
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
    ).toBe(3);
  });

  it("renders SE, AI, NET, SEC (including zero SEC) for LMD and excludes SEC for INGENIEUR", async () => {
    const element = createElement("c-responsible-analytics", {
      is: ResponsibleAnalytics
    });
    document.body.appendChild(element);

    getStudyPathAnalytics.emit({
      studyPathLabel: "LMD",
      totalBranchStudents: 3,
      branchDistribution: [
        {
          shortLabel: "SE",
          fullName: "Software Engineering",
          count: 1,
          percentage: 33.3
        },
        {
          shortLabel: "AI",
          fullName: "Artificial Intelligence",
          count: 1,
          percentage: 33.3
        },
        { shortLabel: "NET", fullName: "Networks", count: 1, percentage: 33.3 },
        { shortLabel: "SEC", fullName: "Security", count: 0, percentage: 0 }
      ],
      warnings: []
    });
    await Promise.resolve();

    const lmdLegendCodes = Array.from(
      element.shadowRoot.querySelectorAll(".ra-legend-code")
    ).map((el) => el.textContent);
    expect(lmdLegendCodes).toEqual(["SE", "AI", "NET", "SEC"]);

    getStudyPathAnalytics.emit({
      studyPathLabel: "INGENIEUR",
      totalBranchStudents: 1,
      branchDistribution: [
        {
          shortLabel: "SE",
          fullName: "Software Engineering",
          count: 1,
          percentage: 100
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

    const ingLegendCodes = Array.from(
      element.shadowRoot.querySelectorAll(".ra-legend-code")
    ).map((el) => el.textContent);
    expect(ingLegendCodes).toEqual(["SE", "AI", "NET"]);
    expect(ingLegendCodes).not.toContain("SEC");
  });
});
