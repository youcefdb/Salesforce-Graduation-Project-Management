import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getResponsibleDashboardData from '@salesforce/apex/ResponsiblePortalController.getResponsibleDashboardData';

export default class ResponsibleDashboard extends NavigationMixin(LightningElement) {
    dashboardData;
    errorMessage = '';
    isLoading = true;

    @wire(getResponsibleDashboardData)
    wiredDashboard({ data, error }) {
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
