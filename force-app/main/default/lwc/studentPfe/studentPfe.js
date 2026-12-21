import { LightningElement, api, wire } from "lwc";
import { CurrentPageReference } from "lightning/navigation";
import { refreshApex } from "@salesforce/apex";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import LightningConfirm from "lightning/confirm";
import USER_ID from "@salesforce/user/Id";
import getStudentPfeData from "@salesforce/apex/StudentPortalController.getStudentPfeData";
import getMyPreferences from "@salesforce/apex/StudentSubjectPreferenceController.getMyPreferences";
import savePreferences from "@salesforce/apex/StudentSubjectPreferenceController.savePreferences";
import removePreference from "@salesforce/apex/StudentSubjectPreferenceController.removePreference";
import etudiantDashboard from "@salesforce/apex/PropositionSujetController.etudiantDashboard";
import listeEnseignants from "@salesforce/apex/PropositionSujetController.listeEnseignants";
import creerProposition from "@salesforce/apex/PropositionSujetController.creerProposition";
import modifierProposition from "@salesforce/apex/PropositionSujetController.modifierProposition";
import changerEnseignant from "@salesforce/apex/PropositionSujetController.changerEnseignant";
import {
  REFRESH_DOMAIN,
  subscribeRefresh,
  publishRefresh
} from "c/portalRefreshBus";

const MAX_PREFERENCES = 10;
const ORDINAL_PRIORITY_LABELS = {
  1: "1 — First Priority",
  2: "2 — Second Priority",
  3: "3 — Third Priority",
  4: "4 — Fourth Priority",
  5: "5 — Fifth Priority",
  6: "6 — Sixth Priority",
  7: "7 — Seventh Priority",
  8: "8 — Eighth Priority",
  9: "9 — Ninth Priority",
  10: "10 — Tenth Priority"
};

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

function getProposalBadgeClass(value) {
  if (value === "Approuvé" || value === "Accepté" || value === "Disponible") {
    return "sp-status-badge sp-status-success";
  }
  if (value === "Refusé") {
    return "sp-status-badge sp-status-danger";
  }
  if (value === "Modification demandée") {
    return "sp-status-badge sp-status-warning";
  }
  return "sp-status-badge sp-status-pending";
}

export default class StudentPfe extends LightningElement {
  @api section = "all";
  wiredPfeResult;
  wiredPreferencesResult;
  pfeData;
  errorMessage = "";
  isLoading = true;
  pendingMountRefresh = false;
  unsubscribeRefresh;

  savedPreferences = [];
  stagedPreferences = [];
  hasLoadedStagedFromStorage = false;
  preferencesError = "";
  preferencesSuccess = "";
  limitWarningSubjectId = "";
  isSavingPreferences = false;

  subjectSearchTerm = "";
  subjectSupervisorFilter = "";
  subjectSortBy = "titleAsc";

  isProposalLoading = false;
  isSubmittingProposal = false;
  isCreateProposalModalOpen = false;
  hasAttemptedProposalSubmit = false;
  individualProposal = null;
  individualPfeActif = null;
  supervisorOptions = [];
  supervisors = [];
  supervisorSearchTerm = "";
  isSupervisorDropdownOpen = false;
  highlightedSupervisorIndex = -1;
  proposalTitle = "";
  proposalDescription = "";
  proposalObjectives = "";
  proposalProblem = "";
  proposalTechnologies = "";
  studentSpecialty = "";
  proposalSupervisorId = "";
  newSupervisorId = "";
  proposalErrorMessage = "";
  proposalSuccessMessage = "";
  targetRecordId = "";

  @wire(CurrentPageReference)
  handlePageReferenceChange(pageRef) {
    const stateRecordId = pageRef?.state?.recordId;
    if (stateRecordId) {
      this.targetRecordId = stateRecordId;
      return;
    }
    if (typeof window !== "undefined") {
      const paramId = new URLSearchParams(window.location.search).get(
        "recordId"
      );
      if (paramId) {
        this.targetRecordId = paramId;
      }
    }
  }

  connectedCallback() {
    this.pendingMountRefresh = true;
    this.restoreStagedFromStorage();
    this.loadIndividualProposalData();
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
        if (this.wiredPreferencesResult) {
          refreshApex(this.wiredPreferencesResult);
        }
        this.loadIndividualProposalData();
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
      this.reconcileStagedWithAvailableSubjects(data.availableSubjects || []);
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

  @wire(getMyPreferences)
  wiredPreferences(result) {
    this.wiredPreferencesResult = result;
    const { data, error } = result;
    if (data) {
      this.savedPreferences = data
        .map((pref) => {
          const enc = pref.Sujet_PFE__r?.Encadrant__r;
          const supParts = [enc?.Prenom__c, enc?.Nom__c].filter(Boolean);
          return {
            id: pref.Id,
            subjectId: pref.Sujet_PFE__c,
            title: pref.Sujet_PFE__r?.Name || pref.Sujet_PFE__c,
            supervisorName: supParts.join(" ").trim(),
            rank: Number(pref.Rang__c)
          };
        })
        .sort((a, b) => a.rank - b.rank);
      this.preferencesError = "";
      if (!this.hasLoadedStagedFromStorage) {
        this.stagedPreferences = this.savedPreferences.map((item) => ({
          ...item
        }));
      }
    } else if (error) {
      this.preferencesSuccess = "";
      this.preferencesError =
        error?.body?.message ||
        error?.message ||
        "Unable to load saved preferences.";
    }
  }

  get storageKey() {
    return `pfe_staged_preferences_${USER_ID || "anon"}`;
  }

  sanitizeStagedList(rawList) {
    if (!Array.isArray(rawList)) {
      return [];
    }
    const seenIds = new Set();
    const sanitized = [];
    for (const entry of rawList) {
      if (!entry || typeof entry !== "object") {
        continue;
      }
      const subjectId =
        typeof entry.subjectId === "string" ? entry.subjectId.trim() : "";
      const title = typeof entry.title === "string" ? entry.title.trim() : "";
      const supervisorName =
        typeof entry.supervisorName === "string"
          ? entry.supervisorName.trim()
          : "";
      const rank = Number(entry.rank);
      if (
        !subjectId ||
        !title ||
        !Number.isInteger(rank) ||
        rank < 1 ||
        rank > MAX_PREFERENCES ||
        seenIds.has(subjectId)
      ) {
        continue;
      }
      seenIds.add(subjectId);
      sanitized.push({
        id: typeof entry.id === "string" ? entry.id : undefined,
        subjectId,
        title,
        supervisorName,
        rank
      });
      if (sanitized.length >= MAX_PREFERENCES) {
        break;
      }
    }
    return sanitized;
  }

  reconcileStagedWithAvailableSubjects(availableSubjects) {
    if (
      !this.hasLoadedStagedFromStorage ||
      this.stagedPreferences.length === 0
    ) {
      return;
    }
    const availableIds = new Set(
      (availableSubjects || []).map((subj) => subj.id)
    );
    const filtered = this.stagedPreferences.filter((item) =>
      availableIds.has(item.subjectId)
    );
    if (filtered.length !== this.stagedPreferences.length) {
      this.stagedPreferences = filtered;
      this.persistStagedToStorage();
      if (filtered.length === 0) {
        this.hasLoadedStagedFromStorage = false;
        if (this.savedPreferences.length > 0) {
          this.stagedPreferences = this.savedPreferences.map((item) => ({
            ...item
          }));
        }
      }
    }
  }

  restoreStagedFromStorage() {
    try {
      if (typeof window !== "undefined" && window.sessionStorage) {
        const raw = window.sessionStorage.getItem(this.storageKey);
        if (raw) {
          const parsed = JSON.parse(raw);
          const sanitized = this.sanitizeStagedList(parsed);
          if (sanitized.length > 0) {
            this.stagedPreferences = sanitized;
            this.hasLoadedStagedFromStorage = true;
            if (sanitized.length !== parsed.length) {
              this.persistStagedToStorage();
            }
          } else {
            this.clearStagedStorage();
          }
        }
      }
    } catch {
      this.clearStagedStorage();
    }
  }

  persistStagedToStorage() {
    try {
      if (typeof window !== "undefined" && window.sessionStorage) {
        if (this.stagedPreferences.length > 0) {
          window.sessionStorage.setItem(
            this.storageKey,
            JSON.stringify(this.stagedPreferences)
          );
        } else {
          window.sessionStorage.removeItem(this.storageKey);
        }
      }
    } catch {
      // Ignore storage access errors
    }
  }

  clearStagedStorage() {
    try {
      if (typeof window !== "undefined" && window.sessionStorage) {
        window.sessionStorage.removeItem(this.storageKey);
      }
    } catch {
      // Ignore storage access errors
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
    const stagedIds = new Set(this.stagedPreferences.map((p) => p.subjectId));
    return items.map((subj) => {
      const description = decodeRichText(subj.description);
      const objectives = decodeRichText(subj.objectives);
      const technologyTags = String(subj.technologies || "")
        .split(/[,;/]+/)
        .map((tag) => tag.trim())
        .filter(Boolean);
      const isAdded = stagedIds.has(subj.id);
      return {
        ...subj,
        title: subj.title || "Untitled Subject",
        description,
        objectives,
        technologyTags,
        hasTechnologyTags: technologyTags.length > 0,
        displayStatus: subj.status || "Disponible",
        displaySupervisor:
          (subj.supervisorName || "").trim() || "Unassigned Supervisor",
        hasSpecialty: Boolean((subj.specialty || "").trim()),
        hasDetails: Boolean(objectives || technologyTags.length > 0),
        isAddedToPreferences: isAdded,
        showLimitWarning: subj.id === this.limitWarningSubjectId,
        preferenceButtonLabel: isAdded
          ? "Added to Preferences"
          : "Add to Preferences",
        preferenceButtonClass: isAdded
          ? "pg-btn pg-btn-secondary sp-cat-btn-added"
          : "pg-btn pg-btn-primary sp-cat-btn",
        cardClass: isAdded ? "sp-cat-card sp-cat-card-added" : "sp-cat-card"
      };
    });
  }

  get supervisorFilterOptions() {
    const values = Array.from(
      new Set(
        this.availableSubjects
          .map((subj) => (subj.supervisorName || "").trim())
          .filter(Boolean)
      )
    ).sort((a, b) => a.localeCompare(b));
    return values.map((val) => ({ label: val, value: val }));
  }

  get hasAvailableSubjects() {
    return this.availableSubjects.length > 0;
  }

  get filteredAvailableSubjects() {
    const term = (this.subjectSearchTerm || "").trim().toLowerCase();
    const supFilter = (this.subjectSupervisorFilter || "").trim().toLowerCase();

    const filtered = this.availableSubjects.filter((subj) => {
      if (
        supFilter &&
        (subj.supervisorName || "").trim().toLowerCase() !== supFilter
      ) {
        return false;
      }
      if (!term) {
        return true;
      }
      const title = (subj.title || "").toLowerCase();
      const supervisor = (subj.supervisorName || "").toLowerCase();
      const specialty = (subj.specialty || "").toLowerCase();
      const technologies = (subj.technologies || "").toLowerCase();
      return (
        title.includes(term) ||
        supervisor.includes(term) ||
        specialty.includes(term) ||
        technologies.includes(term)
      );
    });

    const sorted = [...filtered];
    sorted.sort((a, b) => {
      if (this.subjectSortBy === "titleDesc") {
        return (b.title || "").localeCompare(a.title || "");
      }
      if (this.subjectSortBy === "supervisorAsc") {
        const supCmp = (a.supervisorName || "").localeCompare(
          b.supervisorName || ""
        );
        return supCmp !== 0
          ? supCmp
          : (a.title || "").localeCompare(b.title || "");
      }
      if (this.subjectSortBy === "specialtyAsc") {
        const specCmp = (a.specialty || "").localeCompare(b.specialty || "");
        return specCmp !== 0
          ? specCmp
          : (a.title || "").localeCompare(b.title || "");
      }
      return (a.title || "").localeCompare(b.title || "");
    });
    return sorted;
  }

  get hasFilteredAvailableSubjects() {
    return this.filteredAvailableSubjects.length > 0;
  }

  get availableSubjectsCount() {
    return this.availableSubjects.length;
  }

  get filteredAvailableSubjectsCount() {
    return this.filteredAvailableSubjects.length;
  }

  get hasActiveSubjectFilters() {
    return (
      Boolean((this.subjectSearchTerm || "").trim()) ||
      Boolean(this.subjectSupervisorFilter) ||
      this.subjectSortBy !== "titleAsc"
    );
  }

  get showAssignedSection() {
    return this.section === "all" || this.section === "assigned";
  }

  get showProposalsSection() {
    return this.section === "all" || this.section === "proposals";
  }

  get showPreferencesSection() {
    return this.section === "all" || this.section === "preferences";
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
      case "preferences":
        return "My Subject Preferences";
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
      case "preferences":
        return "Manage your selected PFE subjects and assign unique priorities from 1 to 10";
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

  get maxPreferences() {
    return MAX_PREFERENCES;
  }

  get stagedPreferencesCount() {
    return this.stagedPreferences.length;
  }

  get hasStagedPreferences() {
    return this.stagedPreferences.length > 0;
  }

  get hasSavedPreferences() {
    return this.savedPreferences.length > 0;
  }

  get orderedPreferences() {
    const analysis = this.analyzePriorities(this.stagedPreferences);
    const supervisorBySubjectId = new Map(
      (this.pfeData?.availableSubjects || []).map((subj) => [
        subj.id,
        subj.supervisorName || ""
      ])
    );
    return [...this.stagedPreferences]
      .sort((a, b) => {
        const ra =
          Number.isFinite(Number(a.rank)) && a.rank !== ""
            ? Number(a.rank)
            : 999;
        const rb =
          Number.isFinite(Number(b.rank)) && b.rank !== ""
            ? Number(b.rank)
            : 999;
        return ra - rb;
      })
      .map((item) => {
        const rankStr = String(item.rank ?? "").trim();
        const isInt = /^\d+$/.test(rankStr);
        const rankNum = isInt ? Number(rankStr) : NaN;
        const isValidRank =
          Number.isInteger(rankNum) &&
          rankNum >= 1 &&
          rankNum <= MAX_PREFERENCES;
        const isInvalid = analysis.invalidSubjectIds.has(item.subjectId);
        return {
          ...item,
          supervisorName:
            item.supervisorName ||
            supervisorBySubjectId.get(item.subjectId) ||
            "",
          priorityLabel: isValidRank
            ? ORDINAL_PRIORITY_LABELS[rankNum]
            : "Invalid Priority",
          isRankInvalid: isInvalid,
          rankInputClass: isInvalid
            ? "sp-rank-input sp-rank-input-invalid"
            : "sp-rank-input"
        };
      });
  }

  get isCurrentSetAlreadySaved() {
    if (
      this.savedPreferences.length !== MAX_PREFERENCES ||
      this.stagedPreferences.length !== MAX_PREFERENCES
    ) {
      return false;
    }
    const savedBySubjectId = new Map(
      this.savedPreferences.map((item) => [item.subjectId, Number(item.rank)])
    );
    if (savedBySubjectId.size !== MAX_PREFERENCES) {
      return false;
    }
    const seenStagedIds = new Set();
    for (const item of this.stagedPreferences) {
      const rankStr = String(item.rank ?? "").trim();
      if (!/^\d+$/.test(rankStr) || seenStagedIds.has(item.subjectId)) {
        return false;
      }
      seenStagedIds.add(item.subjectId);
      if (savedBySubjectId.get(item.subjectId) !== Number(rankStr)) {
        return false;
      }
    }
    return true;
  }

  get isPreferencesLocked() {
    return this.isCurrentSetAlreadySaved;
  }

  get showRemoveButtons() {
    return !this.isPreferencesLocked;
  }

  get isResetDisabled() {
    return this.isSavingPreferences || this.isPreferencesLocked;
  }

  get isSaveDisabled() {
    return (
      this.isSavingPreferences ||
      this.stagedPreferences.length !== MAX_PREFERENCES ||
      this.isCurrentSetAlreadySaved
    );
  }

  get showSavedButtonIcon() {
    return !this.isSavingPreferences && this.isCurrentSetAlreadySaved;
  }

  get saveButtonLabel() {
    if (this.isSavingPreferences) {
      return "Saving...";
    }
    if (this.isCurrentSetAlreadySaved) {
      return "Preferences Saved";
    }
    return "Save Preferences";
  }

  get hasIndividualProposal() {
    return Boolean(this.individualProposal);
  }

  get isProposalHighlighted() {
    return Boolean(
      this.targetRecordId && this.individualProposal?.Id === this.targetRecordId
    );
  }

  get hasIndividualPfeActif() {
    return Boolean(this.individualPfeActif);
  }

  get proposalQuotaBadge() {
    return this.hasIndividualProposal ? "Active: 1 / 1" : "Active: 0 / 1";
  }

  get individualSupervisorName() {
    return this.individualProposal?.Encadrant__r?.Name || "—";
  }

  get proposalOverallBadgeClass() {
    return getProposalBadgeClass(this.individualProposal?.Statut__c);
  }

  get proposalTeacherBadgeClass() {
    return getProposalBadgeClass(
      this.individualProposal?.Validation_Encadrant__c
    );
  }

  get proposalResponsibleBadgeClass() {
    return getProposalBadgeClass(
      this.individualProposal?.D_cision_responsable__c
    );
  }

  get proposalTechnologyTags() {
    const raw = this.individualProposal?.Technologies_utilisees__c || "";
    return raw
      .split(/[,;/]+/)
      .map((tag) => tag.trim())
      .filter(Boolean);
  }

  get hasProposalTechnologyTags() {
    return this.proposalTechnologyTags.length > 0;
  }

  get hasProposalDetails() {
    const p = this.individualProposal;
    return Boolean(
      p &&
      (p.Description__c ||
        p.Objectifs_du_sujet__c ||
        p.Probl_matique_du_sujet__c ||
        p.Specialite__c ||
        p.Technologies_utilisees__c ||
        p.Commentaire_responsable__c)
    );
  }

  get isModificationRequested() {
    return (
      this.individualProposal?.D_cision_responsable__c ===
        "Modification demandée" ||
      this.individualProposal?.Statut__c === "Modification demandée"
    );
  }

  get isSupervisorRefused() {
    return this.individualProposal?.Validation_Encadrant__c === "Refusé";
  }

  get submitProposalButtonLabel() {
    return this.isSubmittingProposal ? "Submitting..." : "Submit Proposal";
  }

  get resubmitButtonLabel() {
    return this.isSubmittingProposal ? "Resubmitting..." : "Resubmit Proposal";
  }

  get changeSupervisorButtonLabel() {
    return this.isSubmittingProposal ? "Updating..." : "Change Supervisor";
  }

  get hasStudentSpecialty() {
    return Boolean(this.studentSpecialty);
  }

  get filteredSupervisors() {
    const query = String(this.supervisorSearchTerm || "")
      .trim()
      .toLowerCase();
    const matches = !query
      ? this.supervisors
      : this.supervisors.filter(
          (sup) =>
            sup.name.toLowerCase().includes(query) ||
            sup.grade.toLowerCase().includes(query)
        );
    return matches.map((sup, idx) => {
      const isSelected = sup.id === this.proposalSupervisorId;
      const isHighlighted = idx === this.highlightedSupervisorIndex;
      const classes = ["sp-supervisor-option"];
      if (isSelected) {
        classes.push("sp-supervisor-option-selected");
      }
      if (isHighlighted) {
        classes.push("sp-supervisor-option-highlighted");
      }
      return {
        ...sup,
        optionId: `sp-sup-opt-${sup.id}`,
        isSelected,
        optionClass: classes.join(" ")
      };
    });
  }

  get hasFilteredSupervisors() {
    return this.filteredSupervisors.length > 0;
  }

  get selectedSupervisor() {
    return (
      this.supervisors.find((sup) => sup.id === this.proposalSupervisorId) ||
      null
    );
  }

  get activeSupervisorOptionId() {
    const list = this.filteredSupervisors;
    if (
      this.highlightedSupervisorIndex >= 0 &&
      this.highlightedSupervisorIndex < list.length
    ) {
      return list[this.highlightedSupervisorIndex].optionId;
    }
    return "";
  }

  get showSupervisorValidationError() {
    return this.hasAttemptedProposalSubmit && !this.proposalSupervisorId;
  }

  async loadIndividualProposalData() {
    this.isProposalLoading = true;
    try {
      const [dashRes, supervisors] = await Promise.all([
        etudiantDashboard(),
        listeEnseignants()
      ]);
      const supervisorList = Array.isArray(supervisors) ? supervisors : [];
      this.supervisors = supervisorList.map((ens) => ({
        id: ens.Id,
        name: ens.Name || "",
        grade: ens.Grade__c || "",
        label: ens.Grade__c ? `${ens.Name} (${ens.Grade__c})` : ens.Name || ""
      }));
      this.supervisorOptions = this.supervisors.map((sup) => ({
        label: sup.label,
        value: sup.id
      }));
      if (dashRes?.ok) {
        this.studentSpecialty = dashRes.etudiant?.Sp_cialit__r?.Name || "";
        this.individualProposal = dashRes.propositionActive || null;
        this.individualPfeActif = dashRes.pfeActif || null;
        if (this.individualProposal) {
          this.proposalTitle = this.individualProposal.Name || "";
          this.proposalDescription =
            this.individualProposal.Description__c || "";
          this.proposalObjectives =
            this.individualProposal.Objectifs_du_sujet__c || "";
          this.proposalProblem =
            this.individualProposal.Probl_matique_du_sujet__c || "";
          this.proposalTechnologies =
            this.individualProposal.Technologies_utilisees__c || "";
        }
      } else if (dashRes?.message) {
        this.proposalErrorMessage = dashRes.message;
      }
    } catch (err) {
      this.proposalErrorMessage =
        err?.body?.message ||
        err?.message ||
        "Unable to load individual proposal information.";
    } finally {
      this.isProposalLoading = false;
    }
  }

  handleProposalTitleChange(event) {
    this.proposalTitle = event.detail.value;
    this.proposalSuccessMessage = "";
    this.proposalErrorMessage = "";
    if (this.hasAttemptedProposalSubmit && event.target?.reportValidity) {
      event.target.reportValidity();
    }
  }

  handleProposalDescriptionChange(event) {
    this.proposalDescription = event.detail.value;
    this.proposalSuccessMessage = "";
  }

  handleProposalObjectivesChange(event) {
    this.proposalObjectives = event.detail.value;
    this.proposalSuccessMessage = "";
  }

  handleProposalProblemChange(event) {
    this.proposalProblem = event.detail.value;
    this.proposalSuccessMessage = "";
  }

  handleProposalTechnologiesChange(event) {
    this.proposalTechnologies = event.detail.value;
    this.proposalSuccessMessage = "";
  }

  handleSupervisorSearchFocus() {
    this.isSupervisorDropdownOpen = true;
  }

  handleSupervisorSearchInput(event) {
    this.supervisorSearchTerm = event.target.value || "";
    this.isSupervisorDropdownOpen = true;
    this.highlightedSupervisorIndex = -1;
    this.proposalSuccessMessage = "";
  }

  handleSupervisorSearchBlur() {
    this.isSupervisorDropdownOpen = false;
    this.highlightedSupervisorIndex = -1;
  }

  handleSupervisorOptionMouseDown(event) {
    event.preventDefault();
  }

  handleSelectSupervisor(event) {
    const selectedId = event.currentTarget.dataset.id;
    if (!selectedId) {
      return;
    }
    this.proposalSupervisorId = selectedId;
    this.isSupervisorDropdownOpen = false;
    this.highlightedSupervisorIndex = -1;
    this.proposalSuccessMessage = "";
    this.proposalErrorMessage = "";
  }

  handleClearSupervisor() {
    this.proposalSupervisorId = "";
    this.isSupervisorDropdownOpen = true;
    this.highlightedSupervisorIndex = -1;
    this.proposalSuccessMessage = "";
  }

  handleSupervisorSearchKeydown(event) {
    const list = this.filteredSupervisors;
    if (event.key === "ArrowDown") {
      event.preventDefault();
      this.isSupervisorDropdownOpen = true;
      if (list.length > 0) {
        this.highlightedSupervisorIndex =
          (this.highlightedSupervisorIndex + 1) % list.length;
      }
    } else if (event.key === "ArrowUp") {
      event.preventDefault();
      this.isSupervisorDropdownOpen = true;
      if (list.length > 0) {
        this.highlightedSupervisorIndex =
          this.highlightedSupervisorIndex <= 0
            ? list.length - 1
            : this.highlightedSupervisorIndex - 1;
      }
    } else if (event.key === "Enter" && this.isSupervisorDropdownOpen) {
      if (
        this.highlightedSupervisorIndex >= 0 &&
        this.highlightedSupervisorIndex < list.length
      ) {
        event.preventDefault();
        this.proposalSupervisorId = list[this.highlightedSupervisorIndex].id;
        this.isSupervisorDropdownOpen = false;
        this.highlightedSupervisorIndex = -1;
        this.proposalErrorMessage = "";
      }
    } else if (event.key === "Escape") {
      this.isSupervisorDropdownOpen = false;
      this.highlightedSupervisorIndex = -1;
    }
  }

  handleNewSupervisorChange(event) {
    this.newSupervisorId = event.detail.value;
    this.proposalSuccessMessage = "";
  }

  handleOpenCreateProposalModal() {
    if (this.hasIndividualProposal || this.hasIndividualPfeActif) {
      return;
    }
    this.hasAttemptedProposalSubmit = false;
    this.supervisorSearchTerm = "";
    this.isSupervisorDropdownOpen = false;
    this.highlightedSupervisorIndex = -1;
    this.proposalErrorMessage = "";
    this.proposalSuccessMessage = "";
    this.isCreateProposalModalOpen = true;
  }

  handleCloseCreateProposalModal() {
    if (this.isSubmittingProposal) {
      return;
    }
    this.hasAttemptedProposalSubmit = false;
    this.isSupervisorDropdownOpen = false;
    this.highlightedSupervisorIndex = -1;
    this.isCreateProposalModalOpen = false;
    this.proposalErrorMessage = "";
  }

  async handleCreateProposal() {
    if (this.isSubmittingProposal) {
      return;
    }
    this.hasAttemptedProposalSubmit = true;
    this.proposalErrorMessage = "";
    this.proposalSuccessMessage = "";
    Promise.resolve().then(() => {
      const requiredFields = this.template.querySelectorAll(
        ".sp-create-required"
      );
      requiredFields.forEach((field) => {
        if (typeof field.reportValidity === "function") {
          field.reportValidity();
        }
      });
    });
    if (!String(this.proposalTitle || "").trim()) {
      this.proposalErrorMessage = "Proposal title is required.";
      return;
    }
    if (!this.hasStudentSpecialty) {
      this.proposalErrorMessage =
        "Your academic specialty is missing from your profile. Please contact administration before submitting a proposal.";
      return;
    }
    if (!this.proposalSupervisorId) {
      this.proposalErrorMessage = "Please select a requested supervisor.";
      return;
    }
    this.isSubmittingProposal = true;
    try {
      const res = await creerProposition({
        titre: this.proposalTitle.trim(),
        description: this.proposalDescription,
        objectifs: this.proposalObjectives,
        problematique: this.proposalProblem,
        technologies: this.proposalTechnologies,
        specialite: this.studentSpecialty,
        enseignantId: this.proposalSupervisorId
      });
      if (res?.ok) {
        this.hasAttemptedProposalSubmit = false;
        this.isCreateProposalModalOpen = false;
        this.proposalSuccessMessage =
          "Your subject proposal has been submitted successfully.";
        await this.loadIndividualProposalData();
        publishRefresh([REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.PROJECTS]);
      } else {
        this.proposalErrorMessage =
          res?.message || "Unable to submit your subject proposal.";
      }
    } catch (err) {
      this.proposalErrorMessage =
        err?.body?.message ||
        err?.message ||
        "Unable to submit your subject proposal.";
    } finally {
      this.isSubmittingProposal = false;
    }
  }

  async handleResubmitProposal() {
    if (this.isSubmittingProposal || !this.individualProposal?.Id) {
      return;
    }
    this.proposalErrorMessage = "";
    this.proposalSuccessMessage = "";
    if (!String(this.proposalTitle || "").trim()) {
      this.proposalErrorMessage = "Proposal title is required.";
      return;
    }
    this.isSubmittingProposal = true;
    try {
      const res = await modifierProposition({
        sujetId: this.individualProposal.Id,
        titre: this.proposalTitle.trim(),
        description: this.proposalDescription,
        objectifs: this.proposalObjectives,
        problematique: this.proposalProblem,
        technologies: this.proposalTechnologies
      });
      if (res?.ok) {
        this.proposalSuccessMessage =
          "Your updated proposal has been resubmitted.";
        await this.loadIndividualProposalData();
        publishRefresh([REFRESH_DOMAIN.PROPOSALS]);
      } else {
        this.proposalErrorMessage =
          res?.message || "Unable to resubmit your proposal.";
      }
    } catch (err) {
      this.proposalErrorMessage =
        err?.body?.message ||
        err?.message ||
        "Unable to resubmit your proposal.";
    } finally {
      this.isSubmittingProposal = false;
    }
  }

  async handleChangeSupervisor() {
    if (this.isSubmittingProposal || !this.individualProposal?.Id) {
      return;
    }
    this.proposalErrorMessage = "";
    this.proposalSuccessMessage = "";
    if (!this.newSupervisorId) {
      this.proposalErrorMessage = "Please select a new supervisor.";
      return;
    }
    this.isSubmittingProposal = true;
    try {
      const res = await changerEnseignant({
        sujetId: this.individualProposal.Id,
        nouvelEnseignantId: this.newSupervisorId
      });
      if (res?.ok) {
        this.newSupervisorId = "";
        this.proposalSuccessMessage =
          "Supervisor updated and request sent for approval.";
        await this.loadIndividualProposalData();
        publishRefresh([REFRESH_DOMAIN.PROPOSALS]);
      } else {
        this.proposalErrorMessage =
          res?.message || "Unable to change supervisor.";
      }
    } catch (err) {
      this.proposalErrorMessage =
        err?.body?.message || err?.message || "Unable to change supervisor.";
    } finally {
      this.isSubmittingProposal = false;
    }
  }

  getNextAvailableRank() {
    const usedRanks = new Set(
      this.stagedPreferences.map((p) => Number(p.rank))
    );
    for (let r = 1; r <= MAX_PREFERENCES; r += 1) {
      if (!usedRanks.has(r)) {
        return r;
      }
    }
    return 1;
  }

  async handleAddToPreferences(event) {
    if (this.isPreferencesLocked) {
      return;
    }
    const subjectId = event.currentTarget.dataset.id;
    const subjectTitle = event.currentTarget.dataset.title || subjectId;
    const supervisorName = event.currentTarget.dataset.supervisor || "";
    if (!subjectId) {
      return;
    }
    if (this.stagedPreferences.some((item) => item.subjectId === subjectId)) {
      await this.removeSubjectById(subjectId);
      return;
    }
    if (this.stagedPreferences.length >= MAX_PREFERENCES) {
      this.limitWarningSubjectId = subjectId;
      return;
    }
    const nextRank = this.getNextAvailableRank();
    this.stagedPreferences = [
      ...this.stagedPreferences,
      { subjectId, title: subjectTitle, supervisorName, rank: nextRank }
    ];
    this.hasLoadedStagedFromStorage = true;
    this.preferencesError = "";
    this.preferencesSuccess = "";
    this.limitWarningSubjectId = "";
    this.persistStagedToStorage();
    this.showToast(
      "Added to Preferences",
      `"${subjectTitle}" staged with priority ${nextRank}.`,
      "success"
    );
  }

  analyzePriorities(items) {
    const invalidSubjectIds = new Set();
    const rankToIds = new Map();
    let hasFormatOrEmptyError = false;
    let hasRangeError = false;

    for (const item of items || []) {
      const raw = String(item.rank ?? "").trim();
      if (!raw || !/^\d+$/.test(raw)) {
        invalidSubjectIds.add(item.subjectId);
        hasFormatOrEmptyError = true;
        continue;
      }
      const num = Number(raw);
      if (!Number.isInteger(num) || num < 1 || num > MAX_PREFERENCES) {
        invalidSubjectIds.add(item.subjectId);
        hasRangeError = true;
        continue;
      }
      if (!rankToIds.has(num)) {
        rankToIds.set(num, []);
      }
      rankToIds.get(num).push(item.subjectId);
    }

    let hasDuplicateError = false;
    for (const ids of rankToIds.values()) {
      if (ids.length > 1) {
        hasDuplicateError = true;
        for (const id of ids) {
          invalidSubjectIds.add(id);
        }
      }
    }

    let message = "";
    if (hasFormatOrEmptyError) {
      message =
        "Priorities must be whole numbers between 1 and 10 (no decimals or empty values).";
    } else if (hasRangeError) {
      message = "Priorities must be between 1 and 10.";
    } else if (hasDuplicateError) {
      message =
        "Duplicate priorities detected. Each subject must have a unique priority from 1 to 10.";
    }

    return {
      valid: invalidSubjectIds.size === 0,
      invalidSubjectIds,
      message
    };
  }

  validatePreferences(items) {
    if (!Array.isArray(items) || items.length !== MAX_PREFERENCES) {
      return {
        valid: false,
        message: "Please select exactly 10 subjects before saving."
      };
    }
    const seenSubjects = new Set();
    for (const item of items) {
      if (!item.subjectId || seenSubjects.has(item.subjectId)) {
        return {
          valid: false,
          message: "Each selected subject must be unique."
        };
      }
      seenSubjects.add(item.subjectId);
    }
    const analysis = this.analyzePriorities(items);
    if (!analysis.valid) {
      return { valid: false, message: analysis.message };
    }
    return { valid: true, message: "" };
  }

  handleRankChange(event) {
    if (this.isPreferencesLocked) {
      return;
    }
    const subjectId = event.currentTarget.dataset.id;
    const rawValue = event.target.value;
    this.stagedPreferences = this.stagedPreferences.map((item) => {
      if (item.subjectId !== subjectId) {
        return item;
      }
      return { ...item, rank: rawValue };
    });
    this.hasLoadedStagedFromStorage = true;
    this.preferencesSuccess = "";
    const analysis = this.analyzePriorities(this.stagedPreferences);
    this.preferencesError = analysis.message;
    this.persistStagedToStorage();
  }

  async handleRemovePreference(event) {
    const subjectId = event.currentTarget.dataset.id;
    await this.removeSubjectById(subjectId);
  }

  async removeSubjectById(subjectId) {
    if (this.isPreferencesLocked) {
      return;
    }
    const target = this.stagedPreferences.find(
      (item) => item.subjectId === subjectId
    );
    if (!target) {
      return;
    }
    if (target.id) {
      const confirmed = await LightningConfirm.open({
        label: "Remove Saved Preference",
        message: `Remove "${target.title}" from your saved preferences? You can select a replacement subject from Available Subjects before saving again.`,
        variant: "headerless"
      });
      if (!confirmed) {
        return;
      }
      this.isSavingPreferences = true;
      try {
        await removePreference({ preferenceId: target.id });
        this.stagedPreferences = this.stagedPreferences.filter(
          (item) => item.subjectId !== subjectId
        );
        this.hasLoadedStagedFromStorage = true;
        this.preferencesError = "";
        this.preferencesSuccess = "";
        this.limitWarningSubjectId = "";
        this.persistStagedToStorage();
        if (this.wiredPreferencesResult) {
          await refreshApex(this.wiredPreferencesResult);
        }
        this.showToast(
          "Removed from Preferences",
          `"${target.title}" has been removed. You can select another subject.`,
          "success"
        );
      } catch (error) {
        const msg =
          error?.body?.message ||
          error?.message ||
          "Unable to remove preference.";
        this.preferencesSuccess = "";
        this.preferencesError = msg;
        this.showToast("Remove Failed", msg, "error");
      } finally {
        this.isSavingPreferences = false;
      }
      return;
    }
    this.stagedPreferences = this.stagedPreferences.filter(
      (item) => item.subjectId !== subjectId
    );
    this.hasLoadedStagedFromStorage = true;
    this.preferencesError = "";
    this.preferencesSuccess = "";
    this.limitWarningSubjectId = "";
    this.persistStagedToStorage();
    this.showToast(
      "Removed from Preferences",
      `"${target.title}" removed from staged preferences.`,
      "info"
    );
  }

  handleResetPreferences() {
    if (this.isPreferencesLocked) {
      return;
    }
    this.clearStagedStorage();
    this.hasLoadedStagedFromStorage = false;
    this.stagedPreferences = this.savedPreferences.map((item) => ({
      ...item
    }));
    this.preferencesError = "";
    this.preferencesSuccess = "";
    this.limitWarningSubjectId = "";
  }

  async handleSavePreferences() {
    if (this.isSavingPreferences || this.isCurrentSetAlreadySaved) {
      return;
    }
    this.preferencesError = "";
    this.preferencesSuccess = "";
    const validation = this.validatePreferences(this.stagedPreferences);
    if (!validation.valid) {
      this.preferencesError = validation.message;
      this.showToast("Invalid Preferences", validation.message, "error");
      return;
    }
    const subjectIds = this.stagedPreferences.map((item) => item.subjectId);
    const ranks = this.stagedPreferences.map((item) => Number(item.rank));

    this.isSavingPreferences = true;
    try {
      await savePreferences({ subjectIds, ranks });
      this.clearStagedStorage();
      this.hasLoadedStagedFromStorage = false;
      if (this.wiredPreferencesResult) {
        await refreshApex(this.wiredPreferencesResult);
      }
      this.preferencesError = "";
      this.preferencesSuccess =
        "Your subject preferences have been saved successfully.";
      this.showToast(
        "Preferences Saved",
        "Your subject preferences have been saved successfully.",
        "success"
      );
    } catch (error) {
      const msg =
        error?.body?.message ||
        error?.message ||
        "Unable to save subject preferences.";
      this.preferencesSuccess = "";
      this.preferencesError = msg;
      this.showToast("Save Failed", msg, "error");
    } finally {
      this.isSavingPreferences = false;
    }
  }

  handleSubjectSearchChange(event) {
    this.subjectSearchTerm = event.target.value || "";
  }

  handleSubjectSupervisorFilterChange(event) {
    this.subjectSupervisorFilter = event.target.value || "";
  }

  handleSubjectSortChange(event) {
    this.subjectSortBy = event.target.value || "titleAsc";
  }

  handleClearSubjectFilters() {
    this.subjectSearchTerm = "";
    this.subjectSupervisorFilter = "";
    this.subjectSortBy = "titleAsc";
  }

  showToast(title, message, variant) {
    this.dispatchEvent(
      new ShowToastEvent({
        title,
        message,
        variant
      })
    );
  }
}
