import { LightningElement, wire } from 'lwc';
import getSupervisedProjects from '@salesforce/apex/TeacherPortalController.getSupervisedProjects';

export default class MySupervisedProjects extends LightningElement {
    data;
    errorMessage = '';
    isLoading = true;
    searchTerm = '';
    statusFilter = '';

    @wire(getSupervisedProjects)
    wiredProjects({ data, error }) {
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
