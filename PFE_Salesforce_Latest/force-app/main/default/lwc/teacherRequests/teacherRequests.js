import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getIncomingSupervisionRequests from '@salesforce/apex/TeacherPortalController.getIncomingSupervisionRequests';
import submitSupervisionDecision from '@salesforce/apex/TeacherPortalController.submitSupervisionDecision';
import { REFRESH_DOMAIN, subscribeRefresh, publishRefresh } from 'c/portalRefreshBus';

const PAGE_SIZE = 10;

function badgeClass(decision) {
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

export default class TeacherRequests extends LightningElement {
    wiredResult;
    pageData;
    errorMessage = '';
    isLoading = true;
    pendingMountRefresh = false;
    unsubscribeRefresh;

    activeTab = 'pending';
    searchTerm = '';
    currentPage = 1;

    isModalOpen = false;
    selectedRequest = null;
    pendingDecision = '';
    decisionComment = '';
    modalError = '';
    isSubmitting = false;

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

    @wire(getIncomingSupervisionRequests)
    wiredRequests(result) {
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
                'Unable to load supervision requests.';
            this.isLoading = false;
        }
        if (this.pendingMountRefresh && (data !== undefined || error !== undefined)) {
            this.pendingMountRefresh = false;
            refreshApex(result);
        }
    }

    get totalCount() {
        return this.pageData?.totalCount || 0;
    }

    get pendingCount() {
        return this.pageData?.pendingCount || 0;
    }

    get acceptedCount() {
        return this.pageData?.acceptedCount || 0;
    }

    get refusedCount() {
        return this.pageData?.refusedCount || 0;
    }

    get allRequests() {
        return (this.pageData?.requests || []).map((r) => ({
            ...r,
            teacherBadgeClass: badgeClass(r.teacherDecision),
            responsibleBadgeClass: badgeClass(r.responsibleDecision),
            teacherDecisionLabel: r.teacherDecision || 'En attente',
            responsibleDecisionLabel: r.responsibleDecision || 'En attente',
            isClosedByResponsible: r.responsibleDecision === 'Refusée'
        }));
    }

    get tabFilteredRequests() {
        let list = this.allRequests;
        if (this.activeTab === 'pending') {
            list = list.filter((r) => !r.teacherDecision || r.teacherDecision === 'En attente');
        } else if (this.activeTab === 'reviewed') {
            list = list.filter((r) => r.teacherDecision && r.teacherDecision !== 'En attente');
        }
        const term = (this.searchTerm || '').trim().toLowerCase();
        if (term) {
            list = list.filter((r) =>
                (r.title && r.title.toLowerCase().includes(term)) ||
                (r.studentName && r.studentName.toLowerCase().includes(term)) ||
                (r.specialtyName && r.specialtyName.toLowerCase().includes(term)) ||
                (r.technologies && r.technologies.toLowerCase().includes(term))
            );
        }
        return list;
    }

    get totalPages() {
        return Math.max(1, Math.ceil(this.tabFilteredRequests.length / PAGE_SIZE));
    }

    get displayedRequests() {
        const safePage = Math.min(this.currentPage, this.totalPages);
        const start = (safePage - 1) * PAGE_SIZE;
        return this.tabFilteredRequests.slice(start, start + PAGE_SIZE);
    }

    get hasDisplayedRequests() {
        return this.displayedRequests.length > 0;
    }

    get showPagination() {
        return this.tabFilteredRequests.length > PAGE_SIZE;
    }

    get isPrevDisabled() {
        return this.currentPage <= 1;
    }

    get isNextDisabled() {
        return this.currentPage >= this.totalPages;
    }

    get pendingTabClass() {
        return this.activeTab === 'pending' ? 'tr-tab tr-tab-active' : 'tr-tab';
    }

    get reviewedTabClass() {
        return this.activeTab === 'reviewed' ? 'tr-tab tr-tab-active' : 'tr-tab';
    }

    get allTabClass() {
        return this.activeTab === 'all' ? 'tr-tab tr-tab-active' : 'tr-tab';
    }

    get modalTitle() {
        return this.pendingDecision === 'Acceptée'
            ? 'Accept Supervision Request'
            : 'Decline Supervision Request';
    }

    get isAcceptDecision() {
        return this.pendingDecision === 'Acceptée';
    }

    get modalSubmitLabel() {
        if (this.isSubmitting) {
            return 'Submitting...';
        }
        return this.isAcceptDecision ? 'Confirm Acceptance' : 'Confirm Decline';
    }

    handleTabClick(event) {
        this.activeTab = event.currentTarget.dataset.tab;
        this.currentPage = 1;
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
        this.currentPage = 1;
    }

    handlePrevPage() {
        if (this.currentPage > 1) {
            this.currentPage -= 1;
        }
    }

    handleNextPage() {
        if (this.currentPage < this.totalPages) {
            this.currentPage += 1;
        }
    }

    handleOpenAcceptModal(event) {
        this.openDecisionModal(event.currentTarget.dataset.id, 'Acceptée');
    }

    handleOpenRejectModal(event) {
        this.openDecisionModal(event.currentTarget.dataset.id, 'Refusée');
    }

    openDecisionModal(requestId, decision) {
        const req = this.allRequests.find((r) => r.id === requestId);
        if (!req || !req.canDecide) {
            return;
        }
        this.selectedRequest = req;
        this.pendingDecision = decision;
        this.decisionComment = '';
        this.modalError = '';
        this.isModalOpen = true;
    }

    handleCloseModal() {
        if (this.isSubmitting) {
            return;
        }
        this.isModalOpen = false;
        this.selectedRequest = null;
        this.modalError = '';
    }

    handleCommentChange(event) {
        this.decisionComment = event.detail.value;
    }

    async handleSubmitDecision() {
        if (!this.selectedRequest) {
            return;
        }
        this.isSubmitting = true;
        this.modalError = '';
        try {
            await submitSupervisionDecision({
                proposalId: this.selectedRequest.id,
                decision: this.pendingDecision,
                comment: this.decisionComment ? this.decisionComment.trim() : ''
            });
            const msg =
                this.pendingDecision === 'Acceptée'
                    ? 'Supervision request accepted.'
                    : 'Supervision request declined.';
            this.showToast('Success', msg, 'success');
            this.isModalOpen = false;
            this.selectedRequest = null;
            this.modalError = '';
            await refreshApex(this.wiredResult);
            publishRefresh([REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.NOTIFICATIONS]);
        } catch (error) {
            const errMsg = error?.body?.message || error?.message || 'Unable to save decision.';
            this.modalError = errMsg;
            this.showToast('Error', errMsg, 'error');
        } finally {
            this.isSubmitting = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}