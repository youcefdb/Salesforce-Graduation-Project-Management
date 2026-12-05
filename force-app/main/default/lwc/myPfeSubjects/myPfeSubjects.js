import { LightningElement, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import getMySubjects from '@salesforce/apex/MyPFESubjectsController.getMySubjects';
import updateMySubject from '@salesforce/apex/MyPFESubjectsController.updateMySubject';
import archiveMySubject from '@salesforce/apex/MyPFESubjectsController.archiveMySubject';
import deleteMySubject from '@salesforce/apex/MyPFESubjectsController.deleteMySubject';

const CREATE_SUBJECT_FLOW_API_NAME = 'Proposition_Sujet_PFE_Enseignant';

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

export default class MyPfeSubjects extends LightningElement {
    searchTerm = '';
    isFlowModalOpen = false;
    flowErrorMessage = '';

    isEditModalOpen = false;
    isConfirmModalOpen = false;
    isSubmitting = false;
    modalErrorMessage = '';

    editForm = {
        id: null,
        title: '',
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

    subjects = [];
    errorMessage = '';
    isLoading = true;
    wiredSubjectsResult;

    @wire(getMySubjects)
    wiredSubjects(result) {
        this.wiredSubjectsResult = result;
        this.isLoading = false;
        if (result.data) {
            this.subjects = result.data;
            this.errorMessage = '';
        } else if (result.error) {
            this.subjects = [];
            this.errorMessage = this.extractErrorMessage(result.error);
        }
    }

    get totalCount() {
        return this.subjects.length;
    }

    get subjectCountLabel() {
        const count = this.filteredSubjects.length;
        return count === 1 ? '1 Subject' : `${count} Subjects`;
    }

    get filteredSubjects() {
        const term = (this.searchTerm || '').trim().toLowerCase();
        return this.subjects
            .map((subj) => {
                const objectives = decodeRichText(subj.Objectifs_du_sujet__c);
                const status = subj.Statut__c || 'Disponible';
                const canManageStatus = status !== 'Réservé' && status !== 'Affecté';
                return {
                    ...subj,
                    objectives,
                    badgeClass: 'mp-badge mp-badge-success',
                    statusLabel: status === 'Disponible' ? 'Published' : status,
                    formattedDate: this.formatDate(subj.Date_de_proposition__c),
                    hasDetails: Boolean(objectives || subj.Technologies_utilisees__c),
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
        return Boolean((this.searchTerm || '').trim()) && this.totalCount > 0;
    }

    get flowApiName() {
        return CREATE_SUBJECT_FLOW_API_NAME;
    }

    get confirmButtonClass() {
        return this.confirmState.isDanger ? 'pg-btn pg-btn-danger-solid' : 'pg-btn pg-btn-primary';
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
    }

    handleOpenCreateFlow() {
        this.flowErrorMessage = '';
        this.isFlowModalOpen = true;
    }

    handleCloseFlowModal() {
        this.isFlowModalOpen = false;
        this.flowErrorMessage = '';
    }

    handleFlowStatusChange(event) {
        const status = event.detail?.status;
        if (status === 'FINISHED' || status === 'FINISHED_SCREEN') {
            this.isFlowModalOpen = false;
            this.flowErrorMessage = '';
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Subject Published',
                    message: 'Your PFE subject has been published and is now available to students.',
                    variant: 'success'
                })
            );
            if (this.wiredSubjectsResult) {
                refreshApex(this.wiredSubjectsResult);
            }
        } else if (status === 'ERROR') {
            this.flowErrorMessage =
                'Unable to launch or complete the subject creation flow. Please try again.';
        }
    }

    handleOpenEdit(event) {
        const subjectId = event.currentTarget.dataset.id;
        const found = this.filteredSubjects.find((s) => s.Id === subjectId);
        if (!found) {
            return;
        }
        this.modalErrorMessage = '';
        this.editForm = {
            id: found.Id,
            title: found.Name || '',
            description: found.Description__c || '',
            objectives: found.objectives || '',
            technologies: found.Technologies_utilisees__c || ''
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
        if (!this.editForm.title || !this.editForm.title.trim()) {
            this.modalErrorMessage = 'Subject title is required.';
            return;
        }
        this.isSubmitting = true;
        this.modalErrorMessage = '';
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
                    title: 'Subject Updated',
                    message: 'Your PFE subject has been updated successfully.',
                    variant: 'success'
                })
            );
            if (this.wiredSubjectsResult) {
                await refreshApex(this.wiredSubjectsResult);
            }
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
        this.modalErrorMessage = '';
        this.confirmState = {
            action: 'archive',
            subjectId: found.Id,
            title: 'Archive Subject',
            message: `Archive "${found.Name}"? It will be hidden from your active subjects and the student catalog.`,
            confirmLabel: 'Archive Subject',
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
        this.modalErrorMessage = '';
        this.confirmState = {
            action: 'delete',
            subjectId: found.Id,
            title: 'Permanently Delete Subject',
            message: `Are you sure you want to permanently delete "${found.Name}"? This action cannot be undone.`,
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
                await archiveMySubject({ subjectId });
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Subject Archived',
                        message: 'Your PFE subject has been archived.',
                        variant: 'success'
                    })
                );
            } else if (action === 'delete') {
                await deleteMySubject({ subjectId });
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Subject Deleted',
                        message: 'Your PFE subject has been permanently deleted.',
                        variant: 'success'
                    })
                );
            }
            this.isConfirmModalOpen = false;
            if (this.wiredSubjectsResult) {
                await refreshApex(this.wiredSubjectsResult);
            }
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
            return 'Unable to load your PFE subjects.';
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
        return 'Unable to load your PFE subjects.';
    }
}
