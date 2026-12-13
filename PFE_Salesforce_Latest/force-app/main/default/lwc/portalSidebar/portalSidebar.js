import { LightningElement, api } from 'lwc';

export default class PortalSidebar extends LightningElement {
    @api navigationItems = [];
    @api activeNavId = '';
    @api isMobileOpen = false;
    @api sectionLabel = 'Teacher Portal';
    @api unreadNotificationCount = 0;

    get normalizedUnreadCount() {
        const val = Number(this.unreadNotificationCount);
        return Number.isFinite(val) && val > 0 ? Math.floor(val) : 0;
    }

    get sidebarClass() {
        return this.isMobileOpen ? 'ps-sidebar ps-sidebar-open' : 'ps-sidebar';
    }

    get computedItems() {
        const unread = this.normalizedUnreadCount;
        const badgeText = unread > 99 ? '99+' : String(unread);
        return (this.navigationItems || []).map((item) => {
            const isActive = item.id === this.activeNavId;
            const isNotificationsItem = item.pageName === 'Notifications__c';
            const showBadge = isNotificationsItem && unread > 0;
            const ariaLabel = showBadge
                ? unread === 1
                    ? `${item.label}, 1 unread notification`
                    : unread > 99
                      ? `${item.label}, more than 99 unread notifications`
                      : `${item.label}, ${unread} unread notifications`
                : item.label;
            return {
                ...item,
                isActive,
                showBadge,
                badgeText,
                ariaLabel,
                itemClass: isActive ? 'ps-nav-item ps-nav-item-active' : 'ps-nav-item',
                iconClass: isActive ? 'ps-nav-icon ps-nav-icon-active' : 'ps-nav-icon',
                ariaCurrent: isActive ? 'page' : 'false'
            };
        });
    }

    handleNavClick(event) {
        const pageName = event.currentTarget.dataset.page;
        const navId = event.currentTarget.dataset.id;

        this.dispatchEvent(
            new CustomEvent('navigate', {
                detail: { pageName, navId }
            })
        );
    }

    handleLogoutClick() {
        this.dispatchEvent(new CustomEvent('logout'));
    }

    handleCloseDrawer() {
        this.dispatchEvent(new CustomEvent('closedrawer'));
    }
}