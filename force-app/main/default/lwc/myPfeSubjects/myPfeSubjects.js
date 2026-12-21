import { LightningElement, api, wire } from "lwc";
import { CurrentPageReference } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import getMySubjects from "@salesforce/apex/MyPFESubjectsController.getMySubjects";
import getResponsibleTracksByUserIds from "@salesforce/apex/MyPFESubjectsController.getResponsibleTracksByUserIds";
import updateMySubject from "@salesforce/apex/MyPFESubjectsController.updateMySubject";
import archiveMySubject from "@salesforce/apex/MyPFESubjectsController.archiveMySubject";
import deleteMySubject from "@salesforce/apex/MyPFESubjectsController.deleteMySubject";
import {
  REFRESH_DOMAIN,
  subscribeRefresh,
  publishRefresh
} from "c/portalRefreshBus";

const CREATE_SUBJECT_FLOW_API_NAME = "Proposition_Sujet_PFE_Enseignant";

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
  if (value === "Accepté" || value === "Disponible") {
    return "mp-badge mp-badge-success";
  }
  if (value === "Refusé") {
    return "mp-badge mp-badge-error";
  }
  if (value === "En attente") {
    return "mp-badge mp-badge-warning";
  }
  return "mp-badge mp-badge-neutral";
}

function parseDecisionComments(rawComment, fallbackTrack) {
  const trimmed = (rawComment || "").trim();
  if (!trimmed) {
    return [];
  }

  const blockPattern =
    /\[Responsable\s+(LMD|INGENIEUR)\]\s*(?:\r?\n)?\s*(?:Commentaire\s*:\s*)?([\s\S]*?)(?=(?:\r?\n){2,}\[Responsable\s+(?:LMD|INGENIEUR)\]|$)/gi;
  const parsed = [];
  let match = blockPattern.exec(trimmed);
  let idx = 0;

  while (match !== null) {
    const track = match[1].toUpperCase();
    const text = (match[2] || "").trim();
    if (text) {
      parsed.push({
        key: `cmt-${idx}-${track}`,
        track,
        label: track,
        text
      });
      idx += 1;
    }
    match = blockPattern.exec(trimmed);
  }

  if (parsed.length > 0) {
    return parsed;
  }

  return [
    {
      key: "cmt-0",
      track: fallbackTrack || "",
      label: fallbackTrack || "Comment",
      text: trimmed
    }
  ];
}

function buildBothDecisionModel(subj, responsibleTracksByUserId) {
  const firstDecision = subj.D_cision_responsable__c || "En attente";
  const secondDecision = subj.Decision_Responsable_2__c || "En attente";

  const rawTrack = subj.Decision_prise_par__c
    ? responsibleTracksByUserId?.[subj.Decision_prise_par__c] || ""
    : "";
  const firstDecisionTrack =
    rawTrack === "LMD" || rawTrack === "INGENIEUR" ? rawTrack : "";
  const secondDecisionTrack =
    firstDecisionTrack === "LMD"
      ? "INGENIEUR"
      : firstDecisionTrack === "INGENIEUR"
        ? "LMD"
        : "";

  const hasInitialPendingTracks =
    !firstDecisionTrack &&
    firstDecision === "En attente" &&
    secondDecision === "En attente";

  const reviewSteps = hasInitialPendingTracks
    ? [
        {
          key: "step-1-LMD",
          stepNumber: "1",
          track: "LMD",
          decision: "En attente",
          badgeClass: getDecisionBadgeClass("En attente")
        },
        {
          key: "step-2-INGENIEUR",
          stepNumber: "2",
          track: "INGENIEUR",
          decision: "En attente",
          badgeClass: getDecisionBadgeClass("En attente")
        }
      ]
    : [
        {
          key: `step-1-${firstDecisionTrack || "1"}`,
          stepNumber: "1",
          track: firstDecisionTrack || "—",
          decision: firstDecision,
          badgeClass: getDecisionBadgeClass(firstDecision)
        },
        {
          key: `step-2-${secondDecisionTrack || "2"}`,
          stepNumber: "2",
          track: secondDecisionTrack || "—",
          decision: secondDecision,
          badgeClass: getDecisionBadgeClass(secondDecision)
        }
      ];

  const lmdSpecialties = subj.Specialites_LMD__c || "";
  const ingenieurSpecialties = subj.Specialites_INGENIEUR__c || "";
  const fallbackTrack =
    firstDecision !== "En attente" && secondDecision === "En attente"
      ? firstDecisionTrack
      : "";
  const decisionComments = parseDecisionComments(
    subj.Commentaire_responsable__c,
    fallbackTrack
  );
  const decisionComment = subj.Commentaire_responsable__c || "";
  const decisionCommentTrack =
    decisionComments.length > 0 ? decisionComments[0].track : "";

  return {
    firstDecision,
    secondDecision,
    firstDecisionTrack,
    secondDecisionTrack,
    hasInitialPendingTracks,
    reviewSteps,
    lmdSpecialties,
    ingenieurSpecialties,
    lmdSpecialtiesDisplay: lmdSpecialties || "—",
    ingenieurSpecialtiesDisplay: ingenieurSpecialties || "—",
    decisionComment,
    decisionCommentTrack,
    decisionComments,
    hasDecisionComments: decisionComments.length > 0
  };
}

export default class MyPfeSubjects extends LightningElement {
  searchTerm = "";
  isFlowModalOpen = false;
  flowErrorMessage = "";

  isEditModalOpen = false;
  isConfirmModalOpen = false;
  isSubmitting = false;
  modalErrorMessage = "";

  editForm = {
    id: null,
    title: "",
    description: "",
    objectives: "",
    technologies: ""
  };

  confirmState = {
    action: "",
    subjectId: null,
    title: "",
    message: "",
    confirmLabel: "",
    isDanger: false
  };

  subjects = [];
  responsibleTracksByUserId = {};
  errorMessage = "";
  isLoading = true;
  hasInitializedPageRef = false;
  unsubscribeRefresh;

  @api
  get hasOpenUnsavedForm() {
    return (
      this.isFlowModalOpen || this.isEditModalOpen || this.isConfirmModalOpen
    );
  }

  connectedCallback() {
    this.unsubscribeRefresh = subscribeRefresh(
      [REFRESH_DOMAIN.SUBJECTS],
      () => {
        this.loadSubjects();
      }
    );
    this.loadSubjects();
  }

  disconnectedCallback() {
    if (this.unsubscribeRefresh) {
      this.unsubscribeRefresh();
    }
  }

  @wire(CurrentPageReference)
  handlePageReferenceChange() {
    if (!this.hasInitializedPageRef) {
      this.hasInitializedPageRef = true;
      return;
    }
    this.loadSubjects();
  }

  async loadSubjects() {
    this.isLoading = true;
    try {
      const data = await getMySubjects();
      this.subjects = Array.isArray(data) ? data : [];
      const deciderIds = Array.from(
        new Set(
          this.subjects
            .filter(
              (s) => s.Study_Path__c === "BOTH" && s.Decision_prise_par__c
            )
            .map((s) => s.Decision_prise_par__c)
        )
      );
      if (deciderIds.length > 0) {
        try {
          const tracks = await getResponsibleTracksByUserIds({
            userIds: deciderIds
          });
          this.responsibleTracksByUserId = tracks || {};
        } catch {
          this.responsibleTracksByUserId = {};
        }
      } else {
        this.responsibleTracksByUserId = {};
      }
      this.errorMessage = "";
    } catch (error) {
      this.subjects = [];
      this.responsibleTracksByUserId = {};
      this.errorMessage = this.extractErrorMessage(error);
    } finally {
      this.isLoading = false;
    }
  }

  get totalCount() {
    return this.subjects.length;
  }

  get subjectCountLabel() {
    const count = this.filteredSubjects.length;
    return count === 1 ? "1 Subject" : `${count} Subjects`;
  }

  get filteredSubjects() {
    const term = (this.searchTerm || "").trim().toLowerCase();
    return this.subjects
      .map((subj) => {
        const objectives = decodeRichText(subj.Objectifs_du_sujet__c);
        const status = subj.Statut__c || "Disponible";
        const isBothPath = subj.Study_Path__c === "BOTH";
        const canEdit = !["Disponible", "En attente", "Refusé"].includes(
          status
        );
        const canManageStatus = status !== "Réservé" && status !== "Affecté";
        const bothModel = isBothPath
          ? buildBothDecisionModel(subj, this.responsibleTracksByUserId)
          : {
              firstDecision: "",
              secondDecision: "",
              firstDecisionTrack: "",
              secondDecisionTrack: "",
              hasInitialPendingTracks: false,
              reviewSteps: [],
              lmdSpecialties: "",
              ingenieurSpecialties: "",
              lmdSpecialtiesDisplay: "",
              ingenieurSpecialtiesDisplay: "",
              decisionComment: "",
              decisionCommentTrack: "",
              decisionComments: [],
              hasDecisionComments: false
            };
        const isRefused = status === "Refusé";
        const statusLabel = isRefused
          ? "Résultat final : Refusé"
          : status === "Disponible"
            ? "Published"
            : status;
        const badgeClass = isRefused
          ? "mp-badge mp-badge-error pg-final-refused-badge"
          : isBothPath
            ? getDecisionBadgeClass(status)
            : "mp-badge mp-badge-success";
        return {
          ...subj,
          ...bothModel,
          isBothPath,
          isRefused,
          teacherName: subj.Encadrant__r?.Name || "",
          objectives,
          badgeClass,
          statusLabel,
          formattedDate: this.formatDate(subj.Date_de_proposition__c),
          hasDetails: Boolean(objectives || subj.Technologies_utilisees__c),
          canEdit,
          canManageStatus
        };
      })
      .filter((subj) => {
        if (!term) {
          return true;
        }
        const fields = [
          subj.Name,
          subj.Description__c,
          subj.Specialite__c,
          subj.objectives,
          subj.Technologies_utilisees__c
        ];
        return fields.some((val) => val && val.toLowerCase().includes(term));
      });
  }

  get hasSubjects() {
    return this.filteredSubjects.length > 0;
  }

  get hasSearchFilter() {
    return Boolean((this.searchTerm || "").trim()) && this.totalCount > 0;
  }

  get flowApiName() {
    return CREATE_SUBJECT_FLOW_API_NAME;
  }

  get confirmButtonClass() {
    return this.confirmState.isDanger
      ? "pg-btn pg-btn-danger-solid"
      : "pg-btn pg-btn-primary";
  }

  handleSearchChange(event) {
    this.searchTerm = event.target.value;
  }

  handleOpenCreateFlow() {
    this.flowErrorMessage = "";
    this.isFlowModalOpen = true;
  }

  handleCloseFlowModal() {
    this.isFlowModalOpen = false;
    this.flowErrorMessage = "";
  }

  async handleFlowStatusChange(event) {
    const status = event.detail?.status;
    if (status === "FINISHED" || status === "FINISHED_SCREEN") {
      this.isFlowModalOpen = false;
      this.flowErrorMessage = "";
      this.dispatchEvent(
        new ShowToastEvent({
          title: "Subject Published",
          message:
            "Your PFE subject has been published and is now available to students.",
          variant: "success"
        })
      );
      await this.loadSubjects();
      publishRefresh([REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS]);
    } else if (status === "ERROR") {
      this.flowErrorMessage =
        "Unable to launch or complete the subject creation flow. Please try again.";
    }
  }

  handleOpenEdit(event) {
    const subjectId = event.currentTarget.dataset.id;
    const found = this.filteredSubjects.find((s) => s.Id === subjectId);
    if (!found) {
      return;
    }
    this.modalErrorMessage = "";
    this.editForm = {
      id: found.Id,
      title: found.Name || "",
      description: found.Description__c || "",
      objectives: found.objectives || "",
      technologies: found.Technologies_utilisees__c || ""
    };
    this.isEditModalOpen = true;
  }

  handleCloseEdit() {
    this.isEditModalOpen = false;
    this.modalErrorMessage = "";
  }

  handleEditFieldChange(event) {
    const field = event.target.dataset.field;
    if (field) {
      this.editForm = {
        ...this.editForm,
        [field]: event.target.value
      };
    }
  }

  async handleSaveEdit() {
    if (!this.editForm.title || !this.editForm.title.trim()) {
      this.modalErrorMessage = "Subject title is required.";
      return;
    }
    this.isSubmitting = true;
    this.modalErrorMessage = "";
    try {
      await updateMySubject({
        subjectId: this.editForm.id,
        subjectTitle: this.editForm.title,
        description: this.editForm.description,
        objectives: this.editForm.objectives,
        technologies: this.editForm.technologies
      });
      this.isEditModalOpen = false;
      this.dispatchEvent(
        new ShowToastEvent({
          title: "Subject Updated",
          message: "Your PFE subject has been updated successfully.",
          variant: "success"
        })
      );
      await this.loadSubjects();
      publishRefresh([REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS]);
    } catch (error) {
      this.modalErrorMessage = this.extractErrorMessage(error);
    } finally {
      this.isSubmitting = false;
    }
  }

  handleOpenArchiveConfirm(event) {
    const subjectId = event.currentTarget.dataset.id;
    const found = this.filteredSubjects.find((s) => s.Id === subjectId);
    if (!found) {
      return;
    }
    this.modalErrorMessage = "";
    this.confirmState = {
      action: "archive",
      subjectId: found.Id,
      title: "Archive Subject",
      message: `Archive "${found.Name}"? It will be hidden from your active subjects and the student catalog.`,
      confirmLabel: "Archive Subject",
      isDanger: false
    };
    this.isConfirmModalOpen = true;
  }

  handleOpenDeleteConfirm(event) {
    const subjectId = event.currentTarget.dataset.id;
    const found = this.filteredSubjects.find((s) => s.Id === subjectId);
    if (!found) {
      return;
    }
    this.modalErrorMessage = "";
    this.confirmState = {
      action: "delete",
      subjectId: found.Id,
      title: "Permanently Delete Subject",
      message: `Are you sure you want to permanently delete "${found.Name}"? This action cannot be undone.`,
      confirmLabel: "Delete Permanently",
      isDanger: true
    };
    this.isConfirmModalOpen = true;
  }

  handleCloseConfirm() {
    this.isConfirmModalOpen = false;
    this.modalErrorMessage = "";
  }

  async handleConfirmAction() {
    const { action, subjectId } = this.confirmState;
    this.isSubmitting = true;
    this.modalErrorMessage = "";
    try {
      if (action === "archive") {
        await archiveMySubject({ subjectId });
        this.dispatchEvent(
          new ShowToastEvent({
            title: "Subject Archived",
            message: "Your PFE subject has been archived.",
            variant: "success"
          })
        );
      } else if (action === "delete") {
        await deleteMySubject({ subjectId });
        this.dispatchEvent(
          new ShowToastEvent({
            title: "Subject Deleted",
            message: "Your PFE subject has been permanently deleted.",
            variant: "success"
          })
        );
      }
      this.isConfirmModalOpen = false;
      await this.loadSubjects();
      publishRefresh([REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS]);
    } catch (error) {
      this.modalErrorMessage = this.extractErrorMessage(error);
    } finally {
      this.isSubmitting = false;
    }
  }

  formatDate(dateValue) {
    if (!dateValue) {
      return "";
    }
    const parsed = new Date(dateValue);
    if (Number.isNaN(parsed.getTime())) {
      return String(dateValue);
    }
    return parsed.toLocaleDateString("en-US", {
      year: "numeric",
      month: "short",
      day: "numeric"
    });
  }

  extractErrorMessage(error) {
    if (!error) {
      return "Unable to load your PFE subjects.";
    }
    if (Array.isArray(error.body)) {
      return error.body.map((e) => e.message).join(", ");
    }
    if (error.body && typeof error.body.message === "string") {
      return error.body.message;
    }
    if (typeof error.message === "string") {
      return error.message;
    }
    return "Unable to load your PFE subjects.";
  }
}
