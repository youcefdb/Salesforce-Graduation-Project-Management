import { createElement } from '@lwc/engine-dom';
import PortalHeader from 'c/portalHeader';

describe('c-portal-header', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('renders platform name, logo, user name, and initials fallback', () => {
        const element = createElement('c-portal-header', {
            is: PortalHeader
        });
        element.platformName = 'PFE Platform';
        element.userName = 'Karim Benali';
        element.roleLabel = 'Teacher · Professeur';
        element.hasCustomPhoto = false;
        document.body.appendChild(element);

        expect(element.shadowRoot.querySelector('.ph-platform-name').textContent).toBe('PFE Platform');
        expect(element.shadowRoot.querySelector('.ph-logo')).not.toBeNull();
        expect(element.shadowRoot.querySelector('.ph-user-name').textContent).toBe('Karim Benali');
        expect(element.shadowRoot.querySelector('.ph-avatar-initials').textContent).toBe('KB');
    });

    it('dispatches togglemenu when mobile menu button is clicked', () => {
        const element = createElement('c-portal-header', {
            is: PortalHeader
        });
        document.body.appendChild(element);

        const toggleHandler = jest.fn();
        element.addEventListener('togglemenu', toggleHandler);

        element.shadowRoot.querySelector('.ph-menu-toggle').click();
        expect(toggleHandler).toHaveBeenCalledTimes(1);
    });
});
