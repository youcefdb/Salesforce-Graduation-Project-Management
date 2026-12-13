import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createProposition from '@salesforce/apex/StudentPortalController.createProposition';
import updateAndResubmitProposition from '@salesforce/apex/StudentPortalController.updateAndResubmitProposition';
import { REFRESH_DOMAIN, publishRefresh } from 'c/portalRefreshBus';

const SUBJECT_TYPE_OPTIONS = [
    { label: 'Classique', value: 'classique' },
    { label: 'Startup', value: 'startup' },
    { label: 'Label', value: 'label' },
    { label: 'Brevet', value: 'brevet' },
    { label: "Stage d'entreprise", value: "stage d'entreprise" }
];

const MAX_STUDENT_OPTIONS = [
    { label: '1 Student (Monôme)', value: '1' },
    { label: '2 Students (Binôme)', value: '2' }
];

const MAX_VISIBLE_TEACHERS = 15;

export default class StudentProposalModal extends LightningElement {
    _isOpen = false;
    _isEditMode = false;
    _proposal = null;

    @api studentSpecialtyId = null;
    @api studentSpecialtyName = '';
    @api studentSpecialtyError = '';
    @api teacherOptions = [];
    @api studentOptions = [];

    formTitle = '';
    formDescription = '';
    formTechnologies = '';
    formTeacherId = '';
    formSubjectType = 'classique';
    formMaxStudents = '1';
    selectedMemberIds = [];
    memberPickerId = '';
    isSubmitting = false;

    titleError = '';
    teacherError = '';
    groupError = '';
    descriptionError = '';

    teacherSearchTerm = '';
    isTeacherDropdownOpen = false;
    highlightedIndex = -1;

    @api
    get isOpen() {
        return this._isOpen;
    }
    set isOpen(value) {
        this._isOpen = Boolean(value);
        if (this._isOpen) {
            this.syncFormState();
        }
    }

    @api
    get isEditMode() {
        return this._isEditMode;
    }
    set isEditMode(value) {
        this._isEditMode = Boolean(value);
        if (this._isOpen) {
            this.syncFormState();
        }
    }

    @api
    get proposal() {
        return this._proposal;
    }
    set proposal(value) {
        this._proposal = value;
        if (this._isOpen) {
            this.syncFormState();
        }
    }

    syncFormState() {
        this.teacherSearchTerm = '';
        this.isTeacherDropdownOpen = false;
        this.highlightedIndex = -1;
        this.titleError = '';
        this.teacherError = '';
        this.groupError = '';
        this.descriptionError = '';
        this.memberPickerId = '';
        if (this._isEditMode && this._proposal) {
            this.formTitle = this._proposal.title || '';
            this.formDescription = this._proposal.description || '';
            this.formTechnologies = this._proposal.technologies || '';
            this.formTeacherId = this._proposal.requestedTeacherId || '';
            this.formMaxStudents = String(this._proposal.maxStudents || 1);
            this.selectedMemberIds = Array.isArray(this._proposal.groupMemberIds)
                ? [...this._proposal.groupMemberIds]
                : [];
        } else {
            this.formTitle = '';
            this.formDescription = '';
            this.formTechnologies = '';
            this.formTeacherId = '';
            this.formSubjectType = 'classique';
            this.formMaxStudents = '1';
            this.selectedMemberIds = [];
        }
    }

    get formModalTitle() {
        return this._isEditMode ? 'Edit & Resubmit Proposition' : 'Propose New PFE Subject';
    }

    get formModalSubtitle() {
        return this._isEditMode
            ? 'Update your submission and send it back for review.'
            : 'Submit your graduation project idea for review.';
    }

    get formSubmitLabel() {
        if (this.isSubmitting) {
            return this._isEditMode ? 'Resubmitting...' : 'Submitting...';
        }
        return this._isEditMode ? 'Save & Resubmit' : 'Submit Proposal';
    }

    get descriptionSectionNumber() {
        return this._isEditMode ? '03' : '04';
    }

    get editGroupName() {
        return this._proposal?.groupName || '';
    }

    get hasExistingGroup() {
        return Boolean(this._proposal?.groupId);
    }

    get maxStudentsNumber() {
        return parseInt(this.formMaxStudents, 10) || 1;
    }

    get totalTeamCount() {
        return 1 + this.selectedMemberIds.length;
    }

    get teamSummaryLabel() {
        return `${this.totalTeamCount} / ${this.maxStudentsNumber}`;
    }

    get selectedMembers() {
        const optionMap = new Map(
            (Array.isArray(this.studentOptions) ? this.studentOptions : []).map((o) => [o.value, o.label])
        );
        const fallbackNames = Array.isArray(this._proposal?.groupMemberNames)
            ? this._proposal.groupMemberNames
            : [];
        const fallbackIds = Array.isArray(this._proposal?.groupMemberIds)
            ? this._proposal.groupMemberIds
            : [];
        return this.selectedMemberIds.map((id) => {
            const fbIdx = fallbackIds.indexOf(id);
            const label = optionMap.get(id) || (fbIdx >= 0 ? fallbackNames[fbIdx] : id);
            return { id, label };
        });
    }

    get hasSelectedMembers() {
        return this.selectedMembers.length > 0;
    }

    get availableMemberOptions() {
        const chosen = new Set(this.selectedMemberIds);
        return (Array.isArray(this.studentOptions) ? this.studentOptions : [])
            .filter((o) => o.value && !chosen.has(o.value))
            .map((o) => ({ label: o.label, value: o.value }));
    }

    get canAddMember() {
        return this.totalTeamCount < this.maxStudentsNumber && this.availableMemberOptions.length > 0;
    }

    get hasSpecialtyError() {
        return Boolean(this.studentSpecialtyError);
    }

    get displaySpecialtyName() {
        return this.studentSpecialtyName || this._proposal?.specialiteName || 'Not assigned';
    }

    get isSubmitDisabled() {
        return this.isSubmitting || this.hasSpecialtyError;
    }

    get titleInputClass() {
        return this.titleError ? 'spm-input spm-input-invalid' : 'spm-input';
    }

    get descInputClass() {
        return this.descriptionError ? 'spm-textarea spm-input-invalid' : 'spm-textarea';
    }

    get teacherSearchClass() {
        return this.teacherError ? 'spm-search-input spm-input-invalid' : 'spm-search-input';
    }

    get subjectTypeOptions() {
        return SUBJECT_TYPE_OPTIONS.map((opt) => ({
            ...opt,
            selected: opt.value === this.formSubjectType
        }));
    }

    get maxStudentOptions() {
        return MAX_STUDENT_OPTIONS.map((opt) => ({
            ...opt,
            selected: opt.value === this.formMaxStudents
        }));
    }

    get sortedTeachers() {
        const list = Array.isArray(this.teacherOptions) ? [...this.teacherOptions] : [];
        return list.sort((a, b) =>
            (a.label || '').localeCompare(b.label || '', undefined, { sensitivity: 'base' })
        );
    }

    get matchingTeachers() {
        const term = (this.teacherSearchTerm || '').trim().toLowerCase();
        if (!term) {
            return this.sortedTeachers;
        }
        return this.sortedTeachers.filter(
            (t) =>
                (t.label || '').toLowerCase().includes(term) ||
                (t.meta || '').toLowerCase().includes(term)
        );
    }

    get visibleTeachers() {
        return this.matchingTeachers.slice(0, MAX_VISIBLE_TEACHERS).map((t, idx) => ({
            ...t,
            optionId: `teacher-option-${idx}`,
            isSelected: t.value === this.formTeacherId,
            hasMeta: Boolean(t.meta),
            optionClass:
                idx === this.highlightedIndex
                    ? 'spm-teacher-option spm-teacher-option-active'
                    : 'spm-teacher-option'
        }));
    }

    get hasVisibleTeachers() {
        return this.visibleTeachers.length > 0;
    }

    get hasMoreTeachersHint() {
        return this.matchingTeachers.length > MAX_VISIBLE_TEACHERS;
    }

    get moreTeachersHintText() {
        return `Showing ${MAX_VISIBLE_TEACHERS} of ${this.matchingTeachers.length} matching supervisors. Type to narrow results.`;
    }

    get selectedTeacherOption() {
        if (!this.formTeacherId) {
            return null;
        }
        return this.sortedTeachers.find((t) => t.value === this.formTeacherId) || null;
    }

    get hasSelectedTeacher() {
        return Boolean(this.selectedTeacherOption);
    }

    get activeDescendantId() {
        if (
            this.isTeacherDropdownOpen &&
            this.highlightedIndex >= 0 &&
            this.highlightedIndex < this.visibleTeachers.length
        ) {
            return this.visibleTeachers[this.highlightedIndex].optionId;
        }
        return undefined;
    }

    handleFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        const value = event.detail?.value !== undefined ? event.detail.value : event.target.value;
        if (field === 'title') {
            this.formTitle = value;
            if (this.titleError) this.titleError = '';
        } else if (field === 'description') {
            this.formDescription = value;
            if (this.descriptionError) this.descriptionError = '';
        } else if (field === 'technologies') {
            this.formTechnologies = value;
        } else if (field === 'subjectType') {
            this.formSubjectType = value;
        } else if (field === 'maxStudents') {
            this.formMaxStudents = value;
            if (this.groupError) this.groupError = '';
        }
    }

    handleMemberPickerChange(event) {
        this.memberPickerId = event.target.value || '';
    }

    handleAddMember() {
        if (!this.memberPickerId) {
            return;
        }
        if (this.totalTeamCount >= this.maxStudentsNumber) {
            this.groupError = `Maximum group size (${this.maxStudentsNumber}) reached.`;
            return;
        }
        if (!this.selectedMemberIds.includes(this.memberPickerId)) {
            this.selectedMemberIds = [...this.selectedMemberIds, this.memberPickerId];
        }
        this.memberPickerId = '';
        this.groupError = '';
    }

    handleRemoveMember(event) {
        const removeId = event.currentTarget.dataset.id;
        this.selectedMemberIds = this.selectedMemberIds.filter((id) => id !== removeId);
        this.groupError = '';
    }

    handleTeacherSearchFocus() {
        this.isTeacherDropdownOpen = true;
        this.highlightedIndex = this.visibleTeachers.length > 0 ? 0 : -1;
    }

    handleTeacherSearchInput(event) {
        this.teacherSearchTerm = event.target.value || '';
        this.isTeacherDropdownOpen = true;
        this.highlightedIndex = this.visibleTeachers.length > 0 ? 0 : -1;
        if (this.teacherError) this.teacherError = '';
    }

    handleTeacherSearchKeydown(event) {
        if (event.key === 'ArrowDown') {
            event.preventDefault();
            this.isTeacherDropdownOpen = true;
            if (this.visibleTeachers.length > 0) {
                this.highlightedIndex = (this.highlightedIndex + 1) % this.visibleTeachers.length;
            }
        } else if (event.key === 'ArrowUp') {
            event.preventDefault();
            this.isTeacherDropdownOpen = true;
            if (this.visibleTeachers.length > 0) {
                this.highlightedIndex =
                    this.highlightedIndex <= 0
                        ? this.visibleTeachers.length - 1
                        : this.highlightedIndex - 1;
            }
        } else if (event.key === 'Enter' && this.isTeacherDropdownOpen) {
            if (
                this.highlightedIndex >= 0 &&
                this.highlightedIndex < this.visibleTeachers.length
            ) {
                event.preventDefault();
                this.selectTeacherByValue(this.visibleTeachers[this.highlightedIndex].value);
            }
        } else if (event.key === 'Escape') {
            event.stopPropagation();
            this.isTeacherDropdownOpen = false;
            this.highlightedIndex = -1;
        }
    }

    handleModalKeydown(event) {
        if (event.key === 'Escape' && !this.isSubmitting) {
            this.handleClose();
        }
    }

    handleSelectTeacher(event) {
        const val = event.currentTarget.dataset.value;
        this.selectTeacherByValue(val);
    }

    selectTeacherByValue(val) {
        if (!val) {
            return;
        }
        this.formTeacherId = val;
        this.teacherSearchTerm = '';
        this.teacherError = '';
        this.isTeacherDropdownOpen = false;
        this.highlightedIndex = -1;
    }

    handleClearSelectedTeacher() {
        this.formTeacherId = '';
        this.teacherSearchTerm = '';
        this.isTeacherDropdownOpen = true;
        this.highlightedIndex = this.visibleTeachers.length > 0 ? 0 : -1;
    }

    handleCloseDropdown() {
        this.isTeacherDropdownOpen = false;
        this.highlightedIndex = -1;
    }

    handleClose() {
        if (this.isSubmitting) {
            return;
        }
        this.dispatchEvent(new CustomEvent('close'));
    }

    validateForm() {
        this.titleError = '';
        this.teacherError = '';
        this.groupError = '';
        this.descriptionError = '';
        let firstInvalidSelector = null;

        if (!this.formTitle || !this.formTitle.trim()) {
            this.titleError = 'Please enter a subject title.';
            firstInvalidSelector = firstInvalidSelector || '[data-field="title"]';
        }
        if (!this._isEditMode && !this.formTeacherId) {
            this.teacherError = 'Please select a requested supervisor.';
            firstInvalidSelector = firstInvalidSelector || '.spm-search-input';
        }
        if (this._isEditMode && this.totalTeamCount > this.maxStudentsNumber) {
            this.groupError = `Remove extra member(s) before reducing max students to ${this.maxStudentsNumber}.`;
            firstInvalidSelector = firstInvalidSelector || '[data-field="maxStudents"]';
        }
        if (!this.formDescription || !this.formDescription.trim()) {
            this.descriptionError = 'Please describe your proposed PFE subject.';
            firstInvalidSelector = firstInvalidSelector || '[data-field="description"]';
        }

        if (firstInvalidSelector) {
            const target = this.template.querySelector(firstInvalidSelector);
            if (target && typeof target.focus === 'function') {
                target.focus();
            }
            return false;
        }
        return true;
    }

    async handleSubmit() {
        if (this.isSubmitting) {
            return;
        }
        if (this.hasSpecialtyError) {
            this.showToast('Validation Error', this.studentSpecialtyError, 'error');
            return;
        }
        if (!this.validateForm()) {
            return;
        }

        this.isSubmitting = true;
        try {
            if (this._isEditMode && this._proposal) {
                await updateAndResubmitProposition({
                    proposalId: this._proposal.id,
                    title: this.formTitle.trim(),
                    description: this.formDescription.trim(),
                    technologies: this.formTechnologies ? this.formTechnologies.trim() : '',
                    specialiteId: null,
                    maxStudents: this.maxStudentsNumber,
                    memberStudentIds: [...this.selectedMemberIds]
                });
                this.showToast('Success', 'Proposition updated and resubmitted for review.', 'success');
            } else {
                await createProposition({
                    title: this.formTitle.trim(),
                    description: this.formDescription.trim(),
                    technologies: this.formTechnologies ? this.formTechnologies.trim() : '',
                    specialiteId: null,
                    requestedTeacherId: this.formTeacherId,
                    subjectType: this.formSubjectType,
                    maxStudents: parseInt(this.formMaxStudents, 10) || 1
                });
                this.showToast(
                    'Success',
                    'Proposition submitted to your requested supervisor and Responsible.',
                    'success'
                );
            }
            publishRefresh([REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.NOTIFICATIONS]);
            this.dispatchEvent(new CustomEvent('submitted'));
        } catch (error) {
            this.showToast('Error', error?.body?.message || error?.message || 'An unexpected error occurred.', 'error');
        } finally {
            this.isSubmitting = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}