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

  logoUrl = PORTAL_LOGO;
  isAccountMenuOpen = false;

  get normalizedUnreadCount() {
    const val = Number(this.unreadNotificationCount);
    return Number.isFinite(val) && val > 0 ? Math.floor(val) : 0;
  }

  get hasUnreadNotifications() {
    return this.normalizedUnreadCount > 0;
  }

  get unreadBadgeText() {
    const count = this.normalizedUnreadCount;
    return count > 99 ? "99+" : String(count);
  }

  get notificationsAriaLabel() {
    const count = this.normalizedUnreadCount;
    if (count === 0) {
      return "Notifications";
    }
    if (count === 1) {
      return "1 unread notification";
    }
    if (count > 99) {
      return "More than 99 unread notifications";
    }
    return `${count} unread notifications`;
  }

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
    if (this.showPortalActions) {
      this.dispatchNavigate("Notifications__c");
    }
  }

  handleProfileClick() {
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