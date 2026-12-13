import { LightningElement, wire } from "lwc";
import { refreshApex } from "@salesforce/apex";
import getStudyPathAnalytics from "@salesforce/apex/ResponsiblePortalController.getStudyPathAnalytics";
import { REFRESH_DOMAIN, subscribeRefresh } from "c/portalRefreshBus";

const BRANCH_COLORS = {
  SE: "#2563eb",
  AI: "#7c3aed",
  NET: "#0d9488",
  SEC: "#f59e0b"
};

const PIE_RADIUS = 40;
const PIE_CIRCUMFERENCE = 2 * Math.PI * PIE_RADIUS;

const PLACEHOLDER_BARS = [
  { id: "p1", label: "Cat A", heightStyle: "height: 48%;" },
  { id: "p2", label: "Cat B", heightStyle: "height: 76%;" },
  { id: "p3", label: "Cat C", heightStyle: "height: 60%;" },
  { id: "p4", label: "Cat D", heightStyle: "height: 88%;" },
  { id: "p5", label: "Cat E", heightStyle: "height: 38%;" }
];

export default class ResponsibleAnalytics extends LightningElement {
  wiredAnalyticsResult;
  analyticsData;
  errorMessage = "";
  isLoading = true;
  pendingMountRefresh = false;
  unsubscribeRefresh;

  connectedCallback() {
    this.pendingMountRefresh = true;
    this.unsubscribeRefresh = subscribeRefresh(
      [
        REFRESH_DOMAIN.PROPOSALS,
        REFRESH_DOMAIN.PROJECTS,
        REFRESH_DOMAIN.SUBJECTS
      ],
      () => {
        if (this.wiredAnalyticsResult) {
          refreshApex(this.wiredAnalyticsResult);
        }
      }
    );
  }

  disconnectedCallback() {
    if (this.unsubscribeRefresh) {
      this.unsubscribeRefresh();
    }
  }

  @wire(getStudyPathAnalytics)
  wiredAnalytics(result) {
    this.wiredAnalyticsResult = result;
    const { data, error } = result;
    if (data) {
      this.analyticsData = data;
      this.errorMessage = "";
      this.isLoading = false;
    } else if (error) {
      this.analyticsData = undefined;
      this.errorMessage =
        error?.body?.message ||
        error?.message ||
        "Unable to load Study Path Analytics.";
      this.isLoading = false;
    }
    if (
      this.pendingMountRefresh &&
      (data !== undefined || error !== undefined)
    ) {
      this.pendingMountRefresh = false;
      Promise.resolve().then(() => {
        if (this.wiredAnalyticsResult) {
          refreshApex(this.wiredAnalyticsResult);
        }
      });
    }
  }

  get studyPathLabel() {
    return this.analyticsData?.studyPathLabel || "";
  }

  get placeholderBars() {
    return PLACEHOLDER_BARS;
  }

  get totalGraduatedStudents() {
    return this.analyticsData?.totalGraduatedStudents ?? 0;
  }

  get hasGraduatedStudents() {
    return this.totalGraduatedStudents > 0;
  }

  get graduatedBadgeLabel() {
    const count = this.totalGraduatedStudents;
    return count === 1 ? "1 Student" : `${count} Students`;
  }

  get histogramBars() {
    const buckets = this.analyticsData?.scoreHistogram || [];
    let maxCount = 0;
    buckets.forEach((b) => {
      if ((b.count || 0) > maxCount) {
        maxCount = b.count;
      }
    });

    return buckets.map((b) => {
      const count = b.count || 0;
      const pct =
        maxCount > 0
          ? Math.max(count > 0 ? 8 : 0, Math.round((count / maxCount) * 100))
          : 0;
      return {
        label: b.label,
        count,
        barStyle: `height: ${pct}%;`,
        tooltip: `${b.label} (/20): ${count} ${count === 1 ? "student" : "students"}`
      };
    });
  }

  get totalBranchStudents() {
    return this.analyticsData?.totalBranchStudents ?? 0;
  }

  get hasBranchStudents() {
    return this.totalBranchStudents > 0;
  }

  get branchBadgeLabel() {
    const count = this.totalBranchStudents;
    return count === 1 ? "1 Student" : `${count} Students`;
  }

  get pieSlices() {
    const slices = this.analyticsData?.branchDistribution || [];
    const total = this.totalBranchStudents;
    let cumulativeOffset = 0;

    return slices.map((s) => {
      const count = s.count || 0;
      const fraction = total > 0 ? count / total : 0;
      const dashLength = fraction * PIE_CIRCUMFERENCE;
      const gapLength = Math.max(0, PIE_CIRCUMFERENCE - dashLength);
      const dashOffset = -cumulativeOffset;
      cumulativeOffset += dashLength;

      const color = BRANCH_COLORS[s.shortLabel] || "#64748b";
      const pctDisplay =
        s.percentage !== undefined && s.percentage !== null
          ? `${s.percentage}%`
          : "0%";
      const tooltip = `${s.fullName}: ${count} (${pctDisplay})`;

      return {
        shortLabel: s.shortLabel,
        fullName: s.fullName,
        count,
        pctDisplay,
        tooltip,
        hasSegment: dashLength > 0,
        strokeColor: color,
        dotStyle: `background-color: ${color};`,
        dashArray: `${dashLength.toFixed(2)} ${gapLength.toFixed(2)}`,
        dashOffset: dashOffset.toFixed(2)
      };
    });
  }
}