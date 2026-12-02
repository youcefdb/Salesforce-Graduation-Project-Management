import { createElement } from '@lwc/engine-dom';
import PortalSidebar from 'c/portalSidebar';
import { getNavigationItems } from 'c/portalNavigationConfig';

describe('c-portal-sidebar', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('renders all 5 teacher navigation items in order and highlights the active item', () => {
        const element = createElement('c-portal-sidebar', {
            is: PortalSidebar
        });
        element.navigationItems = getNavigationItems('teacher');
        element.activeNavId = 'my-profile';
        document.body.appendChild(element);

        const labels = Array.from(element.shadowRoot.querySelectorAll('.ps-nav-label')).map((el) =>
            el.textContent.trim()
        );
        expect(labels).toEqual([
            'Dashboard',
            'My Supervised Projects',
            'My PFE Subjects',
            'Notifications',
            'My Profile'
        ]);

        const activeItems = element.shadowRoot.querySelectorAll('.ps-nav-item-active');
        expect(activeItems.length).toBe(1);
        expect(activeItems[0].dataset.id).toBe('my-profile');
    });

    it('dispatches navigate and logout events', () => {
        const element = createElement('c-portal-sidebar', {
            is: PortalSidebar
        });
        element.navigationItems = getNavigationItems('teacher');
        document.body.appendChild(element);

        const navHandler = jest.fn();
        const logoutHandler = jest.fn();
        element.addEventListener('navigate', navHandler);
        element.addEventListener('logout', logoutHandler);

        const firstNav = element.shadowRoot.querySelector('.ps-nav-item');
        firstNav.click();
        expect(navHandler).toHaveBeenCalledTimes(1);
        expect(navHandler.mock.calls[0][0].detail.pageName).toBe('Home');

        const logoutBtn = element.shadowRoot.querySelector('.ps-logout-btn');
        logoutBtn.click();
        expect(logoutHandler).toHaveBeenCalledTimes(1);
    });
});
