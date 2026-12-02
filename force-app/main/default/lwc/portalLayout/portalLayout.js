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
import {
    getNavigationItems,
    resolveActiveNavId,
    resolveCurrentPageName
} from 'c/portalNavigationConfig';

const USER_FIELDS = [NAME_FIELD, SMALL_PHOTO_FIELD, IS_PHOTO_ACTIVE_FIELD];

/**
 * @slot default
 */
export default class PortalLayout extends NavigationMixin(LightningElement) {
    isGuest = IS_GUEST;
    userId = USER_ID;
    isMobileMenuOpen = false;
    isContextLoading = !IS_GUEST;
    hasRedirectedHome = false;

    currentPageRef;
    userRecord;
    portalContext;
    contextError = false;

    @wire(CurrentPageReference)
    wiredPageReference(pageRef) {
        this.currentPageRef = pageRef;
        this.redirectNonTeacherFromRootIfNeeded();
    }

    @wire(getRecord, { recordId: '$userId', fields: USER_FIELDS })
    wiredUser({ data }) {
        if (data) {
            this.userRecord = data;
        }
    }

    @wire(getPortalUserContext)
    wiredPortalContext({ data, error }) {
        if (data) {
            this.portalContext = data;
            this.contextError = false;
            this.isContextLoading = false;
            this.redirectNonTeacherFromRootIfNeeded();
        } else if (error) {
            this.portalContext = undefined;
            this.contextError = true;
            this.isContextLoading = false;
        }
    }

    get portalRole() {
        return this.portalContext?.role || 'unresolved';
    }

    get isRoleResolved() {
        return Boolean(this.portalContext?.isRoleResolved && !this.contextError);
    }

    get showUnresolvedAccessNotice() {
        return !this.isContextLoading && !this.isRoleResolved;
    }

    get accessNoticeTitle() {
        if (this.portalRole === 'internal_admin') {
            return 'Internal Salesforce User';
        }
        return 'Portal Access Unavailable';
    }

    get accessNoticeMessage() {
        if (this.contextError) {
            return 'Unable to verify your portal role. Please refresh or contact the administrator.';
        }
        return (
            this.portalContext?.statusMessage ||
            'Your account does not have an assigned external portal role.'
        );
    }

    get isResponsible() {
        return Boolean(this.portalContext?.isResponsible);
    }

    get homePageName() {
        return this.portalContext?.homePageName || '';
    }

    get profilePageName() {
        if (this.portalRole === 'student') {
            return 'Student_Profile__c';
        }
        if (this.portalRole === 'teacher' || this.portalRole === 'responsible') {
            return 'My_Profile__c';
        }
        return '';
    }

    get sidebarSectionLabel() {
        switch (this.portalRole) {
            case 'student':
                return 'Student Portal';
            case 'responsible':
                return 'Responsible Portal';
            case 'teacher':
                return 'Teacher Portal';
            default:
                return 'Portal';
        }
    }

    get navigationItems() {
        if (!this.isRoleResolved) {
            return [];
        }
        return getNavigationItems(this.portalRole);
    }

    get currentPageName() {
        const pathname = typeof window !== 'undefined' ? window.location.pathname : '';
        return resolveCurrentPageName(this.currentPageRef, pathname);
    }

    get isCurrentPageAllowed() {
        if (!this.isRoleResolved) {
            return false;
        }
        const allowed = this.portalContext?.allowedPages || [];
        return allowed.includes(this.currentPageName);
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
        if (!this.portalContext) {
            return '';
        }
        if (this.portalContext.academicGrade) {
            return `${this.portalContext.roleLabel} · ${this.portalContext.academicGrade}`;
        }
        return this.portalContext.roleLabel || '';
    }

    get photoUrl() {
        return this.userRecord?.fields?.SmallPhotoUrl?.value || '';
    }

    get hasCustomPhoto() {
        return Boolean(this.userRecord?.fields?.IsProfilePhotoActive?.value);
    }

    redirectNonTeacherFromRootIfNeeded() {
        if (
            this.hasRedirectedHome ||
            !this.isRoleResolved ||
            this.portalRole === 'teacher'
        ) {
            return;
        }

        if (this.currentPageName === 'Home' && this.homePageName && this.homePageName !== 'Home') {
            this.hasRedirectedHome = true;
            this.navigateToPage(this.homePageName);
        }
    }

    handleToggleMenu() {
        this.isMobileMenuOpen = !this.isMobileMenuOpen;
    }

    handleCloseDrawer() {
        this.isMobileMenuOpen = false;
    }

    handleReturnHome() {
        if (this.homePageName) {
            this.navigateToPage(this.homePageName);
        }
    }

    handleNavigate(event) {
        const pageName = event.detail?.pageName;
        this.isMobileMenuOpen = false;
        this.navigateToPage(pageName);
    }

    navigateToPage(pageName) {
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
