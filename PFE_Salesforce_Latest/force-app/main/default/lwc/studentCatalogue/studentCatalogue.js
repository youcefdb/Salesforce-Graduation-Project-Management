import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getStudentPfeData from '@salesforce/apex/StudentPortalController.getStudentPfeData';
import { REFRESH_DOMAIN, subscribeRefresh } from 'c/portalRefreshBus';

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

export default class StudentCatalogue extends LightningElement {
    wiredPfeResult;
    pfeData;
    errorMessage = '';
    isLoading = true;
    pendingMountRefresh = false;
    unsubscribeRefresh;

    searchTerm = '';
    isCreateModalOpen = false;

    connectedCallback() {
        this.pendingMountRefresh = true;
        this.unsubscribeRefresh = subscribeRefresh(
            [REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.PROJECTS],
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
            this.errorMessage = '';
            this.isLoading = false;
        } else if (error) {
            this.pfeData = undefined;
            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'Unable to load Available PFE Subjects Catalogue.';
            this.isLoading = false;
        }
        if (this.pendingMountRefresh && (data !== undefined || error !== undefined)) {
            this.pendingMountRefresh = false;
            refreshApex(result);
        }
    }

    get hasActivePfe() {
        return Boolean(this.pfeData?.hasActivePfe);
    }

    get hasConfirmedSubject() {
        return Boolean(this.pfeData?.hasConfirmedSubject);
    }

    get hasAcceptedProposition() {
        return Boolean(this.pfeData?.hasAcceptedProposition);
    }

    get isAlreadyAssigned() {
        return this.hasActivePfe || this.hasConfirmedSubject;
    }

    get isSubmissionPeriodOpen() {
        return Boolean(this.pfeData?.isSubmissionPeriodOpen);
    }

    get isPeriodClosed() {
        return Boolean(this.pfeData) && !this.isAlreadyAssigned && !this.isSubmissionPeriodOpen;
    }

    get canSubmitNewProposition() {
        return Boolean(this.pfeData?.canSubmitNewProposition);
    }

    get isProposeDisabled() {
        return !this.canSubmitNewProposition || this.isLoading;
    }

    get proposeButtonClass() {
        return this.isProposeDisabled ? 'pg-create-btn pg-create-btn-disabled' : 'pg-create-btn';
    }

    get proposeButtonTitle() {
        if (this.hasActivePfe) {
            return 'Disabled: you already have an assigned PFE project.';
        }
        if (this.hasConfirmedSubject) {
            return 'Disabled: you already have a confirmed PFE subject.';
        }
        if (this.isPeriodClosed) {
            return 'Disabled: the PFE subject proposition period is currently closed.';
        }
        return 'Propose a new PFE subject';
    }

    get showRestrictionAlert() {
        return this.isPeriodClosed || this.isAlreadyAssigned;
    }

    get alertContainerClass() {
        return this.isPeriodClosed ? 'sc-alert sc-alert-warning' : 'sc-alert sc-alert-info';
    }

    get alertIconName() {
        return this.isPeriodClosed ? 'utility:warning' : 'utility:info';
    }

    get alertTitle() {
        if (this.isPeriodClosed) {
            return 'PFE Subject Proposition Period Is Closed';
        }
        if (this.hasActivePfe) {
            return 'Accepted PFE Project Already Assigned';
        }
        return 'Confirmed PFE Subject Already Exists';
    }

    get alertDescription() {
        if (this.isPeriodClosed) {
            return 'You can browse all available PFE subjects below, but submitting new propositions is currently unavailable. This action will become available when the department opens a new proposition period.';
        }
        if (this.hasActivePfe) {
            return 'You already have an assigned PFE project, so you cannot submit another subject proposition.';
        }
        return 'You already have a confirmed PFE subject awaiting final PFE project assignment, so you cannot submit another subject proposition.';
    }

    get studentSpecialtyName() {
        return this.pfeData?.studentSpecialtyName || '';
    }

    get studentSpecialtyError() {
        return this.pfeData?.studentSpecialtyError || '';
    }

    get teacherOptions() {
        return (this.pfeData?.teachers || []).map((t) => ({
            label: t.meta ? `${t.label} (${t.meta})` : t.label,
            value: t.value
        }));
    }

    get allSubjects() {
        const items = this.pfeData?.availableSubjects || [];
        return items.map((subj) => {
            const objectives = decodeRichText(subj.objectives);
            const isAvailable = subj.status === 'Disponible';
            return {
                ...subj,
                objectives,
                hasDetails: Boolean(objectives || subj.technologies),
                statusBadgeClass: isAvailable
                    ? 'sc-status-badge sc-status-available'
                    : 'sc-status-badge sc-status-neutral'
            };
        });
    }

    get availableSubjects() {
        const term = (this.searchTerm || '').trim().toLowerCase();
        if (!term) {
            return this.allSubjects;
        }
        return this.allSubjects.filter(
            (s) =>
                (s.title && s.title.toLowerCase().includes(term)) ||
                (s.description && s.description.toLowerCase().includes(term)) ||
                (s.supervisorName && s.supervisorName.toLowerCase().includes(term)) ||
                (s.specialty && s.specialty.toLowerCase().includes(term)) ||
                (s.technologies && s.technologies.toLowerCase().includes(term))
        );
    }

    get hasAnySubjects() {
        return this.allSubjects.length > 0;
    }

    get hasAvailableSubjects() {
        return this.availableSubjects.length > 0;
    }

    get hasSearchTerm() {
        return Boolean((this.searchTerm || '').trim());
    }

    get showNoSearchResults() {
        return this.hasAnySubjects && !this.hasAvailableSubjects && this.hasSearchTerm;
    }

    get subjectCountLabel() {
        const total = this.allSubjects.length;
        const shown = this.availableSubjects.length;
        if (this.hasSearchTerm && shown !== total) {
            return `${shown} of ${total} subjects`;
        }
        return total === 1 ? '1 subject' : `${total} subjects`;
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value || '';
    }

    handleClearSearch() {
        this.searchTerm = '';
    }

    handleOpenCreateModal() {
        if (!this.canSubmitNewProposition) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: this.alertTitle,
                    message: this.alertDescription,
                    variant: 'warning'
                })
            );
            return;
        }
        this.isCreateModalOpen = true;
    }

    handleCloseCreateModal() {
        this.isCreateModalOpen = false;
    }

    async handleCreateSubmitted() {
        this.isCreateModalOpen = false;
        if (this.wiredPfeResult) {
            await refreshApex(this.wiredPfeResult);
        }
    }
}