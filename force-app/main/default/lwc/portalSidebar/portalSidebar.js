import { LightningElement, api } from 'lwc';

export default class PortalSidebar extends LightningElement {
    @api navigationItems = [];
    @api activeNavId = '';
    @api isMobileOpen = false;
    @api sectionLabel = 'Teacher Portal';

    get sidebarClass() {
        return this.isMobileOpen ? 'ps-sidebar ps-sidebar-open' : 'ps-sidebar';
    }

    get computedItems() {
        return (this.navigationItems || []).map((item) => {
            const isActive = item.id === this.activeNavId;
            return {
                ...item,
                isActive,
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
