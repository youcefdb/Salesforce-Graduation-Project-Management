import { LightningElement, wire } from "lwc";
import { refreshApex } from "@salesforce/apex";
import getStudyPathAnalytics from "@salesforce/apex/ResponsiblePortalController.getStudyPathAnalytics";
import { REFRESH_DOMAIN, subscribeRefresh } from "c/portalRefreshBus";

const BRANCH_COLORS = {
  SE: "#2563eb",
  AI: "#7c3aed",
  NET: "#0d9488",
  SEC: "#d97706"
};

const PIE_RADIUS = 40;
const PIE_CIRCUMFERENCE = 2 * Math.PI * PIE_RADIUS;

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

  get totalPerformanceStudents() {
    return this.analyticsData?.totalPerformanceStudents ?? 0;
  }

  get hasPerformanceStudents() {
    return this.totalPerformanceStudents > 0;
  }

  get performanceBadgeLabel() {
    const count = this.totalPerformanceStudents;
    return count === 1 ? "1 Student" : `${count} Students`;
  }

  get performanceMetricCaption() {
    return this.studyPathLabel === "LMD"
      ? "M1 Average"
      : "(ING3 + ING4) / 2";
  }

  get performanceBars() {
    return this.mapScoreBars(this.analyticsData?.performanceByBranch || []);
  }

  get performancePlotClass() {
    return this.performanceBars.length === 4
      ? "ra-bars-plot ra-grad-plot ra-grad-plot-4"
      : "ra-bars-plot ra-grad-plot ra-grad-plot-3";
  }

  mapScoreBars(items) {
    return items.map((item) => {
      const avg = Number(item.averageScore) || 0;
      const clamped = Math.min(20, Math.max(0, avg));
      const pct = Math.round((clamped / 20) * 100);
      const count = item.studentCount || 0;
      const scoreDisplay = count > 0 ? avg.toFixed(2) : "—";
      const label = item.fullName || item.shortLabel;
      return {
        shortLabel: item.shortLabel,
        fullName: label,
        averageScore: avg,
        studentCount: count,
        scoreDisplay,
        barStyle: `height: ${pct}%;`,
        tooltip: `${label}: ${scoreDisplay}/20 (${count} ${count === 1 ? "student" : "students"})`
      };
    });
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

  get graduationScoreBars() {
    return this.mapScoreBars(this.analyticsData?.graduationScoresByBranch || []);
  }

  get graduationPlotClass() {
    const count = this.graduationScoreBars.length;
    return count === 4
      ? "ra-bars-plot ra-grad-plot ra-grad-plot-4"
      : "ra-bars-plot ra-grad-plot ra-grad-plot-3";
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
