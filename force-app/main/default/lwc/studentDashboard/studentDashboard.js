import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getStudentDashboardData from '@salesforce/apex/StudentPortalController.getStudentDashboardData';

export default class StudentDashboard extends NavigationMixin(LightningElement) {
    dashboardData;
    errorMessage = '';
    isLoading = true;

    @wire(getStudentDashboardData)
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
                'Unable to load Student Dashboard.';
            this.isLoading = false;
        }
    }

    get studentName() {
        return this.dashboardData?.studentName || 'Student';
    }

    get metaLine() {
        const parts = [];
        if (this.dashboardData?.studentType) {
            parts.push(this.dashboardData.studentType);
        }
        if (this.dashboardData?.matricule) {
            parts.push(`Matricule: ${this.dashboardData.matricule}`);
        }
        if (this.dashboardData?.specialty) {
            parts.push(this.dashboardData.specialty);
        }
        return parts.join(' · ');
    }

    get hasActivePfe() {
        return Boolean(this.dashboardData?.hasActivePfe);
    }

    get availableSubjectsCount() {
        return this.dashboardData?.availableSubjectsCount ?? 0;
    }

    get myProposalsCount() {
        return this.dashboardData?.myProposalsCount ?? 0;
    }

    get unreadNotificationsCount() {
        return this.dashboardData?.unreadNotificationsCount ?? 0;
    }

    get warnings() {
        return this.dashboardData?.warnings || [];
    }

    get hasWarnings() {
        return this.warnings.length > 0;
    }

    handleOpenMyPfe() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: { name: 'Student_PFE__c' }
        });
    }
}
