import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getSubjects from '@salesforce/apex/ResponsibleSubjectsController.getSubjects';
import updateSubject from '@salesforce/apex/ResponsibleSubjectsController.updateSubject';
import archiveSubject from '@salesforce/apex/ResponsibleSubjectsController.archiveSubject';
import restoreSubject from '@salesforce/apex/ResponsibleSubjectsController.restoreSubject';
import deleteSubject from '@salesforce/apex/ResponsibleSubjectsController.deleteSubject';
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

export default class ResponsibleSubjects extends LightningElement {
    searchTerm = '';
    statusFilter = 'ACTIVE';
    teacherFilter = '';

    pageData;
    isLoading = true;
    isSubmitting = false;
    errorMessage = '';
    modalErrorMessage = '';

    selectedSubject = null;
    isDetailsModalOpen = false;
    isEditModalOpen = false;
    isConfirmModalOpen = false;

    editForm = {
        id: null,
        title: '',
        specialty: '',
        description: '',
        objectives: '',
        technologies: ''
    };

    confirmState = {
        action: '',
        subjectId: null,
        title: '',
        message: '',
        confirmLabel: '',
        isDanger: false
    };

    unsubscribeRefresh;

    connectedCallback() {
        this.unsubscribeRefresh = subscribeRefresh([REFRESH_DOMAIN.SUBJECTS], () => {
            this.loadSubjects();
        });
        this.loadSubjects();
    }

    disconnectedCallback() {
        if (this.unsubscribeRefresh) {
            this.unsubscribeRefresh();
        }
    }

    async loadSubjects() {
        this.isLoading = true;
        try {
            const result = await getSubjects({
                searchTerm: this.searchTerm,
                statusFilter: this.statusFilter,
                teacherIdFilter: this.teacherFilter
            });
            this.pageData = result;
            this.errorMessage = '';
        } catch (error) {
            this.pageData = undefined;
            this.errorMessage = this.extractErrorMessage(error, 'Unable to load PFE subjects.');
        } finally {
            this.isLoading = false;
        }
    }

    get trackLabel() {
        return this.pageData?.trackLabel || '';
    }

    get totalCount() {
        return this.pageData?.totalCount ?? 0;
    }

    get availableCount() {
        return this.pageData?.availableCount ?? 0;
    }

    get archivedCount() {
        return this.pageData?.archivedCount ?? 0;
    }

    get teacherOptions() {
        return this.pageData?.teachers || [];
    }

    get subjects() {
        const items = this.pageData?.subjects || [];
        return items.map((subj) => {
            const decodedObjectives = decodeRichText(subj.objectives);
            const isStudentOriginated = Boolean(
                subj.isStudentOriginated ||
                subj.proposalType === 'Étudiant' ||
                subj.proposingStudentId
            );
            return {
                ...subj,
                isStudentOriginated,
                canEdit: Boolean(subj.canEdit && !isStudentOriginated),
                decodedObjectives,
                formattedDate: this.formatDate(subj.proposalDate),
                badgeClass: this.getBadgeClass(subj.status),
                hasDetails: Boolean(decodedObjectives || subj.technologies)
            };
        });
    }

    get hasSubjects() {
        return this.subjects.length > 0;
    }

    get subjectCountLabel() {
        const count = this.subjects.length;
        return count === 1 ? '1 Subject' : `${count} Subjects`;
    }

    get confirmButtonClass() {
        return this.confirmState.isDanger ? 'rs-btn rs-btn-danger-solid' : 'rs-btn rs-btn-primary';
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
        this.loadSubjects();
    }

    handleStatusFilterChange(event) {
        this.statusFilter = event.target.value;
        this.loadSubjects();
    }

    handleTeacherFilterChange(event) {
        this.teacherFilter = event.target.value;
        this.loadSubjects();
    }

    handleOpenDetails(event) {
        const subjectId = event.currentTarget.dataset.id;
        const found = this.subjects.find((s) => s.id === subjectId);
        if (!found) {
            return;
        }
        this.selectedSubject = found;
        this.isDetailsModalOpen = true;
    }

    handleCloseDetails() {
        this.isDetailsModalOpen = false;
        this.selectedSubject = null;
    }

    handleOpenEdit(event) {
        const subjectId = event.currentTarget.dataset.id;
        const found = this.subjects.find((s) => s.id === subjectId);
        if (!found || !found.canEdit) {
            return;
        }
        this.modalErrorMessage = '';
        this.editForm = {
            id: found.id,
            title: found.title || '',
            specialty: found.specialty || '',
            description: found.description || '',
            objectives: found.decodedObjectives || '',
            technologies: found.technologies || ''
        };
        this.isEditModalOpen = true;
    }

    handleCloseEdit() {
        this.isEditModalOpen = false;
        this.modalErrorMessage = '';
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
        const targetSubject = this.subjects.find((s) => s.id === this.editForm.id);
        if (!targetSubject || !targetSubject.canEdit) {
            this.isEditModalOpen = false;
            this.modalErrorMessage = '';
            return;
        }
        if (!this.editForm.title || !this.editForm.title.trim()) {
            this.modalErrorMessage = 'Subject title is required.';
            return;
        }
        this.isSubmitting = true;
        this.modalErrorMessage = '';
        try {
            await updateSubject({
                subjectId: this.editForm.id,
                title: this.editForm.title,
                description: this.editForm.description,
                objectives: this.editForm.objectives,
                technologies: this.editForm.technologies,
                specialty: this.editForm.specialty
            });
            this.isEditModalOpen = false;
            this.showToast('Subject Updated', 'The PFE subject has been updated successfully.', 'success');
            await this.loadSubjects();
            publishRefresh([REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS]);
        } catch (error) {
            this.modalErrorMessage = this.extractErrorMessage(error, 'Failed to update the subject.');
        } finally {
            this.isSubmitting = false;
        }
    }

    handleOpenArchiveConfirm(event) {
        const subjectId = event.currentTarget.dataset.id;
        const found = this.subjects.find((s) => s.id === subjectId);
        if (!found) {
            return;
        }
        this.modalErrorMessage = '';
        this.confirmState = {
            action: 'archive',
            subjectId: found.id,
            title: 'Archive Subject',
            message: `Archive "${found.title}"? It will be moved to Archived status and hidden from the active student catalog while preserving existing relationships.`,
            confirmLabel: 'Archive Subject',
            isDanger: false
        };
        this.isConfirmModalOpen = true;
    }

    handleOpenRestoreConfirm(event) {
        const subjectId = event.currentTarget.dataset.id;
        const found = this.subjects.find((s) => s.id === subjectId);
        if (!found) {
            return;
        }
        this.modalErrorMessage = '';
        this.confirmState = {
            action: 'restore',
            subjectId: found.id,
            title: 'Restore Subject',
            message: `Restore "${found.title}" to Disponible status so it becomes available in the active catalog again?`,
            confirmLabel: 'Restore Subject',
            isDanger: false
        };
        this.isConfirmModalOpen = true;
    }

    handleOpenDeleteConfirm(event) {
        const subjectId = event.currentTarget.dataset.id;
        const found = this.subjects.find((s) => s.id === subjectId);
        if (!found) {
            return;
        }
        this.modalErrorMessage = '';
        this.confirmState = {
            action: 'delete',
            subjectId: found.id,
            title: 'Permanently Delete Subject',
            message: `Are you sure you want to permanently delete "${found.title}"? This action is permanent and cannot be undone.`,
            confirmLabel: 'Delete Permanently',
            isDanger: true
        };
        this.isConfirmModalOpen = true;
    }

    handleCloseConfirm() {
        this.isConfirmModalOpen = false;
        this.modalErrorMessage = '';
    }

    async handleConfirmAction() {
        const { action, subjectId } = this.confirmState;
        this.isSubmitting = true;
        this.modalErrorMessage = '';
        try {
            if (action === 'archive') {
                await archiveSubject({ subjectId });
                this.showToast('Subject Archived', 'The subject has been archived.', 'success');
            } else if (action === 'restore') {
                await restoreSubject({ subjectId });
                this.showToast('Subject Restored', 'The subject has been restored to Disponible.', 'success');
            } else if (action === 'delete') {
                await deleteSubject({ subjectId });
                this.showToast('Subject Deleted', 'The subject has been permanently deleted.', 'success');
            }
            this.isConfirmModalOpen = false;
            await this.loadSubjects();
            publishRefresh([REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS]);
        } catch (error) {
            this.modalErrorMessage = this.extractErrorMessage(error, 'Unable to complete the requested action.');
        } finally {
            this.isSubmitting = false;
        }
    }

    getBadgeClass(status) {
        if (status === 'Disponible') {
            return 'mp-badge mp-badge-success';
        }
        if (status === 'Archivé') {
            return 'mp-badge mp-badge-neutral';
        }
        if (status === 'Refusé') {
            return 'mp-badge mp-badge-error';
        }
        return 'mp-badge mp-badge-accent';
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

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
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