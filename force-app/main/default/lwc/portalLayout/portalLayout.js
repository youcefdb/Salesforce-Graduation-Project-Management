import { LightningElement, wire } from "lwc";
import { NavigationMixin, CurrentPageReference } from "lightning/navigation";
import LightningConfirm from "lightning/confirm";
import { getRecord, notifyRecordUpdateAvailable } from "lightning/uiRecordApi";
import { refreshApex } from "@salesforce/apex";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import USER_ID from "@salesforce/user/Id";
import IS_GUEST from "@salesforce/user/isGuest";
import BASE_PATH from "@salesforce/community/basePath";
import NAME_FIELD from "@salesforce/schema/User.Name";
import SMALL_PHOTO_FIELD from "@salesforce/schema/User.SmallPhotoUrl";
import IS_PHOTO_ACTIVE_FIELD from "@salesforce/schema/User.IsProfilePhotoActive";
import getPortalUserContext from "@salesforce/apex/PortalContextController.getPortalUserContext";
import getUnreadNotificationCount from "@salesforce/apex/PortalNotificationController.getUnreadNotificationCount";
import getRecentNotifications from "@salesforce/apex/PortalNotificationController.getRecentNotifications";
import markAsRead from "@salesforce/apex/PortalNotificationController.markAsRead";
import markAllAsRead from "@salesforce/apex/PortalNotificationController.markAllAsRead";
import {
  WORKSPACE_TEACHER,
  WORKSPACE_RESPONSIBLE,
  getNavigationItems,
  getAllowedPagesForRole,
  resolveActiveNavId,
  resolveCurrentPageName
} from "c/portalNavigationConfig";
import {
  REFRESH_DOMAIN,
  subscribeRefresh,
  publishRefresh
} from "c/portalRefreshBus";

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
  wiredUserResult;
  wiredContextResult;
  wiredUnreadCountResult;
  wiredRecentNotificationsResult;
  portalContext;
  contextError = false;
  activeWorkspace = "";
  unreadNotificationCount = 0;
  recentNotifications = [];
  isNotificationsLoading = true;
  hasNotificationsError = false;
  unsubscribeRefresh;
  unsubscribeNotificationsRefresh;

  connectedCallback() {
    this.unsubscribeRefresh = subscribeRefresh(
      [REFRESH_DOMAIN.PROFILE],
      async () => {
        if (this.userId) {
          try {
            await notifyRecordUpdateAvailable([{ recordId: this.userId }]);
          } catch {
            // Ignore LDS notification errors in offline/test contexts
          }
        }
        if (this.wiredUserResult) {
          refreshApex(this.wiredUserResult);
        }
        if (this.wiredContextResult) {
          refreshApex(this.wiredContextResult);
        }
      }
    );
    this.unsubscribeNotificationsRefresh = subscribeRefresh(
      [REFRESH_DOMAIN.NOTIFICATIONS],
      () => {
        this.refreshNotificationsState();
      }
    );
  }

  disconnectedCallback() {
    if (this.unsubscribeRefresh) {
      this.unsubscribeRefresh();
    }
    if (this.unsubscribeNotificationsRefresh) {
      this.unsubscribeNotificationsRefresh();
    }
  }

  @wire(CurrentPageReference)
  wiredPageReference(pageRef) {
    this.currentPageRef = pageRef;
    this.redirectNonTeacherFromRootIfNeeded();
    if (this.wiredUnreadCountResult || this.wiredRecentNotificationsResult) {
      this.refreshNotificationsState();
    }
  }

  @wire(getRecord, { recordId: "$userId", fields: USER_FIELDS })
  wiredUser(result) {
    this.wiredUserResult = result;
    if (result.data) {
      this.userRecord = result.data;
    }
  }

  @wire(getPortalUserContext)
  wiredPortalContext(result) {
    this.wiredContextResult = result;
    const { data, error } = result;
    if (data) {
      this.portalContext = data;
      this.contextError = false;
      this.initializeWorkspaceFromContext(data);
      this.isContextLoading = false;
      this.redirectNonTeacherFromRootIfNeeded();
    } else if (error) {
      this.portalContext = undefined;
      this.activeWorkspace = "";
      this.contextError = true;
      this.isContextLoading = false;
    }
  }

  @wire(getUnreadNotificationCount)
  wiredUnreadCount(result) {
    this.wiredUnreadCountResult = result;
    const { data, error } = result;
    if (typeof data === "number") {
      this.unreadNotificationCount = Math.max(0, data);
    } else if (error) {
      this.unreadNotificationCount = 0;
    }
  }

  @wire(getRecentNotifications, { limitSize: 8 })
  wiredRecentNotifications(result) {
    this.wiredRecentNotificationsResult = result;
    const { data, error } = result;
    if (Array.isArray(data)) {
      this.recentNotifications = data;
      this.hasNotificationsError = false;
      this.isNotificationsLoading = false;
    } else if (error) {
      this.recentNotifications = [];
      this.hasNotificationsError = true;
      this.isNotificationsLoading = false;
    }
  }

  refreshNotificationsState() {
    const tasks = [];
    if (this.wiredUnreadCountResult) {
      tasks.push(refreshApex(this.wiredUnreadCountResult));
    }
    if (this.wiredRecentNotificationsResult) {
      tasks.push(refreshApex(this.wiredRecentNotificationsResult));
    }
    return Promise.all(tasks);
  }

  get canSwitchWorkspace() {
    return Boolean(
      this.portalContext?.canSwitchWorkspace &&
      this.portalContext?.hasTeacherRecord &&
      this.portalContext?.isResponsible &&
      !this.portalContext?.hasRoleConflict &&
      !this.portalContext?.isStudent
    );
  }

  get showWorkspaceSelector() {
    return (
      this.isRoleResolved && this.canSwitchWorkspace && !this.activeWorkspace
    );
  }

  get portalRole() {
    if (this.canSwitchWorkspace) {
      if (this.activeWorkspace === WORKSPACE_TEACHER) {
        return "teacher";
      }
      if (this.activeWorkspace === WORKSPACE_RESPONSIBLE) {
        return "responsible";
      }
      return "unresolved";
    }
    return this.portalContext?.role || "unresolved";
  }

  get isRoleResolved() {
    return Boolean(this.portalContext?.isRoleResolved && !this.contextError);
  }

  get showUnresolvedAccessNotice() {
    return !this.isContextLoading && !this.isRoleResolved;
  }

  get accessNoticeTitle() {
    if (this.portalRole === "internal_admin") {
      return "Internal Salesforce User";
    }
    return "Portal Access Unavailable";
  }

  get accessNoticeMessage() {
    if (this.contextError) {
      return "Unable to verify your portal role. Please refresh or contact the administrator.";
    }
    return (
      this.portalContext?.statusMessage ||
      "Your account does not have an assigned external portal role."
    );
  }

  get isResponsible() {
    return Boolean(this.portalContext?.isResponsible);
  }

  get homePageName() {
    if (this.canSwitchWorkspace) {
      if (this.activeWorkspace === WORKSPACE_TEACHER) {
        return "Home";
      }
      if (this.activeWorkspace === WORKSPACE_RESPONSIBLE) {
        return "Responsible_Dashboard__c";
      }
      return "";
    }
    return this.portalContext?.homePageName || "";
  }

  get profilePageName() {
    if (this.portalRole === "student") {
      return "Student_Profile__c";
    }
    if (this.portalRole === "teacher" || this.portalRole === "responsible") {
      return "My_Profile__c";
    }
    return "";
  }

  get sidebarSectionLabel() {
    switch (this.portalRole) {
      case "student":
        return "Student Portal";
      case "responsible":
        return "Responsible Portal";
      case "teacher":
        return "Teacher Portal";
      default:
        return "Portal";
    }
  }

  get navigationItems() {
    if (!this.isRoleResolved) {
      return [];
    }
    return getNavigationItems(this.portalRole);
  }

  get currentPageName() {
    const pathname =
      typeof window !== "undefined" ? window.location.pathname : "";
    return resolveCurrentPageName(this.currentPageRef, pathname);
  }

  get isCurrentPageAllowed() {
    if (!this.isRoleResolved) {
      return false;
    }
    if (this.canSwitchWorkspace) {
      return getAllowedPagesForRole(this.portalRole).includes(
        this.currentPageName
      );
    }
    const allowed = this.portalContext?.allowedPages || [];
    return (
      allowed.includes(this.currentPageName) ||
      getAllowedPagesForRole(this.portalRole).includes(this.currentPageName)
    );
  }

  get activeNavId() {
    const pathname =
      typeof window !== "undefined" ? window.location.pathname : "";
    return resolveActiveNavId(
      this.currentPageRef,
      pathname,
      this.navigationItems
    );
  }

  get displayName() {
    return (
      this.portalContext?.displayName ||
      this.userRecord?.fields?.Name?.value ||
      "Portal User"
    );
  }

  get roleLabel() {
    if (!this.portalContext) {
      return "";
    }
    let baseLabel = this.portalContext.roleLabel || "";
    if (this.canSwitchWorkspace && this.activeWorkspace) {
      baseLabel =
        this.activeWorkspace === WORKSPACE_RESPONSIBLE
          ? "Responsible"
          : "Teacher";
    }
    if (this.portalContext.academicGrade) {
      return `${baseLabel} · ${this.portalContext.academicGrade}`;
    }
    return baseLabel;
  }

  get photoUrl() {
    return this.userRecord?.fields?.SmallPhotoUrl?.value || "";
  }

  get hasCustomPhoto() {
    return Boolean(this.userRecord?.fields?.IsProfilePhotoActive?.value);
  }

  redirectNonTeacherFromRootIfNeeded() {
    if (
      this.hasRedirectedHome ||
      !this.isRoleResolved ||
      this.showWorkspaceSelector ||
      this.portalRole === "teacher"
    ) {
      return;
    }

    if (
      this.currentPageName === "Home" &&
      this.homePageName &&
      this.homePageName !== "Home"
    ) {
      this.hasRedirectedHome = true;
      this.navigateToPage(this.homePageName);
    }
  }

  getWorkspaceStorageKey() {
    const uid = this.portalContext?.userId || this.userId;
    return uid ? `pfe_active_workspace_${uid}` : "";
  }

  initializeWorkspaceFromContext(ctx) {
    if (!ctx?.isRoleResolved) {
      this.activeWorkspace = "";
      return;
    }
    if (ctx.canSwitchWorkspace) {
      const saved = this.readSavedWorkspace();
      this.activeWorkspace =
        saved === WORKSPACE_TEACHER || saved === WORKSPACE_RESPONSIBLE
          ? saved
          : "";
      return;
    }
    this.activeWorkspace =
      ctx.hasTeacherRecord && !ctx.isStudent ? WORKSPACE_TEACHER : "";
  }

  readSavedWorkspace() {
    try {
      const key = this.getWorkspaceStorageKey();
      if (key && typeof window !== "undefined" && window.sessionStorage) {
        return window.sessionStorage.getItem(key) || "";
      }
    } catch {
      // Ignore storage access errors in restricted browsers
    }
    return "";
  }

  saveWorkspacePreference(workspace) {
    try {
      const key = this.getWorkspaceStorageKey();
      if (key && typeof window !== "undefined" && window.sessionStorage) {
        window.sessionStorage.setItem(key, workspace);
      }
    } catch {
      // Ignore storage access errors
    }
  }

  clearWorkspacePreference() {
    try {
      const key = this.getWorkspaceStorageKey();
      if (key && typeof window !== "undefined") {
        if (window.sessionStorage) {
          window.sessionStorage.removeItem(key);
        }
        if (window.localStorage) {
          window.localStorage.removeItem(key);
        }
      }
    } catch {
      // Ignore storage access errors
    }
  }

  handleSelectTeacherWorkspace() {
    this.applyWorkspaceSelection(WORKSPACE_TEACHER);
  }

  handleSelectResponsibleWorkspace() {
    this.applyWorkspaceSelection(WORKSPACE_RESPONSIBLE);
  }

  async handleSwitchWorkspace(event) {
    if (!this.canSwitchWorkspace) {
      return;
    }
    const target = event.detail?.targetWorkspace;
    if (target !== WORKSPACE_TEACHER && target !== WORKSPACE_RESPONSIBLE) {
      return;
    }
    if (target === this.activeWorkspace) {
      return;
    }
    if (this.hasOpenUnsavedForm()) {
      const confirmed = await LightningConfirm.open({
        label: "Discard unsaved changes?",
        message:
          "You have an open form or unsaved changes. Switch workspace and discard unsaved changes?",
        variant: "headerless"
      });
      if (!confirmed) {
        return;
      }
    }
    this.applyWorkspaceSelection(target);
  }

  hasOpenUnsavedForm() {
    if (typeof document === "undefined") {
      return false;
    }
    // Modal content belongs to the routed child component, across the shadow boundary.
    // eslint-disable-next-line @lwc/lwc/no-document-query
    return Boolean(document.querySelector(".pg-modal-wrapper"));
  }

  applyWorkspaceSelection(workspace) {
    this.activeWorkspace = workspace;
    this.hasRedirectedHome = false;
    this.isMobileMenuOpen = false;
    this.saveWorkspacePreference(workspace);
    const targetPage =
      workspace === WORKSPACE_RESPONSIBLE ? "Responsible_Dashboard__c" : "Home";
    this.navigateToPage(targetPage);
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
        type: "comm__namedPage",
        attributes: {
          name: pageName
        }
      });
    } catch {
      this.showToast(
        "Page Unavailable",
        "The requested portal page could not be opened.",
        "warning"
      );
    }
  }

  handleLogout() {
    this.isMobileMenuOpen = false;
    this.activeWorkspace = "";
    this.clearWorkspacePreference();

    try {
      this[NavigationMixin.Navigate]({
        type: "comm__loginPage",
        attributes: {
          actionName: "logout"
        }
      });
    } catch {
      if (typeof window !== "undefined") {
        const prefix = BASE_PATH || "";
        window.location.assign(`${prefix}/secur/logout.jsp`);
      }
    }
  }

  async handleMarkNotificationRead(event) {
    const notificationId = event.detail?.id;
    if (!notificationId) {
      return;
    }
    try {
      await markAsRead({ notificationId });
      await this.refreshNotificationsState();
      publishRefresh([REFRESH_DOMAIN.NOTIFICATIONS]);
    } catch {
      this.showToast(
        "Update Failed",
        "Unable to mark notification as read.",
        "error"
      );
    }
  }

  async handleMarkAllNotificationsRead() {
    try {
      await markAllAsRead();
      await this.refreshNotificationsState();
      publishRefresh([REFRESH_DOMAIN.NOTIFICATIONS]);
    } catch {
      this.showToast(
        "Update Failed",
        "Unable to mark notifications as read.",
        "error"
      );
    }
  }

  async handleOpenNotification(event) {
    const { id, url, isRead } = event.detail || {};
    this.isMobileMenuOpen = false;
    if (id && !isRead) {
      try {
        await markAsRead({ notificationId: id });
        await this.refreshNotificationsState();
        publishRefresh([REFRESH_DOMAIN.NOTIFICATIONS]);
      } catch {
        // Navigation should still proceed even if markAsRead fails.
      }
    }
    if (url && String(url).startsWith("/plateformePfe/")) {
      try {
        this[NavigationMixin.Navigate]({
          type: "standard__webPage",
          attributes: { url }
        });
      } catch {
        this.navigateToPage("Notifications__c");
      }
      return;
    }
    this.navigateToPage("Notifications__c");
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
