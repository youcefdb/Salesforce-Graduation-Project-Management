import { createElement } from '@lwc/engine-dom';
import PortalNotifications from 'c/portalNotifications';

describe('c-portal-notifications', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('renders page header, 3 summary placeholders, filter tabs, and empty state', () => {
        const element = createElement('c-portal-notifications', {
            is: PortalNotifications
        });
        document.body.appendChild(element);

        expect(element.shadowRoot.querySelector('.mp-page-title').textContent).toBe(
            'Notifications'
        );
        expect(element.shadowRoot.querySelectorAll('.pg-stat-card').length).toBe(3);
        expect(element.shadowRoot.querySelectorAll('.nf-tab').length).toBe(3);
        expect(element.shadowRoot.querySelector('#notification-search')).not.toBeNull();
        expect(element.shadowRoot.querySelector('.pg-empty-state')).not.toBeNull();
    });
});
