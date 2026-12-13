import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getSupervisedProjects from '@salesforce/apex/TeacherPortalController.getSupervisedProjects';
import { REFRESH_DOMAIN, subscribeRefresh } from 'c/portalRefreshBus';

export default class MySupervisedProjects extends LightningElement {
    wiredProjectsResult;
    data;
    errorMessage = '';
    isLoading = true;
    searchTerm = '';
    statusFilter = '';
    pendingMountRefresh = false;
    unsubscribeRefresh;

    connectedCallback() {
        this.pendingMountRefresh = true;
        this.unsubscribeRefresh = subscribeRefresh(
            [REFRESH_DOMAIN.PROJECTS, REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS],
            () => {
                if (this.wiredProjectsResult) {
                    refreshApex(this.wiredProjectsResult);
                }
            }
        );
    }

    disconnectedCallback() {
        if (this.unsubscribeRefresh) {
            this.unsubscribeRefresh();
        }
    }

    @wire(getSupervisedProjects)
    wiredProjects(result) {
        this.wiredProjectsResult = result;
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
                'Unable to load supervised projects.';
            this.isLoading = false;
        }
        if (this.pendingMountRefresh && (data !== undefined || error !== undefined)) {
            this.pendingMountRefresh = false;
            refreshApex(result);
        }
    }

    get totalCount() {
        return this.data?.totalCount ?? 0;
    }

    get activeCount() {
        return this.data?.activeCount ?? 0;
    }

    get completedCount() {
        return this.data?.completedCount ?? 0;
    }

    get filteredProjects() {
        const list = this.data?.projects || [];
        const term = (this.searchTerm || '').trim().toLowerCase();
        return list
            .filter((p) => {
                if (this.statusFilter && p.status !== this.statusFilter) {
                    return false;
                }
                if (term) {
                    const membersStr = Array.isArray(p.memberNames) ? p.memberNames.join(' ') : '';
                    const hay = `${p.title || ''} ${p.groupName || ''} ${p.teamLeaderName || ''} ${p.studentName || ''} ${p.studentMatricule || ''} ${p.technologies || ''} ${p.specialty || ''} ${membersStr}`.toLowerCase();
                    if (!hay.includes(term)) {
                        return false;
                    }
                }
                return true;
            })
            .map((p) => {
                const isFinalPfe = p.itemType === 'PFE';
                const members = Array.isArray(p.members) ? p.members : [];
                return {
                    ...p,
                    isFinalPfe,
                    isAwaitingGroup: !isFinalPfe,
                    typeLabel: isFinalPfe ? 'Final PFE Project' : 'Confirmed Subject',
                    typeBadgeClass: isFinalPfe ? 'mp-badge mp-badge-success' : 'mp-badge mp-badge-info',
                    hasSubjectDetails: Boolean(
                        p.description || p.objectives || p.technologies || p.specialty || p.subjectType || p.confirmationDate
                    ),
                    hasStudentInfo: Boolean(
                        p.studentName || p.studentMatricule || p.studentTrack || p.studentSpecialty || p.studentEmail
                    ),
                    hasMembers: members.length > 0,
                    members: members.map((m) => ({
                        ...m,
                        metaText: [m.matricule, m.studentTrack, m.specialty].filter(Boolean).join(' · ')
                    }))
                };
            });
    }

    get hasProjects() {
        return this.filteredProjects.length > 0;
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value || '';
    }

    handleStatusChange(event) {
        this.statusFilter = event.target.value || '';
    }
}