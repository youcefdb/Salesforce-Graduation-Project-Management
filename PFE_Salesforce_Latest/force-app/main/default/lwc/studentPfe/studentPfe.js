import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getStudentPfeData from '@salesforce/apex/StudentPortalController.getStudentPfeData';
import changeRequestedTeacher from '@salesforce/apex/StudentPortalController.changeRequestedTeacher';
import searchEligibleTeammates from '@salesforce/apex/StudentPortalController.searchEligibleTeammates';
import sendTeamInvitation from '@salesforce/apex/StudentPortalController.sendTeamInvitation';
import cancelTeamInvitation from '@salesforce/apex/StudentPortalController.cancelTeamInvitation';
import respondToTeamInvitation from '@salesforce/apex/StudentPortalController.respondToTeamInvitation';
import { REFRESH_DOMAIN, subscribeRefresh, publishRefresh } from 'c/portalRefreshBus';

function decisionBadgeClass(decision) {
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

export default class StudentPfe extends LightningElement {
    wiredPfeResult;
    pfeData;
    errorMessage = '';
    isLoading = true;
    pendingMountRefresh = false;
    unsubscribeRefresh;

    isEditModalOpen = false;
    editingProposal = null;

    isTeacherModalOpen = false;
    teacherModalProposal = null;
    newTeacherId = '';
    isSubmitting = false;

    isTeamModalOpen = false;
    teamSearchTerm = '';
    eligibleStudents = [];
    isSearchingStudents = false;
    teamActionError = '';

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
                'Unable to load Student PFE information.';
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

    get confirmedSubjectTitle() {
        return this.pfeData?.confirmedSubjectTitle || '';
    }

    get confirmedSubjectStatus() {
        return this.pfeData?.confirmedSubjectStatus || '';
    }

    get confirmedSubjectSupervisorName() {
        return this.pfeData?.confirmedSubjectSupervisorName || '';
    }

    get confirmedSubjectId() {
        return this.pfeData?.confirmedSubjectId || null;
    }

    get confirmedSubjectDescription() {
        return this.pfeData?.confirmedSubjectDescription || '';
    }

    get confirmedSubjectTechnologies() {
        return this.pfeData?.confirmedSubjectTechnologies || '';
    }

    get pfeMemberNamesLabel() {
        const names = this.pfeData?.pfeMemberNames || [];
        return names.join(', ');
    }

    get hasPfeMembers() {
        return (this.pfeData?.pfeMemberNames || []).length > 0;
    }

    get teamStatus() {
        return this.pfeData?.teamStatus || null;
    }

    get canSelectTeamMembers() {
        return Boolean(this.pfeData?.canSelectTeamMembers && !this.hasActivePfe);
    }

    get teamSummaryLabel() {
        const ts = this.teamStatus;
        if (!ts) {
            return '';
        }
        return `${ts.activeCount || 0} / ${ts.maxMembers || 2} accepted · ${ts.remainingSlots || 0} slot(s) available`;
    }

    get activeTeamMembers() {
        return (this.teamStatus?.activeMembers || []).map((m) => ({
            ...m,
            roleLabel: m.isLeader ? 'Team Leader' : 'Member'
        }));
    }

    get teamInvitations() {
        return (this.teamStatus?.invitations || []).map((inv) => ({
            ...inv,
            isPending: inv.status === 'En attente',
            badgeClass:
                inv.status === 'En attente'
                    ? 'mp-badge mp-badge-warning'
                    : inv.status === 'Refusee'
                    ? 'mp-badge mp-badge-danger'
                    : 'mp-badge mp-badge-neutral'
        }));
    }

    get hasTeamInvitations() {
        return this.teamInvitations.length > 0;
    }

    get hasEligibleStudents() {
        return this.eligibleStudents.length > 0;
    }

    get canInviteMore() {
        return (this.teamStatus?.remainingSlots || 0) > 0;
    }

    get incomingInvitations() {
        return this.pfeData?.incomingInvitations || [];
    }

    get hasIncomingInvitations() {
        return this.incomingInvitations.length > 0;
    }

    get showConfirmedSubjectNotice() {
        return !this.hasActivePfe && this.hasConfirmedSubject;
    }

    get acceptedProposition() {
        return this.myProposals.find((p) => p.isFullyApproved) || null;
    }

    get showAcceptedPropositionNotice() {
        return !this.hasActivePfe && !this.hasConfirmedSubject && this.hasAcceptedProposition;
    }

    get isSubmissionPeriodOpen() {
        return Boolean(this.pfeData?.isSubmissionPeriodOpen);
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

    get studentOptions() {
        return (this.pfeData?.studentOptions || []).map((st) => ({
            label: st.meta ? `${st.label} (${st.meta})` : st.label,
            value: st.value
        }));
    }

    get changeTeacherOptions() {
        const currentReqId = this.teacherModalProposal?.requestedTeacherId;
        return this.teacherOptions.filter((opt) => opt.value !== currentReqId);
    }

    get myProposals() {
        const items = this.pfeData?.myProposals || [];
        return items.map((p) => ({
            ...p,
            teacherBadgeClass: decisionBadgeClass(p.teacherDecision),
            responsibleBadgeClass: decisionBadgeClass(p.decision),
            teacherDecisionLabel: p.teacherDecision || 'En attente',
            responsibleDecisionLabel: p.decision || 'En attente',
            canEditNow: Boolean(p.canEdit && this.isSubmissionPeriodOpen),
            canChangeTeacherNow: Boolean(p.canChangeTeacher && this.isSubmissionPeriodOpen),
            isFullyApproved: p.teacherDecision === 'Acceptée' && p.decision === 'Acceptée',
            displaySupervisor: p.acceptedTeacherName || p.requestedTeacherName || 'Not specified'
        }));
    }

    get hasMyProposals() {
        return this.myProposals.length > 0;
    }

    handleOpenEditModal(event) {
        const propId = event.currentTarget.dataset.id;
        const prop = this.myProposals.find((p) => p.id === propId);
        if (!prop || !prop.canEditNow) {
            return;
        }
        this.editingProposal = prop;
        this.isEditModalOpen = true;
    }

    handleCloseEditModal() {
        this.isEditModalOpen = false;
        this.editingProposal = null;
    }

    async handleEditSubmitted() {
        this.isEditModalOpen = false;
        this.editingProposal = null;
        if (this.wiredPfeResult) {
            await refreshApex(this.wiredPfeResult);
        }
    }

    handleOpenTeacherModal(event) {
        const propId = event.currentTarget.dataset.id;
        const prop = this.myProposals.find((p) => p.id === propId);
        if (!prop || !prop.canChangeTeacherNow) {
            return;
        }
        this.teacherModalProposal = prop;
        this.newTeacherId = '';
        this.isTeacherModalOpen = true;
    }

    handleCloseTeacherModal() {
        if (this.isSubmitting) {
            return;
        }
        this.isTeacherModalOpen = false;
        this.teacherModalProposal = null;
    }

    handleNewTeacherChange(event) {
        this.newTeacherId = event.detail?.value;
    }

    async handleSubmitChangeTeacher() {
        if (!this.newTeacherId) {
            this.showToast('Validation Error', 'Please select a new supervisor.', 'error');
            return;
        }
        this.isSubmitting = true;
        try {
            await changeRequestedTeacher({
                proposalId: this.teacherModalProposal.id,
                newTeacherId: this.newTeacherId
            });
            this.showToast('Success', 'Supervision request sent to the newly selected teacher.', 'success');
            this.isTeacherModalOpen = false;
            this.teacherModalProposal = null;
            await refreshApex(this.wiredPfeResult);
            publishRefresh([REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.NOTIFICATIONS]);
        } catch (error) {
            this.showToast('Error', error?.body?.message || error?.message || 'An unexpected error occurred.', 'error');
        } finally {
            this.isSubmitting = false;
        }
    }

    async handleOpenTeamModal() {
        if (!this.canSelectTeamMembers || !this.confirmedSubjectId) {
            return;
        }
        this.teamSearchTerm = '';
        this.teamActionError = '';
        this.isTeamModalOpen = true;
        await this.loadEligibleStudents();
    }

    handleCloseTeamModal() {
        if (this.isSubmitting) {
            return;
        }
        this.isTeamModalOpen = false;
        this.teamActionError = '';
        this.eligibleStudents = [];
    }

    handleTeamSearchChange(event) {
        this.teamSearchTerm = event.target.value || '';
    }

    async handleSearchEligible() {
        await this.loadEligibleStudents();
    }

    async loadEligibleStudents() {
        if (!this.confirmedSubjectId) {
            return;
        }
        this.isSearchingStudents = true;
        this.teamActionError = '';
        try {
            const rows = await searchEligibleTeammates({
                subjectId: this.confirmedSubjectId,
                searchTerm: this.teamSearchTerm
            });
            this.eligibleStudents = rows || [];
        } catch (error) {
            this.eligibleStudents = [];
            this.teamActionError = error?.body?.message || error?.message || 'Unable to search eligible students.';
        } finally {
            this.isSearchingStudents = false;
        }
    }

    async handleSendInvitation(event) {
        const studentId = event.currentTarget.dataset.id;
        if (!studentId || !this.confirmedSubjectId) {
            return;
        }
        this.isSubmitting = true;
        this.teamActionError = '';
        try {
            await sendTeamInvitation({
                subjectId: this.confirmedSubjectId,
                invitedStudentId: studentId
            });
            this.showToast('Invitation Sent', 'Team invitation sent to the selected student.', 'success');
            await refreshApex(this.wiredPfeResult);
            await this.loadEligibleStudents();
            publishRefresh([REFRESH_DOMAIN.PROJECTS, REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.NOTIFICATIONS]);
        } catch (error) {
            this.teamActionError = error?.body?.message || error?.message || 'Unable to send invitation.';
        } finally {
            this.isSubmitting = false;
        }
    }

    async handleCancelInvitation(event) {
        const invitationId = event.currentTarget.dataset.id;
        if (!invitationId) {
            return;
        }
        this.isSubmitting = true;
        this.teamActionError = '';
        try {
            await cancelTeamInvitation({ invitationId });
            this.showToast('Invitation Cancelled', 'The pending invitation has been cancelled.', 'success');
            await refreshApex(this.wiredPfeResult);
            await this.loadEligibleStudents();
            publishRefresh([REFRESH_DOMAIN.PROJECTS, REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.NOTIFICATIONS]);
        } catch (error) {
            this.teamActionError = error?.body?.message || error?.message || 'Unable to cancel invitation.';
        } finally {
            this.isSubmitting = false;
        }
    }

    async handleAcceptInvitation(event) {
        await this.submitInvitationResponse(event.currentTarget.dataset.id, true);
    }

    async handleRejectInvitation(event) {
        await this.submitInvitationResponse(event.currentTarget.dataset.id, false);
    }

    async submitInvitationResponse(invitationId, accept) {
        if (!invitationId) {
            return;
        }
        this.isSubmitting = true;
        try {
            await respondToTeamInvitation({ invitationId, accept });
            const msg = accept
                ? 'Invitation accepted! Your PFE project is now assigned.'
                : 'Invitation rejected.';
            this.showToast(accept ? 'Invitation Accepted' : 'Invitation Declined', msg, 'success');
            await refreshApex(this.wiredPfeResult);
            publishRefresh([REFRESH_DOMAIN.PROJECTS, REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS, REFRESH_DOMAIN.NOTIFICATIONS]);
        } catch (error) {
            this.showToast('Error', error?.body?.message || error?.message || 'Unable to process invitation response.', 'error');
        } finally {
            this.isSubmitting = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}