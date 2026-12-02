import { LightningElement, api } from 'lwc';
import PORTAL_LOGO from '@salesforce/resourceUrl/portalLogo';

export default class PortalHeader extends LightningElement {
    @api platformName = 'PFE Platform';
    @api userName = '';
    @api roleLabel = '';
    @api photoUrl = '';
    @api hasCustomPhoto = false;
    @api isMobileMenuOpen = false;
    @api homePageName = '';
    @api profilePageName = '';
    @api showPortalActions = false;

    logoUrl = PORTAL_LOGO;

    get displayName() {
        return this.userName || 'Portal User';
    }

    get showUserPhoto() {
        return Boolean(this.photoUrl && this.hasCustomPhoto);
    }

    get initials() {
        const name = this.displayName;
        const parts = name.trim().split(/\s+/);
        if (parts.length === 1) {
            return parts[0].charAt(0).toUpperCase();
        }
        return (parts[0].charAt(0) + parts[parts.length - 1].charAt(0)).toUpperCase();
    }

    handleToggleMenu() {
        this.dispatchEvent(new CustomEvent('togglemenu'));
    }

    handleLogoClick() {
        if (this.homePageName) {
            this.dispatchNavigate(this.homePageName);
        }
    }

    handleNotificationsClick() {
        if (this.showPortalActions) {
            this.dispatchNavigate('Notifications__c');
        }
    }

    handleProfileClick() {
        if (this.profilePageName) {
            this.dispatchNavigate(this.profilePageName);
        }
    }

    handleLogoutClick() {
        this.dispatchEvent(new CustomEvent('logout'));
    }

    dispatchNavigate(pageName) {
        this.dispatchEvent(
            new CustomEvent('navigate', {
                detail: { pageName }
            })
        );
    }
}
