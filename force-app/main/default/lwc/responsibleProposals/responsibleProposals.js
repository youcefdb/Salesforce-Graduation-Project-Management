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
        .replace(/&#x([0-9a-fA-F]+);/g, (_, hex) => String.fromCodePoint(parseInt(hex, 16)))
        .replace(/&nbsp;/gi, ' ')
        .replace(/&amp;/gi, '&')
        .replace(/&lt;/gi, '<')
        .replace(/&gt;/gi, '>')
        .replace(/&quot;/gi, '"')
        .replace(/&apos;/gi, "'")
        .replace(/\s+/g, ' ')
        .trim();
}

export default class ResponsibleProposals extends LightningElement {
    wiredResult;
    pageData;
    errorMessage = '';
    isLoading = true;
    activeTab = 'pending';

    selectedProposal = null;
    decisionValue = 'Acceptée';
    decisionComment = '';
    isSubmitting = false;

    decisionOptions = [
        { label: 'Accept Proposal (Add to Catalogue)', value: 'Acceptée' },
        { label: 'Request Modification', value: 'Modification demandée' },
        { label: 'Reject Proposal', value: 'Refusée' }
    ];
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
        return this.pageData?.proposals || [];
    }

    get pendingProposals() {
        return this.allProposals.filter((p) => p.decision === 'En attente');
    }

    get reviewedProposals() {
        return this.allProposals.filter((p) => p.decision && p.decision !== 'En attente');
    }

    get catalogueSubjects() {
        const items = this.pageData?.catalogueSubjects || [];
        return items.map((subj) => {
            const objectives = decodeRichText(subj.objectives);
            return {
                ...subj,
                objectives,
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
        return this.pageData?.warnings || [];
    }

    get hasWarnings() {
        return this.warnings.length > 0;
    }

    get isModalOpen() {
        return Boolean(this.selectedProposal);
    }

    get canDecideSelected() {
        return this.selectedProposal?.decision === 'En attente';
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
            this.selectedProposal = found;
            this.decisionValue = 'Acceptée';
            this.decisionComment = found.comment || '';
        }
    }

    handleCloseModal() {
        this.selectedProposal = null;
        this.decisionComment = '';
    }

    handleDecisionChange(event) {
        this.decisionValue = event.detail.value;
    }

    handleCommentChange(event) {
        this.decisionComment = event.detail.value;
    }

    async handleSubmitDecision() {
        if (!this.selectedProposal) {
            return;
        }
        this.isSubmitting = true;
        try {
            await submitProposalDecision({
                proposalId: this.selectedProposal.id,
                decision: this.decisionValue,
                comment: this.decisionComment
            });
            this.showToast('Decision Saved', `Proposal marked as ${this.decisionValue}.`, 'success');
            this.selectedProposal = null;
            this.decisionComment = '';
            await refreshApex(this.wiredResult);
            publishRefresh([
                REFRESH_DOMAIN.PROPOSALS,
                REFRESH_DOMAIN.SUBJECTS,
                REFRESH_DOMAIN.NOTIFICATIONS
            ]);
        } catch (err) {
            const msg = err?.body?.message || err?.message || 'Unable to save decision.';
            this.showToast('Action Failed', msg, 'error');
        } finally {
            this.isSubmitting = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}