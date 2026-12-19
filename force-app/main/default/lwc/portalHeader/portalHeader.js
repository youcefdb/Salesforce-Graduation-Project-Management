import { LightningElement, api } from "lwc";
import PORTAL_LOGO from "@salesforce/resourceUrl/portalLogo";

export default class PortalHeader extends LightningElement {
  @api platformName = "The Missing Piece";
  @api userName = "";
  @api roleLabel = "";
  @api photoUrl = "";
  @api hasCustomPhoto = false;
  @api isMobileMenuOpen = false;
  @api homePageName = "";
  @api profilePageName = "";
  @api showPortalActions = false;
  @api canSwitchWorkspace = false;
  @api activeWorkspace = "";
  @api unreadNotificationCount = 0;
  @api recentNotifications = [];
  @api isNotificationsLoading = false;
  @api hasNotificationsError = false;

  logoUrl = PORTAL_LOGO;
  isAccountMenuOpen = false;
  isNotificationsOpen = false;

  get showWorkspaceSwitcher() {
    return Boolean(
      this.showPortalActions &&
      this.canSwitchWorkspace &&
      (this.activeWorkspace === "TEACHER" ||
        this.activeWorkspace === "RESPONSIBLE")
    );
  }

  get currentWorkspaceLabel() {
    return this.activeWorkspace === "RESPONSIBLE" ? "Responsible" : "Teacher";
  }

  get switchActionLabel() {
    return this.activeWorkspace === "RESPONSIBLE"
      ? "Switch to Teacher"
      : "Switch to Responsible";
  }

  get switchTargetWorkspace() {
    return this.activeWorkspace === "RESPONSIBLE" ? "TEACHER" : "RESPONSIBLE";
  }

  get switchActionIcon() {
    return this.activeWorkspace === "RESPONSIBLE"
      ? "utility:user"
      : "utility:approval";
  }

  get displayName() {
    return this.userName || "Portal User";
  }

  get showUserPhoto() {
    return Boolean(this.photoUrl && this.hasCustomPhoto);
  }

  get hasUnreadNotifications() {
    return Number(this.unreadNotificationCount) > 0;
  }

  get unreadBadgeLabel() {
    const count = Number(this.unreadNotificationCount) || 0;
    return count > 99 ? "99+" : String(count);
  }

  get notificationsAriaLabel() {
    const count = Number(this.unreadNotificationCount) || 0;
    return count > 0 ? `Notifications (${count} unread)` : "Notifications";
  }

  get unreadSummaryLabel() {
    const count = Number(this.unreadNotificationCount) || 0;
    if (count === 0) {
      return "All caught up";
    }
    if (count === 1) {
      return "1 unread";
    }
    return `${count > 99 ? "99+" : count} unread`;
  }

  get displayNotifications() {
    const list = Array.isArray(this.recentNotifications)
      ? this.recentNotifications
      : [];
    return list.map((n) => {
      const hasTargetLink = Boolean(
        n.linkedRecordId &&
        String(n.linkedRecordId).startsWith("/plateformePfe/")
      );
      return {
        ...n,
        hasTargetLink,
        itemClass: n.isRead
          ? "ph-notif-item"
          : "ph-notif-item ph-notif-item-unread"
      };
    });
  }

  get hasRecentNotifications() {
    return this.displayNotifications.length > 0;
  }

  get showNotificationsLoader() {
    return (
      this.isNotificationsLoading &&
      !this.hasRecentNotifications &&
      !this.hasNotificationsError
    );
  }

  get initials() {
    const name = this.displayName;
    const parts = name.trim().split(/\s+/);
    if (parts.length === 1) {
      return parts[0].charAt(0).toUpperCase();
    }
    return (
      parts[0].charAt(0) + parts[parts.length - 1].charAt(0)
    ).toUpperCase();
  }

  handleToggleMenu() {
    this.dispatchEvent(new CustomEvent("togglemenu"));
  }

  handleLogoClick() {
    if (this.homePageName) {
      this.dispatchNavigate(this.homePageName);
    }
  }

  handleNotificationsClick() {
    if (!this.showPortalActions) {
      return;
    }
    this.isAccountMenuOpen = false;
    this.isNotificationsOpen = !this.isNotificationsOpen;
  }

  handleCloseNotifications() {
    this.isNotificationsOpen = false;
  }

  handleViewAllNotifications() {
    this.isNotificationsOpen = false;
    if (this.showPortalActions) {
      this.dispatchNavigate("Notifications__c");
    }
  }

  handleNotificationItemClick(event) {
    const id = event.currentTarget.dataset.id;
    const url = event.currentTarget.dataset.url || "";
    const isRead = event.currentTarget.dataset.read === "true";
    if (!id) {
      return;
    }
    this.isNotificationsOpen = false;
    this.dispatchEvent(
      new CustomEvent("opennotification", {
        detail: { id, url, isRead }
      })
    );
  }

  handleMarkOneRead(event) {
    event.stopPropagation();
    const id = event.currentTarget.dataset.id;
    if (!id) {
      return;
    }
    this.dispatchEvent(
      new CustomEvent("marknotificationread", {
        detail: { id }
      })
    );
  }

  handleMarkAllRead() {
    this.dispatchEvent(new CustomEvent("markallnotificationsread"));
  }

  handleHeaderKeyDown(event) {
    if (event.key === "Escape") {
      this.isNotificationsOpen = false;
      this.isAccountMenuOpen = false;
    }
  }

  handleProfileClick() {
    this.isNotificationsOpen = false;
    if (this.showWorkspaceSwitcher) {
      this.isAccountMenuOpen = !this.isAccountMenuOpen;
      return;
    }
    if (this.profilePageName) {
      this.dispatchNavigate(this.profilePageName);
    }
  }

  handleMenuProfileClick() {
    this.isAccountMenuOpen = false;
    if (this.profilePageName) {
      this.dispatchNavigate(this.profilePageName);
    }
  }

  handleSwitchWorkspaceClick() {
    this.isAccountMenuOpen = false;
    this.dispatchEvent(
      new CustomEvent("switchworkspace", {
        detail: { targetWorkspace: this.switchTargetWorkspace }
      })
    );
  }

  handleCloseAccountMenu() {
    this.isAccountMenuOpen = false;
  }

  handleLogoutClick() {
    this.isAccountMenuOpen = false;
    this.dispatchEvent(new CustomEvent("logout"));
  }

  dispatchNavigate(pageName) {
    this.dispatchEvent(
      new CustomEvent("navigate", {
        detail: { pageName }
      })
    );
  }
}
