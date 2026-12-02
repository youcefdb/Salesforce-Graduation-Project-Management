import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getMyProposals from '@salesforce/apex/TeacherPortalController.getMyProposals';

const FLOW_API_NAME = 'Proposition_Sujet_PFE_Enseignant';

export default class MyPfeSubjects extends LightningElement {
    flowApiName = FLOW_API_NAME;
    isFlowModalOpen = false;
    flowErrorMessage = '';

    wiredResult;
    data;
    errorMessage = '';
    isLoading = true;
    searchTerm = '';
    statusFilter = '';

    @wire(getMyProposals)
    wiredProposals(result) {
        this.wiredResult = result;
        const { data, error } = result;
        if (data) {
            this.data = data;
            this.errorMessage = '';
            this.isLoading = false;
        } else if (error) {
            this.data = undefined;
            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'Unable to load your PFE subject proposals.';
            this.isLoading = false;
        }
    }

    get totalCount() {
        return this.data?.totalCount ?? 0;
    }

    get acceptedCount() {
        return this.data?.acceptedCount ?? 0;
    }

    get pendingCount() {
        return this.data?.pendingCount ?? 0;
    }

    get attentionCount() {
        return this.data?.attentionCount ?? 0;
    }

    get filteredProposals() {
        const list = this.data?.proposals || [];
        const term = (this.searchTerm || '').trim().toLowerCase();
        return list.filter((p) => {
            if (this.statusFilter && p.reviewStatus !== this.statusFilter) {
                return false;
            }
            if (term) {
                const hay = `${p.title || ''} ${p.description || ''} ${p.technologies || ''}`.toLowerCase();
                if (!hay.includes(term)) {
                    return false;
                }
            }
            return true;
        });
    }

    get hasProposals() {
        return this.filteredProposals.length > 0;
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value || '';
    }

    handleStatusChange(event) {
        this.statusFilter = event.target.value || '';
    }

    handleOpenCreateFlow() {
        this.flowErrorMessage = '';
        this.isFlowModalOpen = true;
    }

    handleCloseFlowModal() {
        this.isFlowModalOpen = false;
        this.flowErrorMessage = '';
    }

    async handleFlowStatusChange(event) {
        const status = event.detail?.status;

        if (status === 'FINISHED' || status === 'FINISHED_SCREEN') {
            this.isFlowModalOpen = false;
            this.flowErrorMessage = '';
            this.showToast(
                'Subject Proposal Submitted',
                'Your PFE subject proposal has been submitted successfully.',
                'success'
            );
            if (this.wiredResult) {
                try {
                    await refreshApex(this.wiredResult);
                } catch {
                    // Ignore transient refresh failure
                }
            }
        } else if (status === 'ERROR') {
            const detailMsg =
                event.detail?.errors?.[0]?.message ||
                'An error occurred while running the subject proposal flow. Please try again.';
            this.flowErrorMessage = detailMsg;
            this.showToast('Submission Failed', detailMsg, 'error');
        }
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
