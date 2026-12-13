import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getProposalsAndCatalogue from '@salesforce/apex/ResponsiblePortalController.getProposalsAndCatalogue';
import submitProposalDecision from '@salesforce/apex/ResponsiblePortalController.submitProposalDecision';
import { REFRESH_DOMAIN, subscribeRefresh, publishRefresh } from 'c/portalRefreshBus';

function decodeRichText(value) {
    if (!value) {
        return '';
    }
    const stripped = String(value)
        .replace(/<br\s*\/?>/gi, ' ')
        .replace(/<\/(p|div|li|h[1-6])>/gi, ' ')
        .replace(/<[^>]*>/g, '');
    return stripped
        .replace(/&#(\d+);/g, (_, dec) => String.fromCodePoint(Number(dec)))
        .replace(/&#x([0-9a-fA-F]+);/gi, (_, hex) => String.fromCodePoint(parseInt(hex, 16)))
        .replace(/&nbsp;/gi, ' ')
        .replace(/&amp;/gi, '&')
        .replace(/&lt;/gi, '<')
        .replace(/&gt;/gi, '>')
        .replace(/&quot;/gi, '"')
        .replace(/&apos;/gi, "'")
        .replace(/\s+/g, ' ')
        .trim();
}

function decisionBadgeClass(decision) {
    if (decision === 'Acceptée') {
        return 'mp-badge mp-badge-success';
    }
    if (decision === 'Refusée') {
        return 'mp-badge mp-badge-danger';
    }
    if (decision === 'Modification demandée') {
        return 'mp-badge mp-badge-warning';
    }
    return 'mp-badge mp-badge-neutral';
}

export default class ResponsibleProposals extends LightningElement {
    wiredResult;
    pageData;
    errorMessage = '';
    isLoading = true;
    activeTab = 'pending';

    selectedProposal = null;
    decisionComment = '';
    pendingConfirmAction = '';
    modalValidationError = '';
    isSubmitting = false;
    searchTerm = '';

    pendingMountRefresh = false;
    unsubscribeRefresh;

    connectedCallback() {
        this.pendingMountRefresh = true;
        this.unsubscribeRefresh = subscribeRefresh(
            [REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.SUBJECTS],
            () => {
                if (this.wiredResult) {
                    refreshApex(this.wiredResult);
                }
            }
        );
    }

    disconnectedCallback() {
        if (this.unsubscribeRefresh) {
            this.unsubscribeRefresh();
        }
    }

    @wire(getProposalsAndCatalogue)
    wiredProposals(result) {
        this.wiredResult = result;
        const { data, error } = result;
        if (data) {
            this.pageData = data;
            this.errorMessage = '';
            this.isLoading = false;
        } else if (error) {
            this.pageData = undefined;
            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'Unable to load subject proposals.';
            this.isLoading = false;
        }
        if (this.pendingMountRefresh && (data !== undefined || error !== undefined)) {
            this.pendingMountRefresh = false;
            refreshApex(result);
        }
    }

    get isPendingTab() {
        return this.activeTab === 'pending';
    }

    get isReviewedTab() {
        return this.activeTab === 'reviewed';
    }

    get isCatalogueTab() {
        return this.activeTab === 'catalogue';
    }

    get pendingTabClass() {
        return this.isPendingTab ? 'rp-tab rp-tab-active' : 'rp-tab';
    }

    get reviewedTabClass() {
        return this.isReviewedTab ? 'rp-tab rp-tab-active' : 'rp-tab';
    }

    get catalogueTabClass() {
        return this.isCatalogueTab ? 'rp-tab rp-tab-active' : 'rp-tab';
    }

    get allProposals() {
        return (this.pageData?.proposals || []).map((p) => {
            const isPending = !p.decision || p.decision === 'En attente';
            return {
                ...p,
                isPending,
                cardClass: isPending ? 'mp-card rp-item rp-item-pending' : 'mp-card rp-item rp-item-reviewed',
                teacherDecisionLabel: p.teacherDecision || 'En attente',
                responsibleDecisionLabel: p.decision || 'En attente',
                teacherBadgeClass: decisionBadgeClass(p.teacherDecision),
                responsibleBadgeClass: decisionBadgeClass(p.decision),
                actionButtonLabel: isPending ? 'Review Proposal' : 'View Details'
            };
        });
    }

    get pendingProposals() {
        return this.allProposals.filter((p) => p.isPending);
    }

    get reviewedProposals() {
        return this.allProposals.filter((p) => !p.isPending);
    }

    get catalogueSubjects() {
        const items = this.pageData?.catalogueSubjects || [];
        const mapped = items.map((subj) => {
            const objectives = decodeRichText(subj.objectives);
            return {
                ...subj,
                objectives,
                hasDetails: Boolean(objectives || subj.technologies)
            };
        });
        const term = (this.searchTerm || '').trim().toLowerCase();
        if (!term) {
            return mapped;
        }
        return mapped.filter(
            (s) =>
                (s.title && s.title.toLowerCase().includes(term)) ||
                (s.supervisorName && s.supervisorName.toLowerCase().includes(term)) ||
                (s.specialty && s.specialty.toLowerCase().includes(term)) ||
                (s.technologies && s.technologies.toLowerCase().includes(term))
        );
    }

    get displayedProposals() {
        const list = this.isPendingTab ? this.pendingProposals : this.reviewedProposals;
        const term = (this.searchTerm || '').trim().toLowerCase();
        if (!term) {
            return list;
        }
        return list.filter(
            (p) =>
                (p.title && p.title.toLowerCase().includes(term)) ||
                (p.proposerName && p.proposerName.toLowerCase().includes(term)) ||
                (p.studentMatricule && p.studentMatricule.toLowerCase().includes(term)) ||
                (p.requestedTeacherName && p.requestedTeacherName.toLowerCase().includes(term)) ||
                (p.specialtyName && p.specialtyName.toLowerCase().includes(term))
        );
    }

    get hasSearchTerm() {
        return Boolean((this.searchTerm || '').trim());
    }

    get hasDisplayedProposals() {
        return this.displayedProposals.length > 0;
    }

    get hasCatalogueSubjects() {
        return this.catalogueSubjects.length > 0;
    }

    get warnings() {
        return this.pageData?.warnings || [];
    }

    get hasWarnings() {
        return this.warnings.length > 0;
    }

    get isModalOpen() {
        return Boolean(this.selectedProposal);
    }

    get canDecideSelected() {
        return !this.selectedProposal?.decision || this.selectedProposal.decision === 'En attente';
    }

    get isSelectedAccepted() {
        return this.selectedProposal?.decision === 'Acceptée';
    }

    get isSelectedRejected() {
        return this.selectedProposal?.decision === 'Refusée';
    }

    get isSelectedModification() {
        return this.selectedProposal?.decision === 'Modification demandée';
    }

    get selectedFinalInstructionText() {
        return this.selectedProposal?.refusalReason || this.selectedProposal?.comment || '';
    }

    get isConfirmStep() {
        return Boolean(this.pendingConfirmAction);
    }

    get confirmTitle() {
        if (this.pendingConfirmAction === 'Acceptée') {
            return 'Confirm Proposal Acceptance';
        }
        if (this.pendingConfirmAction === 'Refusée') {
            return 'Confirm Permanent Rejection';
        }
        return 'Confirm Modification Request';
    }

    get confirmDescription() {
        if (this.pendingConfirmAction === 'Acceptée') {
            const teacherApproved = this.selectedProposal?.teacherDecision === 'Acceptée';
            return teacherApproved
                ? 'Both the Teacher and Responsible will have approved this proposition. It will be published to the Available PFE Subjects Catalogue.'
                : 'The Teacher decision is still pending. Accepting now records Responsible approval; the subject will be published once the Teacher also accepts.';
        }
        if (this.pendingConfirmAction === 'Refusée') {
            return 'Rejecting this proposition is final and cannot be undone. The student will not be able to edit, resubmit, or change supervisor on this proposition.';
        }
        return 'This will ask the student to modify and resubmit the proposition. Resubmission will reset both Teacher and Responsible decisions to pending review.';
    }

    get confirmButtonClass() {
        if (this.pendingConfirmAction === 'Acceptée') {
            return 'rp-btn-accept';
        }
        if (this.pendingConfirmAction === 'Refusée') {
            return 'rp-btn-reject';
        }
        return 'rp-btn-modify';
    }

    get confirmButtonLabel() {
        if (this.isSubmitting) {
            return 'Processing...';
        }
        if (this.pendingConfirmAction === 'Acceptée') {
            return 'Confirm Accept';
        }
        if (this.pendingConfirmAction === 'Refusée') {
            return 'Confirm Reject';
        }
        return 'Confirm Request Modification';
    }

    handleTabClick(event) {
        const tab = event.currentTarget.dataset.tab;
        if (tab) {
            this.activeTab = tab;
        }
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value || '';
    }

    handleClearSearch() {
        this.searchTerm = '';
    }

    handleOpenProposal(event) {
        const id = event.currentTarget.dataset.id;
        const found = this.allProposals.find((p) => p.id === id);
        if (found) {
            this.selectedProposal = found;
            this.decisionComment = found.comment || '';
            this.pendingConfirmAction = '';
            this.modalValidationError = '';
        }
    }

    handleCloseModal() {
        if (this.isSubmitting) {
            return;
        }
        this.selectedProposal = null;
        this.decisionComment = '';
        this.pendingConfirmAction = '';
        this.modalValidationError = '';
    }

    handleModalKeydown(event) {
        if (event.key === 'Escape' && this.isModalOpen && !this.isSubmitting) {
            this.handleCloseModal();
        }
    }

    handleCommentChange(event) {
        this.decisionComment = event.detail?.value !== undefined ? event.detail.value : event.target.value;
        if (this.modalValidationError) {
            this.modalValidationError = '';
        }
    }

    handleInitiateAccept() {
        this.modalValidationError = '';
        this.pendingConfirmAction = 'Acceptée';
    }

    handleInitiateModify() {
        if (!this.decisionComment || !this.decisionComment.trim()) {
            this.modalValidationError = 'Please enter clear modification instructions for the student.';
            return;
        }
        this.modalValidationError = '';
        this.pendingConfirmAction = 'Modification demandée';
    }

    handleInitiateReject() {
        if (!this.decisionComment || !this.decisionComment.trim()) {
            this.modalValidationError = 'Please enter a rejection reason before rejecting this proposition.';
            return;
        }
        this.modalValidationError = '';
        this.pendingConfirmAction = 'Refusée';
    }

    handleBackFromConfirm() {
        if (this.isSubmitting) {
            return;
        }
        this.pendingConfirmAction = '';
    }

    async handleConfirmDecision() {
        if (!this.selectedProposal || !this.pendingConfirmAction) {
            return;
        }
        this.isSubmitting = true;
        this.modalValidationError = '';
        try {
            await submitProposalDecision({
                proposalId: this.selectedProposal.id,
                decision: this.pendingConfirmAction,
                comment: this.decisionComment ? this.decisionComment.trim() : ''
            });
            this.showToast('Decision Saved', `Proposal marked as ${this.pendingConfirmAction}.`, 'success');
            this.selectedProposal = null;
            this.decisionComment = '';
            this.pendingConfirmAction = '';
            await refreshApex(this.wiredResult);
            publishRefresh([
                REFRESH_DOMAIN.PROPOSALS,
                REFRESH_DOMAIN.SUBJECTS,
                REFRESH_DOMAIN.NOTIFICATIONS
            ]);
        } catch (err) {
            const msg = err?.body?.message || err?.message || 'Unable to save decision.';
            this.modalValidationError = msg;
            this.showToast('Action Failed', msg, 'error');
        } finally {
            this.isSubmitting = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}