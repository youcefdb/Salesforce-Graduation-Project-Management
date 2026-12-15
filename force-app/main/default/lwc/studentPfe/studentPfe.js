import { LightningElement, api, wire } from "lwc";
import { refreshApex } from "@salesforce/apex";
import getStudentPfeData from "@salesforce/apex/StudentPortalController.getStudentPfeData";
import { REFRESH_DOMAIN, subscribeRefresh } from "c/portalRefreshBus";

function decodeRichText(value) {
  if (!value) {
    return "";
  }
  const stripped = String(value)
    .replace(/<br\s*\/?>/gi, " ")
    .replace(/<\/(p|div|li|h[1-6])>/gi, " ")
    .replace(/<[^>]*>/g, "");
  return stripped
    .replace(/&#(\d+);/g, (_, dec) => String.fromCodePoint(Number(dec)))
    .replace(/&#x([0-9a-fA-F]+);/g, (_, hex) =>
      String.fromCodePoint(parseInt(hex, 16))
    )
    .replace(/&nbsp;/gi, " ")
    .replace(/&amp;/gi, "&")
    .replace(/&lt;/gi, "<")
    .replace(/&gt;/gi, ">")
    .replace(/&quot;/gi, '"')
    .replace(/&apos;/gi, "'")
    .replace(/\s+/g, " ")
    .trim();
}

export default class StudentPfe extends LightningElement {
  @api section = "all";
  wiredPfeResult;
  pfeData;
  errorMessage = "";
  isLoading = true;
  pendingMountRefresh = false;
  unsubscribeRefresh;

  connectedCallback() {
    this.pendingMountRefresh = true;
    this.unsubscribeRefresh = subscribeRefresh(
      [
        REFRESH_DOMAIN.SUBJECTS,
        REFRESH_DOMAIN.PROPOSALS,
        REFRESH_DOMAIN.PROJECTS
      ],
      () => {
        if (this.wiredPfeResult) {
          refreshApex(this.wiredPfeResult);
        }
      }
    );
  }

  disconnectedCallback() {
    if (this.unsubscribeRefresh) {
      this.unsubscribeRefresh();
    }
  }

  @wire(getStudentPfeData)
  wiredPfe(result) {
    this.wiredPfeResult = result;
    const { data, error } = result;
    if (data) {
      this.pfeData = data;
      this.errorMessage = "";
      this.isLoading = false;
    } else if (error) {
      this.pfeData = undefined;
      this.errorMessage =
        error?.body?.message ||
        error?.message ||
        "Unable to load Student PFE information.";
      this.isLoading = false;
    }
    if (
      this.pendingMountRefresh &&
      (data !== undefined || error !== undefined)
    ) {
      this.pendingMountRefresh = false;
      refreshApex(result);
    }
  }

  get hasActivePfe() {
    return Boolean(this.pfeData?.hasActivePfe);
  }

  get myProposals() {
    return this.pfeData?.myProposals || [];
  }

  get hasMyProposals() {
    return this.myProposals.length > 0;
  }

  get availableSubjects() {
    const items = this.pfeData?.availableSubjects || [];
    return items.map((subj) => {
      const objectives = decodeRichText(subj.objectives);
      return {
        ...subj,
        objectives,
        hasDetails: Boolean(objectives || subj.technologies)
      };
    });
  }

  get hasAvailableSubjects() {
    return this.availableSubjects.length > 0;
  }

  get showAssignedSection() {
    return this.section === "all" || this.section === "assigned";
  }

  get showProposalsSection() {
    return this.section === "all" || this.section === "proposals";
  }

  get showSubjectsSection() {
    return this.section === "all" || this.section === "subjects";
  }

  get pageTitle() {
    switch (this.section) {
      case "assigned":
        return "Assigned Project";
      case "proposals":
        return "My Subject Proposals";
      case "subjects":
        return "Available Subjects";
      default:
        return "My PFE";
    }
  }

  get pageSubtitle() {
    switch (this.section) {
      case "assigned":
        return "View your assigned PFE project, group, and supervisor details";
      case "proposals":
        return "Track your submitted PFE subject proposals and submission quota";
      case "subjects":
        return "Browse available PFE subjects in the catalogue";
      default:
        return "Track your assigned PFE project, submitted proposals, and available PFE subjects";
    }
  }

  get proposalsCount() {
    return this.myProposals.length;
  }

  get maxProposals() {
    return 10;
  }

  get isProposalLimitReached() {
    return this.proposalsCount >= this.maxProposals;
  }
}
