import { LightningElement, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getArchivedSubjects from '@salesforce/apex/MyPFESubjectsController.getArchivedSubjects';
import unarchiveMySubject from '@salesforce/apex/MyPFESubjectsController.unarchiveMySubject';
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

export default class TeacherArchives extends LightningElement {
    searchTerm = '';
    subjects = [];
    errorMessage = '';
    modalErrorMessage = '';
    isLoading = true;
    isSubmitting = false;
    isConfirmModalOpen = false;
    selectedSubjectId = null;
    selectedSubjectTitle = '';
    hasInitializedPageRef = false;
    unsubscribeRefresh;

    connectedCallback() {
        this.unsubscribeRefresh = subscribeRefresh([REFRESH_DOMAIN.SUBJECTS], () => {
            this.loadArchivedSubjects();
        });
        this.loadArchivedSubjects();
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
        this.loadArchivedSubjects();
    }

    async loadArchivedSubjects() {
        this.isLoading = true;
        try {
            const data = await getArchivedSubjects();
            this.subjects = Array.isArray(data) ? data : [];
            this.errorMessage = '';
        } catch (error) {
            this.subjects = [];
            this.errorMessage = this.extractErrorMessage(error);
        } finally {
            this.isLoading = false;
        }
    }

    get totalCount() {
        return this.subjects.length;
    }

    get filteredSubjects() {
        const term = (this.searchTerm || '').trim().toLowerCase();
        return this.subjects
            .map((subj) => {
                const objectives = decodeRichText(subj.Objectifs_du_sujet__c);
                return {
                    ...subj,
                    objectives,
                    formattedDate: this.formatDate(subj.Date_de_proposition__c),
                    hasDetails: Boolean(objectives || subj.Technologies_utilisees__c)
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

    get subjectCountLabel() {
        const count = this.filteredSubjects.length;
        return count === 1 ? '1 Archived Subject' : `${count} Archived Subjects`;
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
    }

    handleOpenRestoreConfirm(event) {
        const subjectId = event.currentTarget.dataset.id;
        const found = this.filteredSubjects.find((s) => s.Id === subjectId);
        if (!found) {
            return;
        }
        this.selectedSubjectId = found.Id;
        this.selectedSubjectTitle = found.Name || '';
        this.modalErrorMessage = '';
        this.isConfirmModalOpen = true;
    }

    handleCloseConfirm() {
        this.isConfirmModalOpen = false;
        this.modalErrorMessage = '';
    }

    async handleConfirmRestore() {
        if (!this.selectedSubjectId) {
            return;
        }
        this.isSubmitting = true;
        this.modalErrorMessage = '';
        try {
            await unarchiveMySubject({ subjectId: this.selectedSubjectId });
            this.isConfirmModalOpen = false;
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Subject Restored',
                    message: 'Your PFE subject has been restored to Disponible.',
                    variant: 'success'
                })
            );
            await this.loadArchivedSubjects();
            publishRefresh([REFRESH_DOMAIN.SUBJECTS]);
        } catch (error) {
            this.modalErrorMessage = this.extractErrorMessage(error);
        } finally {
            this.isSubmitting = false;
        }
    }

    formatDate(dateValue) {
        if (!dateValue) {
            return '';
        }
        const parsed = new Date(dateValue);
        if (Number.isNaN(parsed.getTime())) {
            return String(dateValue);
        }
        return parsed.toLocaleDateString('en-US', {
            year: 'numeric',
            month: 'short',
            day: 'numeric'
        });
    }

    extractErrorMessage(error) {
        if (!error) {
            return 'Unable to load archived PFE subjects.';
        }
        if (Array.isArray(error.body)) {
            return error.body.map((e) => e.message).join(', ');
        }
        if (error.body && typeof error.body.message === 'string') {
            return error.body.message;
        }
        if (typeof error.message === 'string') {
            return error.message;
        }
        return 'Unable to load archived PFE subjects.';
    }
}
