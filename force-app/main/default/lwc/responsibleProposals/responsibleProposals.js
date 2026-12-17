import { LightningElement, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getProposalsAndCatalogue from '@salesforce/apex/ResponsiblePortalController.getProposalsAndCatalogue';
import toutesPropositions from '@salesforce/apex/PropositionSujetController.toutesPropositions';
import responsableAccepte from '@salesforce/apex/PropositionSujetController.responsableAccepte';
import responsableRefuse from '@salesforce/apex/PropositionSujetController.responsableRefuse';
import responsableDemandeModification from '@salesforce/apex/PropositionSujetController.responsableDemandeModification';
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

function getDecisionBadgeClass(value) {
    if (value === 'Approuvé' || value === 'Accepté' || value === 'Disponible') {
        return 'rp-badge rp-badge-success';
    }
    if (value === 'Refusé') {
        return 'rp-badge rp-badge-danger';
    }
    if (value === 'Modification demandée') {
        return 'rp-badge rp-badge-warning';
    }
    return 'rp-badge rp-badge-pending';
}

export default class ResponsibleProposals extends LightningElement {
    wiredResult;
    pageData;
    individualProposals = [];
    searchTerm = '';
    searchTimer;
    errorMessage = '';
    successMessage = '';
    modalErrorMessage = '';
    isLoading = true;
    activeTab = 'pending';

    selectedProposal = null;
    decisionValue = 'Accepté';
    decisionComment = '';
    isSubmitting = false;

    decisionOptions = [
        { label: 'Accept Proposal', value: 'Accepté' },
        { label: 'Request Modification', value: 'Modification demandée' },
        { label: 'Reject Proposal', value: 'Refusé' }
    ];
    pendingMountRefresh = false;
    targetRecordId = '';
    hasHandledTargetRecord = false;
    unsubscribeRefresh;

    @wire(CurrentPageReference)
    handlePageReferenceChange(pageRef) {
        const stateRecordId = pageRef?.state?.recordId;
        const paramId =
            stateRecordId ||
            (typeof window !== 'undefined'
                ? new URLSearchParams(window.location.search).get('recordId')
                : '');
        if (paramId && paramId !== this.targetRecordId) {
            this.targetRecordId = paramId;
            this.hasHandledTargetRecord = false;
            this.focusTargetProposalIfReady();
        }
    }

    connectedCallback() {
        this.pendingMountRefresh = true;
        this.loadIndividualProposals();
        this.unsubscribeRefresh = subscribeRefresh(
            [REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROJECTS],
            () => {
                this.loadIndividualProposals();
                if (this.wiredResult) {
                    refreshApex(this.wiredResult);
                }
            }
        );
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
                const status = row.Statut__c || 'En attente';
                const teacherDecision = row.Validation_Encadrant__c || 'En attente';
                const responsibleDecision = row.D_cision_responsable__c || 'En attente';
                return {
                    id: row.Id,
                    title: row.Name,
                    studentName: row.Etudiant_proposant__r?.Name || '—',
                    studyPath: row.Etudiant_proposant__r?.Type_Etudiant__c || '',
                    supervisorName: row.Encadrant__r?.Name || '',
                    specialtyName: row.Specialite__c || '',
                    submissionDate: row.Date_de_proposition__c || '',
                    description: row.Description__c || '',
                    objectives: decodeRichText(row.Objectifs_du_sujet__c),
                    problemStatement: decodeRichText(row.Probl_matique_du_sujet__c),
                    technologies: row.Technologies_utilisees__c || '',
                    status,
                    teacherDecision,
                    responsibleDecision,
                    statusBadgeClass: getDecisionBadgeClass(status),
                    teacherBadgeClass: getDecisionBadgeClass(teacherDecision),
                    responsibleBadgeClass: getDecisionBadgeClass(responsibleDecision),
                    comment: row.Commentaire_responsable__c || ''
                };
            });
            this.errorMessage = '';
            this.focusTargetProposalIfReady();
        } catch (err) {
            this.individualProposals = [];
            this.errorMessage =
                err?.body?.message || err?.message || 'Unable to load individual proposals.';
        } finally {
            this.isLoading = false;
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
        return this.individualProposals;
    }

    get pendingProposals() {
        return this.allProposals.filter((p) => p.responsibleDecision === 'En attente');
    }

    get reviewedProposals() {
        return this.allProposals.filter(
            (p) => p.responsibleDecision && p.responsibleDecision !== 'En attente'
        );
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
        return this.selectedProposal?.responsibleDecision === 'En attente';
    }

    get submitDecisionLabel() {
        return this.isSubmitting ? 'Submitting...' : 'Submit Decision';
    }

    handleSearchChange(event) {
        this.searchTerm = event.detail.value || '';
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
            found.responsibleDecision && found.responsibleDecision !== 'En attente'
                ? found.responsibleDecision
                : 'Accepté';
        this.decisionComment = found.comment || '';
        this.modalErrorMessage = '';
    }

    focusTargetProposalIfReady() {
        if (
            !this.targetRecordId ||
            this.hasHandledTargetRecord ||
            this.individualProposals.length === 0
        ) {
            return;
        }
        const found = this.individualProposals.find((p) => p.id === this.targetRecordId);
        if (!found) {
            return;
        }
        this.hasHandledTargetRecord = true;
        this.activeTab = found.responsibleDecision === 'En attente' ? 'pending' : 'reviewed';
        this.openProposalModal(found);
    }

    handleCloseModal() {
        this.selectedProposal = null;
        this.decisionComment = '';
        this.modalErrorMessage = '';
    }

    handleDecisionChange(event) {
        this.decisionValue = event.detail.value;
        this.modalErrorMessage = '';
    }

    handleCommentChange(event) {
        this.decisionComment = event.detail.value;
        this.modalErrorMessage = '';
    }

    async handleSubmitDecision() {
        if (!this.selectedProposal || this.isSubmitting) {
            return;
        }
        this.modalErrorMessage = '';
        this.successMessage = '';
        if (
            this.decisionValue !== 'Accepté' &&
            !String(this.decisionComment || '').trim()
        ) {
            this.modalErrorMessage =
                'Please provide a comment when rejecting or requesting modifications.';
            return;
        }
        this.isSubmitting = true;
        try {
            let res;
            if (this.decisionValue === 'Accepté') {
                res = await responsableAccepte({ sujetId: this.selectedProposal.id });
            } else if (this.decisionValue === 'Modification demandée') {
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
                this.modalErrorMessage = res?.message || 'Unable to save decision.';
                return;
            }
            this.successMessage = `Proposal decision saved (${this.decisionValue}).`;
            this.showToast('Decision Saved', this.successMessage, 'success');
            this.selectedProposal = null;
            this.decisionComment = '';
            await this.loadIndividualProposals();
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
            const msg = err?.body?.message || err?.message || 'Unable to save decision.';
            this.modalErrorMessage = msg;
            this.showToast('Action Failed', msg, 'error');
        } finally {
            this.isSubmitting = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}