import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getSubjects from '@salesforce/apex/ResponsibleSubjectsController.getSubjects';
import restoreSubject from '@salesforce/apex/ResponsibleSubjectsController.restoreSubject';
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

export default class ResponsibleArchives extends LightningElement {
    searchTerm = '';
    pageData;
    isLoading = true;
    isSubmitting = false;
    errorMessage = '';
    modalErrorMessage = '';
    isConfirmModalOpen = false;
    selectedSubjectId = null;
    selectedSubjectTitle = '';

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

    async loadArchivedSubjects() {
        this.isLoading = true;
        try {
            const result = await getSubjects({
                searchTerm: this.searchTerm,
                statusFilter: 'Archivé',
                teacherIdFilter: ''
            });
            this.pageData = result;
            this.errorMessage = '';
        } catch (error) {
            this.pageData = undefined;
            this.errorMessage = this.extractErrorMessage(error, 'Unable to load archived PFE subjects.');
        } finally {
            this.isLoading = false;
        }
    }

    get trackLabel() {
        return this.pageData?.trackLabel || '';
    }

    get archivedCount() {
        return this.pageData?.archivedCount ?? 0;
    }

    get subjects() {
        const items = this.pageData?.subjects || [];
        return items.map((subj) => {
            const decodedObjectives = decodeRichText(subj.objectives);
            return {
                ...subj,
                decodedObjectives,
                formattedDate: this.formatDate(subj.proposalDate),
                hasDetails: Boolean(decodedObjectives || subj.technologies)
            };
        });
    }

    get hasSubjects() {
        return this.subjects.length > 0;
    }

    get subjectCountLabel() {
        const count = this.subjects.length;
        return count === 1 ? '1 Archived Subject' : `${count} Archived Subjects`;
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
        this.loadArchivedSubjects();
    }

    handleOpenRestoreConfirm(event) {
        const subjectId = event.currentTarget.dataset.id;
        const found = this.subjects.find((s) => s.id === subjectId);
        if (!found) {
            return;
        }
        this.selectedSubjectId = found.id;
        this.selectedSubjectTitle = found.title || '';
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
            await restoreSubject({ subjectId: this.selectedSubjectId });
            this.isConfirmModalOpen = false;
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Subject Restored',
                    message: 'The subject has been restored to Disponible.',
                    variant: 'success'
                })
            );
            await this.loadArchivedSubjects();
            publishRefresh([REFRESH_DOMAIN.SUBJECTS]);
        } catch (error) {
            this.modalErrorMessage = this.extractErrorMessage(error, 'Unable to restore the subject.');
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

    extractErrorMessage(error, fallback) {
        if (!error) {
            return fallback;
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
        return fallback;
    }
}
