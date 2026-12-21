import { LightningElement, wire } from "lwc";
import { CurrentPageReference } from "lightning/navigation";
import { refreshApex } from "@salesforce/apex";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import getProposalsAndCatalogue from "@salesforce/apex/ResponsiblePortalController.getProposalsAndCatalogue";
import toutesPropositions from "@salesforce/apex/PropositionSujetController.toutesPropositions";
import responsableAccepte from "@salesforce/apex/PropositionSujetController.responsableAccepte";
import responsableRefuse from "@salesforce/apex/PropositionSujetController.responsableRefuse";
import responsableDemandeModification from "@salesforce/apex/PropositionSujetController.responsableDemandeModification";
import getTeacherPendingSubjects from "@salesforce/apex/SujetDecisionController.getPropositionsEnAttente";
import getTeacherReviewedSubjects from "@salesforce/apex/SujetDecisionController.getSujetsTraites";
import accepterSujet from "@salesforce/apex/SujetDecisionController.accepterSujet";
import refuserSujet from "@salesforce/apex/SujetDecisionController.refuserSujet";
import {
  REFRESH_DOMAIN,
  subscribeRefresh,
  publishRefresh
} from "c/portalRefreshBus";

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

function getDecisionBadgeClass(value) {
  if (value === "Approuvé" || value === "Accepté" || value === "Disponible") {
    return "rp-badge rp-badge-success";
  }
  if (value === "Refusé") {
    return "rp-badge rp-badge-danger";
  }
  if (value === "Modification demandée") {
    return "rp-badge rp-badge-warning";
  }
  return "rp-badge rp-badge-pending";
}

export default class ResponsibleProposals extends LightningElement {
  wiredResult;
  pageData;
  individualProposals = [];
  teacherPendingSubjects = [];
  teacherReviewedSubjects = [];
  teacherLoadWarning = "";
  searchTerm = "";
  searchTimer;
  errorMessage = "";
  successMessage = "";
  modalErrorMessage = "";
  isLoading = true;
  activeTab = "pending";

  selectedProposal = null;
  decisionValue = "Accepté";
  decisionComment = "";
  isSubmitting = false;

  decisionOptions = [
    { label: "Accept Proposal", value: "Accepté" },
    { label: "Request Modification", value: "Modification demandée" },
    { label: "Reject Proposal", value: "Refusé" }
  ];
  teacherDecisionOptions = [
    { label: "Accept Subject", value: "Accepté" },
    { label: "Reject Subject", value: "Refusé" }
  ];
  pendingMountRefresh = false;
  targetRecordId = "";
  hasHandledTargetRecord = false;
  unsubscribeRefresh;

  @wire(CurrentPageReference)
  handlePageReferenceChange(pageRef) {
    const stateRecordId = pageRef?.state?.recordId;
    const paramId =
      stateRecordId ||
      (typeof window !== "undefined"
        ? new URLSearchParams(window.location.search).get("recordId")
        : "");
    if (paramId && paramId !== this.targetRecordId) {
      this.targetRecordId = paramId;
      this.hasHandledTargetRecord = false;
      this.focusTargetProposalIfReady();
    }
  }

  connectedCallback() {
    this.pendingMountRefresh = true;
    this.loadAllPendingData();
    this.unsubscribeRefresh = subscribeRefresh(
      [
        REFRESH_DOMAIN.PROPOSALS,
        REFRESH_DOMAIN.SUBJECTS,
        REFRESH_DOMAIN.PROJECTS
      ],
      () => {
        this.loadAllPendingData();
        if (this.wiredResult) {
          refreshApex(this.wiredResult);
        }
      }
    );
  }

  async loadAllPendingData() {
    await Promise.all([
      this.loadIndividualProposals(),
      this.loadTeacherPendingSubjects(),
      this.loadTeacherReviewedSubjects()
    ]);
    this.focusTargetProposalIfReady();
  }

  disconnectedCallback() {
    if (this.searchTimer) {
      window.clearTimeout(this.searchTimer);
    }
    if (this.unsubscribeRefresh) {
      this.unsubscribeRefresh();
    }
  }

  async loadIndividualProposals() {
    try {
      const rows = await toutesPropositions({ motCle: this.searchTerm });
      this.individualProposals = (rows || []).map((row) => {
        const status = row.Statut__c || "En attente";
        const teacherDecision = row.Validation_Encadrant__c || "En attente";
        const responsibleDecision = row.D_cision_responsable__c || "En attente";
        return {
          id: row.Id,
          sourceType: "student",
          isStudentProposal: true,
          isTeacherSubject: false,
          sourceLabel: "Student Proposal",
          sourceBadgeClass: "rp-source-chip rp-source-student",
          title: row.Name,
          studentName: row.Etudiant_proposant__r?.Name || "—",
          studyPath: row.Etudiant_proposant__r?.Type_Etudiant__c || "",
          supervisorName: row.Encadrant__r?.Name || "",
          specialtyName: row.Specialite__c || "",
          submissionDate: row.Date_de_proposition__c || "",
          description: row.Description__c || "",
          objectives: decodeRichText(row.Objectifs_du_sujet__c),
          problemStatement: decodeRichText(row.Probl_matique_du_sujet__c),
          technologies: row.Technologies_utilisees__c || "",
          status,
          teacherDecision,
          responsibleDecision,
          statusBadgeClass: getDecisionBadgeClass(status),
          teacherBadgeClass: getDecisionBadgeClass(teacherDecision),
          responsibleBadgeClass: getDecisionBadgeClass(responsibleDecision),
          comment: row.Commentaire_responsable__c || ""
        };
      });
      this.errorMessage = "";
      this.focusTargetProposalIfReady();
    } catch (err) {
      this.individualProposals = [];
      this.errorMessage =
        err?.body?.message ||
        err?.message ||
        "Unable to load individual proposals.";
    } finally {
      this.isLoading = false;
    }
  }

  mapTeacherSubject(row, isReviewed) {
    const status = row.Statut__c || "En attente";
    const studyPath = row.Study_Path__c || "";
    const lmdSpecs = row.Specialites_LMD__c || "";
    const ingSpecs = row.Specialites_INGENIEUR__c || "";
    const firstDecision = row.D_cision_responsable__c || "En attente";
    const secondDecision = row.Decision_Responsable_2__c || "En attente";
    const isBothPath = studyPath === "BOTH";
    const hasFirstDecisionRecorded = Boolean(
      row.Decision_prise_par__c ||
      (firstDecision && firstDecision !== "En attente")
    );
    const isAwaitingSecondApproval = Boolean(
      isReviewed && isBothPath && status === "En attente"
    );
    const responsibleDecision = isReviewed
      ? status === "Refusé"
        ? "Refusé"
        : "Accepté"
      : "En attente";

    let specialtySummary = "";
    if (isBothPath) {
      const parts = [];
      if (lmdSpecs) parts.push(`LMD: ${lmdSpecs}`);
      if (ingSpecs) parts.push(`INGENIEUR: ${ingSpecs}`);
      specialtySummary = parts.join(" | ");
    } else if (studyPath === "LMD") {
      specialtySummary = lmdSpecs;
    } else if (studyPath === "INGENIEUR") {
      specialtySummary = ingSpecs;
    }

    return {
      id: row.Id,
      sourceType: "teacher",
      isStudentProposal: false,
      isTeacherSubject: true,
      sourceLabel: "Teacher Subject",
      sourceBadgeClass: "rp-source-chip rp-source-teacher",
      title: row.Name,
      studentName: "",
      proposerName: row.Encadrant__r?.Name || "—",
      supervisorName: row.Encadrant__r?.Name || "",
      studyPath,
      isBothPath,
      isAwaitingSecondApproval,
      specialtiesLmd: lmdSpecs,
      specialtiesIng: ingSpecs,
      specialtyName: specialtySummary,
      submissionDate: row.Date_de_proposition__c || "",
      description: row.Description__c || "",
      objectives: "",
      problemStatement: "",
      technologies: "",
      status,
      firstDecision,
      secondDecision,
      hasFirstDecisionRecorded,
      responsibleDecision,
      statusBadgeClass: getDecisionBadgeClass(status),
      firstDecisionBadgeClass: getDecisionBadgeClass(firstDecision),
      secondDecisionBadgeClass: getDecisionBadgeClass(secondDecision),
      comment: row.Commentaire_responsable__c || ""
    };
  }

  async loadTeacherPendingSubjects() {
    try {
      const rows = await getTeacherPendingSubjects();
      this.teacherLoadWarning = "";
      this.teacherPendingSubjects = (rows || []).map((row) =>
        this.mapTeacherSubject(row, false)
      );
    } catch (err) {
      this.teacherPendingSubjects = [];
      this.teacherLoadWarning =
        err?.body?.message ||
        err?.message ||
        "Unable to load teacher pending subjects.";
    }
  }

  async loadTeacherReviewedSubjects() {
    try {
      const rows = await getTeacherReviewedSubjects();
      this.teacherReviewedSubjects = (rows || []).map((row) =>
        this.mapTeacherSubject(row, true)
      );
    } catch {
      this.teacherReviewedSubjects = [];
    }
  }

  @wire(getProposalsAndCatalogue)
  wiredProposals(result) {
    this.wiredResult = result;
    const { data, error } = result;
    if (data) {
      this.pageData = data;
      this.errorMessage = "";
      this.isLoading = false;
    } else if (error) {
      this.pageData = undefined;
      this.errorMessage =
        error?.body?.message ||
        error?.message ||
        "Unable to load subject proposals.";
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

  get isPendingTab() {
    return this.activeTab === "pending";
  }

  get isReviewedTab() {
    return this.activeTab === "reviewed";
  }

  get isCatalogueTab() {
    return this.activeTab === "catalogue";
  }

  get pendingTabClass() {
    return this.isPendingTab ? "rp-tab rp-tab-active" : "rp-tab";
  }

  get reviewedTabClass() {
    return this.isReviewedTab ? "rp-tab rp-tab-active" : "rp-tab";
  }

  get catalogueTabClass() {
    return this.isCatalogueTab ? "rp-tab rp-tab-active" : "rp-tab";
  }

  filterTeacherListBySearch(list) {
    const term = (this.searchTerm || "").trim().toLowerCase();
    if (!term) {
      return list;
    }
    return list.filter((subj) =>
      (subj.title || "").toLowerCase().includes(term)
    );
  }

  dedupeById(items, excludedIds) {
    const result = [];
    const seen = new Set(excludedIds || []);
    for (const item of items) {
      if (!seen.has(item.id)) {
        seen.add(item.id);
        result.push(item);
      }
    }
    return result;
  }

  get pendingProposals() {
    const studentPending = this.individualProposals.filter(
      (p) => p.responsibleDecision === "En attente"
    );
    const teacherPending = this.filterTeacherListBySearch(
      this.teacherPendingSubjects
    );
    return this.dedupeById([...studentPending, ...teacherPending]);
  }

  get reviewedProposals() {
    const studentReviewed = this.individualProposals.filter(
      (p) => p.responsibleDecision && p.responsibleDecision !== "En attente"
    );
    const teacherReviewed = this.filterTeacherListBySearch(
      this.teacherReviewedSubjects
    );
    const pendingIds = new Set(this.pendingProposals.map((p) => p.id));
    return this.dedupeById(
      [...studentReviewed, ...teacherReviewed],
      pendingIds
    );
  }

  get allProposals() {
    return this.dedupeById([
      ...this.pendingProposals,
      ...this.reviewedProposals
    ]);
  }

  get catalogueSubjects() {
    const items = (this.pageData?.catalogueSubjects || []).filter((subj) => {
      if (
        subj.proposalOrigin === "Enseignant" &&
        (subj.status === "En attente" || subj.status === "Refusé")
      ) {
        return false;
      }
      return true;
    });
    return items.map((subj) => {
      const objectives = decodeRichText(subj.objectives);
      return {
        ...subj,
        objectives,
        statusBadgeClass: subj.status
          ? getDecisionBadgeClass(subj.status)
          : "rp-badge rp-badge-pending",
        hasMeta: Boolean(
          subj.supervisorName ||
          subj.specialty ||
          subj.proposalOrigin ||
          subj.proposalDate
        ),
        hasDetails: Boolean(objectives || subj.technologies)
      };
    });
  }

  get displayedProposals() {
    return this.isPendingTab ? this.pendingProposals : this.reviewedProposals;
  }

  get hasDisplayedProposals() {
    return this.displayedProposals.length > 0;
  }

  get hasCatalogueSubjects() {
    return this.catalogueSubjects.length > 0;
  }

  get warnings() {
    const list = [...(this.pageData?.warnings || [])];
    if (this.teacherLoadWarning) {
      list.push(this.teacherLoadWarning);
    }
    return list;
  }

  get hasWarnings() {
    return this.warnings.length > 0;
  }

  get isModalOpen() {
    return Boolean(this.selectedProposal);
  }

  get showProposalSearch() {
    return !this.isLoading && !this.errorMessage && !this.isCatalogueTab;
  }

  get canDecideSelected() {
    return this.selectedProposal?.responsibleDecision === "En attente";
  }

  get activeDecisionOptions() {
    return this.selectedProposal?.isTeacherSubject
      ? this.teacherDecisionOptions
      : this.decisionOptions;
  }

  get commentInputLabel() {
    return this.selectedProposal?.isTeacherSubject
      ? "Decision Comment (required for Rejection)"
      : "Decision Comment (required for Rejection or Modification)";
  }

  get submitDecisionLabel() {
    return this.isSubmitting ? "Submitting..." : "Submit Decision";
  }

  handleSearchChange(event) {
    this.searchTerm = event.detail?.value ?? event.target?.value ?? "";
    window.clearTimeout(this.searchTimer);
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this.searchTimer = window.setTimeout(() => {
      this.loadIndividualProposals();
    }, 300);
  }

  handleTabClick(event) {
    const tab = event.currentTarget.dataset.tab;
    if (tab) {
      this.activeTab = tab;
    }
  }

  handleOpenProposal(event) {
    const id = event.currentTarget.dataset.id;
    const found = this.allProposals.find((p) => p.id === id);
    if (found) {
      this.openProposalModal(found);
    }
  }

  openProposalModal(found) {
    this.selectedProposal = found;
    this.decisionValue =
      found.responsibleDecision && found.responsibleDecision !== "En attente"
        ? found.responsibleDecision
        : "Accepté";
    this.decisionComment = found.isTeacherSubject ? "" : found.comment || "";
    this.modalErrorMessage = "";
  }

  focusTargetProposalIfReady() {
    if (
      !this.targetRecordId ||
      this.hasHandledTargetRecord ||
      this.allProposals.length === 0
    ) {
      return;
    }
    const found = this.allProposals.find((p) => p.id === this.targetRecordId);
    if (!found) {
      return;
    }
    this.hasHandledTargetRecord = true;
    this.activeTab =
      found.responsibleDecision === "En attente" ? "pending" : "reviewed";
    this.openProposalModal(found);
  }

  handleCloseModal() {
    this.selectedProposal = null;
    this.decisionComment = "";
    this.modalErrorMessage = "";
  }

  handleDecisionChange(event) {
    this.decisionValue = event.detail.value;
    this.modalErrorMessage = "";
  }

  handleCommentChange(event) {
    this.decisionComment = event.detail.value;
    this.modalErrorMessage = "";
  }

  async handleSubmitDecision() {
    if (!this.selectedProposal || this.isSubmitting) {
      return;
    }
    this.modalErrorMessage = "";
    this.successMessage = "";
    if (
      this.decisionValue !== "Accepté" &&
      !String(this.decisionComment || "").trim()
    ) {
      this.modalErrorMessage =
        "Please provide a comment when rejecting or requesting modifications.";
      return;
    }
    this.isSubmitting = true;
    try {
      let res;
      if (this.selectedProposal.isTeacherSubject) {
        if (this.decisionValue === "Accepté") {
          res = await accepterSujet({
            sujetId: this.selectedProposal.id,
            commentaire: this.decisionComment
          });
        } else {
          res = await refuserSujet({
            sujetId: this.selectedProposal.id,
            commentaire: this.decisionComment
          });
        }
      } else if (this.decisionValue === "Accepté") {
        res = await responsableAccepte({ sujetId: this.selectedProposal.id });
      } else if (this.decisionValue === "Modification demandée") {
        res = await responsableDemandeModification({
          sujetId: this.selectedProposal.id,
          commentaire: this.decisionComment
        });
      } else {
        res = await responsableRefuse({
          sujetId: this.selectedProposal.id,
          motif: this.decisionComment
        });
      }
      if (!res?.ok) {
        this.modalErrorMessage = res?.message || "Unable to save decision.";
        return;
      }
      if (
        this.selectedProposal.isTeacherSubject &&
        res?.statut === "En attente"
      ) {
        this.successMessage =
          "First approval recorded. Subject remains En attente for the second Responsible.";
      } else {
        this.successMessage = `Proposal decision saved (${this.decisionValue}).`;
      }
      this.showToast("Decision Saved", this.successMessage, "success");
      this.selectedProposal = null;
      this.decisionComment = "";
      await this.loadAllPendingData();
      if (this.wiredResult) {
        await refreshApex(this.wiredResult);
      }
      publishRefresh([
        REFRESH_DOMAIN.PROPOSALS,
        REFRESH_DOMAIN.SUBJECTS,
        REFRESH_DOMAIN.PROJECTS,
        REFRESH_DOMAIN.NOTIFICATIONS
      ]);
    } catch (err) {
      const msg =
        err?.body?.message || err?.message || "Unable to save decision.";
      this.modalErrorMessage = msg;
      this.showToast("Action Failed", msg, "error");
    } finally {
      this.isSubmitting = false;
    }
  }

  showToast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }
}
