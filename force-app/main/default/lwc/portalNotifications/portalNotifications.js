import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getMyNotifications from '@salesforce/apex/PortalNotificationController.getMyNotifications';
import markAsRead from '@salesforce/apex/PortalNotificationController.markAsRead';
import markAllAsRead from '@salesforce/apex/PortalNotificationController.markAllAsRead';
import { REFRESH_DOMAIN, subscribeRefresh, publishRefresh } from 'c/portalRefreshBus';

export default class PortalNotifications extends NavigationMixin(LightningElement) {
    wiredResult;
    notifications = [];
    unreadCount = 0;
    errorMessage = '';
    isLoading = true;
    selectedFilter = 'all';
    searchTerm = '';
    pendingMountRefresh = false;
    unsubscribeRefresh;

    connectedCallback() {
        this.pendingMountRefresh = true;
        this.unsubscribeRefresh = subscribeRefresh([REFRESH_DOMAIN.NOTIFICATIONS], () => {
            if (this.wiredResult) {
                refreshApex(this.wiredResult);
            }
        });
    }

    disconnectedCallback() {
        if (this.unsubscribeRefresh) {
            this.unsubscribeRefresh();
        }
    }

    @wire(getMyNotifications)
    wiredNotifications(result) {
        this.wiredResult = result;
        const { data, error } = result;
        if (data) {
            this.notifications = data.notifications || [];
            this.unreadCount = data.unreadCount ?? 0;
            this.errorMessage = '';
            this.isLoading = false;
        } else if (error) {
            this.notifications = [];
            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'Unable to load notifications.';
            this.isLoading = false;
        }
        if (this.pendingMountRefresh && (data !== undefined || error !== undefined)) {
            this.pendingMountRefresh = false;
            refreshApex(result);
        }
    }

    get totalCount() {
        return this.notifications.length;
    }

    get readCount() {
        return Math.max(0, this.totalCount - this.unreadCount);
    }

    get hasUnread() {
        return this.unreadCount > 0;
    }

    get isAllSelected() {
        return this.selectedFilter === 'all';
    }

    get isUnreadSelected() {
        return this.selectedFilter === 'unread';
    }

    get isReadSelected() {
        return this.selectedFilter === 'read';
    }

    get allTabClass() {
        return this.isAllSelected ? 'nf-tab nf-tab-active' : 'nf-tab';
    }

    get unreadTabClass() {
        return this.isUnreadSelected ? 'nf-tab nf-tab-active' : 'nf-tab';
    }

    get readTabClass() {
        return this.isReadSelected ? 'nf-tab nf-tab-active' : 'nf-tab';
    }

    get filteredNotifications() {
        const term = (this.searchTerm || '').trim().toLowerCase();
        return this.notifications
            .filter((n) => {
                if (this.selectedFilter === 'unread' && n.isRead) {
                    return false;
                }
                if (this.selectedFilter === 'read' && !n.isRead) {
                    return false;
                }
                if (term) {
                    const hay = `${n.title || ''} ${n.message || ''} ${n.notificationType || ''}`.toLowerCase();
                    if (!hay.includes(term)) {
                        return false;
                    }
                }
                return true;
            })
            .map((n) => ({
                ...n,
                hasTargetLink: Boolean(
                    n.notificationType === 'Sujet' &&
                    n.linkedRecordId &&
                    String(n.linkedRecordId).startsWith('/plateformePfe/')
                )
            }));
    }

    get hasFilteredNotifications() {
        return this.filteredNotifications.length > 0;
    }

    handleFilterSelect(event) {
        const filter = event.currentTarget.dataset.filter;
        if (filter) {
            this.selectedFilter = filter;
        }
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value || '';
    }

    async handleMarkRead(event) {
        const id = event.currentTarget.dataset.id;
        if (!id) {
            return;
        }
        try {
            await markAsRead({ notificationId: id });
            await refreshApex(this.wiredResult);
            publishRefresh([REFRESH_DOMAIN.NOTIFICATIONS]);
        } catch (err) {
            this.errorMessage = err?.body?.message || 'Unable to update notification.';
        }
    }

    async handleMarkAllRead() {
        try {
            await markAllAsRead();
            await refreshApex(this.wiredResult);
            publishRefresh([REFRESH_DOMAIN.NOTIFICATIONS]);
        } catch (err) {
            this.errorMessage = err?.body?.message || 'Unable to update notifications.';
        }
    }

    async handleOpenNotification(event) {
        const id = event.currentTarget.dataset.id;
        const url = event.currentTarget.dataset.url;
        const isRead = event.currentTarget.dataset.read === 'true';
        if (!url) {
            return;
        }
        if (id && !isRead) {
            try {
                await markAsRead({ notificationId: id });
                if (this.wiredResult) {
                    await refreshApex(this.wiredResult);
                }
                publishRefresh([REFRESH_DOMAIN.NOTIFICATIONS]);
            } catch {
                // Navigation should still proceed even if markAsRead fails.
            }
        }
        this[NavigationMixin.Navigate]({
            type: 'standard__webPage',
            attributes: { url }
        });
    }
}