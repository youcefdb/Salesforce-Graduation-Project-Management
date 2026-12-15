import { LightningElement, api, track } from "lwc";

export default class PortalSidebar extends LightningElement {
  @api navigationItems = [];
  @api activeNavId = "";
  @api isMobileOpen = false;
  @api sectionLabel = "Teacher Portal";

  @track expandedGroups = {};

  get sidebarClass() {
    return this.isMobileOpen ? "ps-sidebar ps-sidebar-open" : "ps-sidebar";
  }

  get computedItems() {
    return (this.navigationItems || []).map((item) => {
      const hasChildren =
        Array.isArray(item.children) && item.children.length > 0;
      if (hasChildren) {
        const children = item.children.map((child) => {
          const isActive = child.id === this.activeNavId;
          return {
            ...child,
            isActive,
            itemClass: isActive
              ? "ps-subnav-item ps-nav-item-active"
              : "ps-subnav-item",
            iconClass: isActive
              ? "ps-nav-icon ps-nav-icon-active"
              : "ps-nav-icon",
            ariaCurrent: isActive ? "page" : "false"
          };
        });
        const hasActiveChild = children.some((child) => child.isActive);
        const explicitState = this.expandedGroups[item.id];
        const isExpanded = hasActiveChild ? true : Boolean(explicitState);
        return {
          ...item,
          hasChildren: true,
          hasActiveChild,
          isExpanded,
          submenuId: `submenu-${item.id}`,
          chevronIcon: isExpanded
            ? "utility:chevrondown"
            : "utility:chevronright",
          itemClass: hasActiveChild
            ? "ps-nav-item ps-nav-group-active"
            : "ps-nav-item",
          iconClass: hasActiveChild
            ? "ps-nav-icon ps-nav-icon-active"
            : "ps-nav-icon",
          children
        };
      }

      const isActive = item.id === this.activeNavId;
      return {
        ...item,
        hasChildren: false,
        isActive,
        itemClass: isActive ? "ps-nav-item ps-nav-item-active" : "ps-nav-item",
        iconClass: isActive ? "ps-nav-icon ps-nav-icon-active" : "ps-nav-icon",
        ariaCurrent: isActive ? "page" : "false"
      };
    });
  }

  handleGroupToggle(event) {
    const groupId = event.currentTarget.dataset.id;
    const currentItem = this.computedItems.find((item) => item.id === groupId);
    const nextExpanded = !(currentItem && currentItem.isExpanded);
    this.expandedGroups = {
      ...this.expandedGroups,
      [groupId]: nextExpanded
    };
  }

  handleNavClick(event) {
    const pageName = event.currentTarget.dataset.page;
    const navId = event.currentTarget.dataset.id;

    this.dispatchEvent(
      new CustomEvent("navigate", {
        detail: { pageName, navId }
      })
    );
  }

  handleLogoutClick() {
    this.dispatchEvent(new CustomEvent("logout"));
  }

  handleCloseDrawer() {
    this.dispatchEvent(new CustomEvent("closedrawer"));
  }
}
