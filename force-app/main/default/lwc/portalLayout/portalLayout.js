import { LightningElement, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { getRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import USER_ID from '@salesforce/user/Id';
import IS_GUEST from '@salesforce/user/isGuest';
import BASE_PATH from '@salesforce/community/basePath';
import NAME_FIELD from '@salesforce/schema/User.Name';
import SMALL_PHOTO_FIELD from '@salesforce/schema/User.SmallPhotoUrl';
import IS_PHOTO_ACTIVE_FIELD from '@salesforce/schema/User.IsProfilePhotoActive';
import getPortalUserContext from '@salesforce/apex/PortalContextController.getPortalUserContext';
import { getNavigationItems, resolveActiveNavId } from 'c/portalNavigationConfig';

const USER_FIELDS = [NAME_FIELD, SMALL_PHOTO_FIELD, IS_PHOTO_ACTIVE_FIELD];

/**
 * @slot default
 */
export default class PortalLayout extends NavigationMixin(LightningElement) {
    isGuest = IS_GUEST;
    userId = USER_ID;
    isMobileMenuOpen = false;

    currentPageRef;
    userRecord;
    portalContext;

    @wire(CurrentPageReference)
    wiredPageReference(pageRef) {
        this.currentPageRef = pageRef;
    }

    @wire(getRecord, { recordId: '$userId', fields: USER_FIELDS })
    wiredUser({ data }) {
        if (data) {
            this.userRecord = data;
        }
    }

    @wire(getPortalUserContext)
    wiredPortalContext({ data }) {
        if (data) {
            this.portalContext = data;
        }
    }

    get portalRole() {
        return this.portalContext?.role || 'teacher';
    }

    get sidebarSectionLabel() {
        return this.portalRole === 'student' ? 'Student Portal' : 'Teacher Portal';
    }

    get navigationItems() {
        return getNavigationItems(this.portalRole);
    }

    get activeNavId() {
        const pathname = typeof window !== 'undefined' ? window.location.pathname : '';
        return resolveActiveNavId(this.currentPageRef, pathname, this.navigationItems);
    }

    get displayName() {
        return (
            this.portalContext?.displayName ||
            this.userRecord?.fields?.Name?.value ||
            'Portal User'
        );
    }

    get roleLabel() {
        if (this.portalContext?.academicGrade) {
            return `${this.portalContext.roleLabel || 'Teacher'} · ${this.portalContext.academicGrade}`;
        }
        return this.portalContext?.roleLabel || 'Teacher';
    }

    get photoUrl() {
        return this.userRecord?.fields?.SmallPhotoUrl?.value || '';
    }

    get hasCustomPhoto() {
        return Boolean(this.userRecord?.fields?.IsProfilePhotoActive?.value);
    }

    handleToggleMenu() {
        this.isMobileMenuOpen = !this.isMobileMenuOpen;
    }

    handleCloseDrawer() {
        this.isMobileMenuOpen = false;
    }

    handleNavigate(event) {
        const pageName = event.detail?.pageName;
        this.isMobileMenuOpen = false;

        if (!pageName) {
            return;
        }

        try {
            this[NavigationMixin.Navigate]({
                type: 'comm__namedPage',
                attributes: {
                    name: pageName
                }
            });
        } catch {
            this.showToast(
                'Page Unavailable',
                'The requested portal page could not be opened.',
                'warning'
            );
        }
    }

    handleLogout() {
        this.isMobileMenuOpen = false;

        try {
            this[NavigationMixin.Navigate]({
                type: 'comm__loginPage',
                attributes: {
                    actionName: 'logout'
                }
            });
        } catch {
            if (typeof window !== 'undefined') {
                const prefix = BASE_PATH || '';
                window.location.assign(`${prefix}/secur/logout.jsp`);
            }
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }
}
