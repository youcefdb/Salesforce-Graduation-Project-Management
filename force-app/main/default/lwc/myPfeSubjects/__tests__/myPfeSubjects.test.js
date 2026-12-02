import { createElement } from '@lwc/engine-dom';
import MyPfeSubjects from 'c/myPfeSubjects';

describe('c-my-pfe-subjects', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('renders page header, Create New Subject button, 4 stat placeholders, filters, and empty state', () => {
        const element = createElement('c-my-pfe-subjects', {
            is: MyPfeSubjects
        });
        document.body.appendChild(element);

        expect(element.shadowRoot.querySelector('.mp-page-title').textContent).toBe(
            'My PFE Subjects'
        );
        expect(element.shadowRoot.querySelector('.pg-create-btn')).not.toBeNull();
        expect(element.shadowRoot.querySelectorAll('.pg-stat-card').length).toBe(4);
        expect(element.shadowRoot.querySelector('#subject-search')).not.toBeNull();
        expect(element.shadowRoot.querySelector('#subject-status')).not.toBeNull();
        expect(element.shadowRoot.querySelector('#subject-year')).not.toBeNull();
        expect(element.shadowRoot.querySelector('.pg-empty-state')).not.toBeNull();
    });

    it('opens the Flow modal when Create New Subject is clicked', async () => {
        const element = createElement('c-my-pfe-subjects', {
            is: MyPfeSubjects
        });
        document.body.appendChild(element);

        expect(element.shadowRoot.querySelector('lightning-flow')).toBeNull();

        element.shadowRoot.querySelector('.pg-create-btn').click();
        await Promise.resolve();

        const flowEl = element.shadowRoot.querySelector('lightning-flow');
        expect(flowEl).not.toBeNull();
        expect(flowEl.flowApiName).toBe('Proposition_Sujet_PFE_Enseignant');
    });
});
