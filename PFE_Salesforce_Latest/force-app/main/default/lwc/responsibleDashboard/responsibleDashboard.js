import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getResponsibleDashboardData from '@salesforce/apex/ResponsiblePortalController.getResponsibleDashboardData';
import { REFRESH_DOMAIN, subscribeRefresh } from 'c/portalRefreshBus';

export default class ResponsibleDashboard extends NavigationMixin(LightningElement) {
    wiredDashboardResult;
    dashboardData;
    errorMessage = '';
    isLoading = true;
    pendingMountRefresh = false;
    unsubscribeRefresh;

    connectedCallback() {
        this.pendingMountRefresh = true;
        this.unsubscribeRefresh = subscribeRefresh(
            [
                REFRESH_DOMAIN.PROPOSALS,
                REFRESH_DOMAIN.SUBJECTS,
                REFRESH_DOMAIN.NOTIFICATIONS,
                REFRESH_DOMAIN.PROJECTS
            ],
            () => {
                if (this.wiredDashboardResult) {
                    refreshApex(this.wiredDashboardResult);
                }
            }
        );
    }

    disconnectedCallback() {
        if (this.unsubscribeRefresh) {
            this.unsubscribeRefresh();
        }
    }

    @wire(getResponsibleDashboardData)
    wiredDashboard(result) {
        this.wiredDashboardResult = result;
        const { data, error } = result;
        if (data) {
            this.dashboardData = data;
            this.errorMessage = '';
            this.isLoading = false;
        } else if (error) {
            this.dashboardData = undefined;
            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'Unable to load Responsible Dashboard data.';
            this.isLoading = false;
        }
        if (this.pendingMountRefresh && (data !== undefined || error !== undefined)) {
            this.pendingMountRefresh = false;
            refreshApex(result);
        }
    }

    get responsibleName() {
        return this.dashboardData?.responsibleName || 'Responsible';
    }

    get roleMetaLine() {
        const parts = [];
        if (this.dashboardData?.academicGrade) {
            parts.push(this.dashboardData.academicGrade);
        }
        if (this.dashboardData?.responsibleType) {
            parts.push(`PFE Responsible (${this.dashboardData.responsibleType})`);
        }
        if (this.dashboardData?.academicYear) {
            parts.push(`Academic Year ${this.dashboardData.academicYear}`);
        }
        return parts.join(' · ');
    }

    get warnings() {
        return this.dashboardData?.warnings || [];
    }

    get hasWarnings() {
        return this.warnings.length > 0;
    }

    get pendingCount() {
        return this.dashboardData?.pendingCount ?? 0;
    }

    get acceptedCount() {
        return this.dashboardData?.acceptedCount ?? 0;
    }

    get modificationCount() {
        return this.dashboardData?.modificationCount ?? 0;
    }

    get rejectedCount() {
        return this.dashboardData?.rejectedCount ?? 0;
    }

    get catalogueCount() {
        return this.dashboardData?.catalogueCount ?? 0;
    }

    get pendingProposals() {
        return this.dashboardData?.pendingProposals || [];
    }

    get hasPendingProposals() {
        return this.pendingProposals.length > 0;
    }

    handleOpenReviewQueue() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Responsible_Proposals__c'
            }
        });
    }
}