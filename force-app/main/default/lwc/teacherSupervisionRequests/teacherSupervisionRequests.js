import { LightningElement, wire } from "lwc";
import { CurrentPageReference } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import demandesEnseignant from "@salesforce/apex/PropositionSujetController.demandesEnseignant";
import enseignantAccepte from "@salesforce/apex/PropositionSujetController.enseignantAccepte";
import enseignantRefuse from "@salesforce/apex/PropositionSujetController.enseignantRefuse";
import {
  REFRESH_DOMAIN,
  subscribeRefresh,
  publishRefresh
} from "c/portalRefreshBus";

function getDecisionBadgeClass(value) {
  if (value === "Approuvé" || value === "Accepté" || value === "Disponible") {
    return "tsr-badge tsr-badge-success";
  }
  if (value === "Refusé") {
    return "tsr-badge tsr-badge-danger";
  }
  if (value === "Modification demandée") {
    return "tsr-badge tsr-badge-warning";
  }
  return "tsr-badge tsr-badge-pending";
}

export default class TeacherSupervisionRequests extends LightningElement {
  rawRequests = [];
  isLoading = true;
  isSubmitting = false;
  errorMessage = "";
  successMessage = "";
  selectedRequest = null;
  reviewModalRequest = null;
  refusalComment = "";
  targetRecordId = "";
  unsubscribeRefresh;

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
    this.loadRequests();
    this.unsubscribeRefresh = subscribeRefresh(
      [REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.PROJECTS],
      () => {
        this.loadRequests();
      }
    );
  }

  disconnectedCallback() {
    if (this.unsubscribeRefresh) {
      this.unsubscribeRefresh();
    }
  }

  async loadRequests() {
    this.isLoading = true;
    try {
      const data = await demandesEnseignant();
      this.rawRequests = Array.isArray(data) ? data : [];
      this.errorMessage = "";
    } catch (err) {
      this.rawRequests = [];
      this.errorMessage =
        err?.body?.message ||
        err?.message ||
        "Unable to load supervision requests.";
    } finally {
      this.isLoading = false;
    }
  }

  get requests() {
    return this.rawRequests.map((item) => {
      const studentName = item.Etudiant_proposant__r
        ? item.Etudiant_proposant__r.Name ||
          [
            item.Etudiant_proposant__r.Prenom__c,
            item.Etudiant_proposant__r.Nom__c
          ]
            .filter(Boolean)
            .join(" ")
        : "—";
      const teacherDecision = item.Validation_Encadrant__c || "En attente";
      const status = item.Statut__c || "En attente";
      const responsibleDecision = item.D_cision_responsable__c || "En attente";
      const isHighlighted = Boolean(
        this.targetRecordId && item.Id === this.targetRecordId
      );
      return {
        id: item.Id,
        title: item.Name,
        studentName,
        studyPath: item.Etudiant_proposant__r?.Type_Etudiant__c || "",
        specialty: item.Specialite__c || "",
        submissionDate: item.Date_de_proposition__c || "",
        description: item.Description__c || "",
        objectives: item.Objectifs_du_sujet__c || "",
        problemStatement: item.Probl_matique_du_sujet__c || "",
        technologies: item.Technologies_utilisees__c || "",
        status,
        teacherDecision,
        responsibleDecision,
        statusBadgeClass: getDecisionBadgeClass(status),
        teacherBadgeClass: getDecisionBadgeClass(teacherDecision),
        responsibleBadgeClass: getDecisionBadgeClass(responsibleDecision),
        hasDetails: Boolean(
          item.Objectifs_du_sujet__c || item.Technologies_utilisees__c
        ),
        canDecide: teacherDecision === "En attente",
        isHighlighted,
        cardClass: isHighlighted
          ? "mp-card tsr-card tsr-card-highlighted"
          : "mp-card tsr-card"
      };
    });
  }

  get hasRequests() {
    return this.requests.length > 0;
  }

  get isRefuseModalOpen() {
    return Boolean(this.selectedRequest);
  }

  get isReviewModalOpen() {
    return Boolean(this.reviewModalRequest);
  }

  handleOpenReviewModal(event) {
    const sujetId = event.currentTarget.dataset.id;
    const found = this.requests.find((r) => r.id === sujetId);
    if (found) {
      this.reviewModalRequest = found;
      this.refusalComment = "";
      this.errorMessage = "";
      this.successMessage = "";
    }
  }

  handleCloseReviewModal() {
    if (this.isSubmitting) {
      return;
    }
    this.reviewModalRequest = null;
    this.refusalComment = "";
  }

  async handleAccept(event) {
    const sujetId =
      event?.currentTarget?.dataset?.id || this.reviewModalRequest?.id;
    if (!sujetId || this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    this.errorMessage = "";
    this.successMessage = "";
    try {
      const res = await enseignantAccepte({ sujetId });
      if (res?.ok) {
        this.reviewModalRequest = null;
        this.refusalComment = "";
        this.successMessage = "Supervision request accepted.";
        this.showToast("Accepted", this.successMessage, "success");
        await this.loadRequests();
        publishRefresh([REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.PROJECTS]);
      } else {
        this.errorMessage =
          res?.message || "Unable to accept supervision request.";
      }
    } catch (err) {
      this.errorMessage =
        err?.body?.message ||
        err?.message ||
        "Unable to accept supervision request.";
    } finally {
      this.isSubmitting = false;
    }
  }

  handleRefuseFromReview() {
    if (!this.reviewModalRequest || this.isSubmitting) {
      return;
    }
    this.selectedRequest = this.reviewModalRequest;
    this.handleConfirmRefuse();
  }

  handleOpenRefuseModal(event) {
    const sujetId = event.currentTarget.dataset.id;
    const found = this.requests.find((r) => r.id === sujetId);
    if (found) {
      this.selectedRequest = found;
      this.refusalComment = "";
      this.errorMessage = "";
      this.successMessage = "";
    }
  }

  handleCloseRefuseModal() {
    this.selectedRequest = null;
    this.refusalComment = "";
  }

  handleRefusalCommentChange(event) {
    this.refusalComment = event.detail.value;
  }

  async handleConfirmRefuse() {
    if (!this.selectedRequest || this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    this.errorMessage = "";
    this.successMessage = "";
    try {
      const res = await enseignantRefuse({
        sujetId: this.selectedRequest.id,
        commentaire: this.refusalComment || ""
      });
      if (res?.ok) {
        this.selectedRequest = null;
        this.reviewModalRequest = null;
        this.refusalComment = "";
        this.successMessage = "Supervision request refused.";
        this.showToast("Refused", this.successMessage, "info");
        await this.loadRequests();
        publishRefresh([REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.PROJECTS]);
      } else {
        this.errorMessage =
          res?.message || "Unable to refuse supervision request.";
      }
    } catch (err) {
      this.errorMessage =
        err?.body?.message ||
        err?.message ||
        "Unable to refuse supervision request.";
    } finally {
      this.isSubmitting = false;
    }
  }

  showToast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }
}
