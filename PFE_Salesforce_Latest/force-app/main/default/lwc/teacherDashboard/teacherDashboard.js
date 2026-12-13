import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getTeacherDashboardData from '@salesforce/apex/TeacherDashboardController.getTeacherDashboardData';
import { REFRESH_DOMAIN, subscribeRefresh } from 'c/portalRefreshBus';

const DATE_FMT = new Intl.DateTimeFormat('en-US', {
    year: 'numeric',
    month: 'short',
    day: 'numeric'
});

const DATETIME_FMT = new Intl.DateTimeFormat('en-US', {
    year: 'numeric',
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
});

export default class TeacherDashboard extends NavigationMixin(LightningElement) {
    wiredDashboardResult;
    dashboardData;
    errorMessage = '';
    isLoading = true;
    isRefreshing = false;
    pendingMountRefresh = false;
    unsubscribeRefresh;

    connectedCallback() {
        this.pendingMountRefresh = true;
        this.unsubscribeRefresh = subscribeRefresh(
            [
                REFRESH_DOMAIN.SUBJECTS,
                REFRESH_DOMAIN.PROPOSALS,
                REFRESH_DOMAIN.NOTIFICATIONS,
                REFRESH_DOMAIN.PROJECTS,
                REFRESH_DOMAIN.PROFILE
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

    @wire(getTeacherDashboardData)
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
                'An unexpected error occurred while loading your dashboard.';
            this.isLoading = false;
        }
        if (this.pendingMountRefresh && (data !== undefined || error !== undefined)) {
            this.pendingMountRefresh = false;
            refreshApex(result);
        }
    }

    async handleRefresh() {
        if (!this.wiredDashboardResult || this.isRefreshing) {
            return;
        }
        this.isRefreshing = true;
        try {
            await refreshApex(this.wiredDashboardResult);
        } finally {
            this.isRefreshing = false;
        }
    }

    /* ── Welcome Section ── */

    get teacherName() {
        return this.dashboardData?.teacherName || 'Teacher';
    }

    get academicGrade() {
        return this.dashboardData?.academicGrade || '';
    }

    get photoUrl() {
        return this.dashboardData?.photoUrl || '';
    }

    get showPhoto() {
        return Boolean(this.dashboardData?.hasCustomPhoto && this.photoUrl);
    }

    get initials() {
        const name = this.teacherName;
        const parts = name.trim().split(/\s+/);
        if (parts.length === 1) {
            return parts[0].charAt(0).toUpperCase();
        }
        return (parts[0].charAt(0) + parts[parts.length - 1].charAt(0)).toUpperCase();
    }

    /* ── Statistics ── */

    get supervisedProjectsCount() {
        return this.dashboardData?.supervisedProjectsCount ?? 0;
    }

    get proposedSubjectsCount() {
        return this.dashboardData?.proposedSubjectsCount ?? 0;
    }

    get activeProjectsCount() {
        return this.dashboardData?.activeProjectsCount ?? 0;
    }

    get unreadNotificationsCount() {
        return this.dashboardData?.unreadNotificationsCount ?? 0;
    }

    /* ── Warnings ── */

    get warnings() {
        return this.dashboardData?.warnings || [];
    }

    get hasWarnings() {
        return this.warnings.length > 0;
    }

    /* ── Supervised Projects ── */

    get projects() {
        return (this.dashboardData?.recentProjects || []).map((p) => {
            const groupParts = [];
            if (p.groupName) {
                groupParts.push(p.groupName);
            }
            if (p.teamLeaderName) {
                groupParts.push(`Leader: ${p.teamLeaderName}`);
            }

            let dateDisplay = '';
            if (p.startDate && p.expectedEndDate) {
                dateDisplay = `${this.formatDate(p.startDate)} → ${this.formatDate(p.expectedEndDate)}`;
            } else if (p.startDate) {
                dateDisplay = `Started ${this.formatDate(p.startDate)}`;
            }

            return {
                ...p,
                groupDisplay: groupParts.join(' · '),
                dateDisplay,
                statusLabel: p.status || 'Unknown',
                statusClass: this.projectStatusClass(p.status)
            };
        });
    }

    get hasProjects() {
        return this.projects.length > 0;
    }

    /* ── Proposed Subjects ── */

    get proposals() {
        return (this.dashboardData?.recentProposals || []).map((prop) => ({
            ...prop,
            reviewStatusLabel: prop.reviewStatus || 'Pending',
            statusClass: this.proposalStatusClass(prop.reviewStatus),
            submissionDateDisplay: prop.submissionDate
                ? this.formatDate(prop.submissionDate)
                : 'Not specified'
        }));
    }

    get hasProposals() {
        return this.proposals.length > 0;
    }

    /* ── Notifications ── */

    get notifications() {
        return (this.dashboardData?.recentNotifications || []).map((n) => {
            const isUnread = !n.isRead;
            return {
                ...n,
                isUnread,
                readLabel: isUnread ? 'Unread' : 'Read',
                readBadgeClass: isUnread
                    ? 'td-status-pill td-pill-info'
                    : 'td-status-pill td-pill-neutral',
                rowClass: isUnread ? 'td-list-item td-list-item-unread' : 'td-list-item',
                dateDisplay: n.notificationDate
                    ? this.formatDateTime(n.notificationDate)
                    : 'Recent'
            };
        });
    }

    get hasNotifications() {
        return this.notifications.length > 0;
    }

    /* ── Navigation ── */

    handleViewAllProjects() {
        this.navigateToNamedPage('My_Supervised_Projects__c');
    }

    handleViewAllSubjects() {
        this.navigateToNamedPage('My_PFE_Subjects__c');
    }

    handleViewAllNotifications() {
        this.navigateToNamedPage('Notifications__c');
    }

    navigateToNamedPage(pageName) {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: pageName
            }
        });
    }

    /* ── Formatting & Badge Helpers ── */

    projectStatusClass(status) {
        switch (status) {
            case 'En cours':
                return 'td-status-pill td-pill-info';
            case 'Terminé':
                return 'td-status-pill td-pill-success';
            case 'Annulé':
                return 'td-status-pill td-pill-danger';
            default:
                return 'td-status-pill td-pill-neutral';
        }
    }

    proposalStatusClass(status) {
        switch (status) {
            case 'Acceptée':
                return 'td-status-pill td-pill-success';
            case 'Refusée':
                return 'td-status-pill td-pill-danger';
            case 'Modification demandée':
                return 'td-status-pill td-pill-warning';
            default:
                return 'td-status-pill td-pill-info';
        }
    }

    formatDate(rawDate) {
        try {
            return DATE_FMT.format(new Date(`${rawDate}T00:00:00`));
        } catch {
            return rawDate;
        }
    }

    formatDateTime(rawDateTime) {
        try {
            return DATETIME_FMT.format(new Date(rawDateTime));
        } catch {
            return rawDateTime;
        }
    }
}