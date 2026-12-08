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
        this.unsubscribeRefresh = subscribeRefresh([REFRESH_DOMAIN.PROJECTS], () => {
            if (this.wiredProjectsResult) {
                refreshApex(this.wiredProjectsResult);
            }
        });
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
        return list.filter((p) => {
            if (this.statusFilter && p.status !== this.statusFilter) {
                return false;
            }
            if (term) {
                const hay = `${p.title || ''} ${p.groupName || ''} ${p.teamLeaderName || ''}`.toLowerCase();
                if (!hay.includes(term)) {
                    return false;
                }
            }
            return true;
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