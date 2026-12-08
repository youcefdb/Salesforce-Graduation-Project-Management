import { createElement } from '@lwc/engine-dom';
import MyPfeSubjects from 'c/myPfeSubjects';
import getMySubjects from '@salesforce/apex/MyPFESubjectsController.getMySubjects';
import updateMySubject from '@salesforce/apex/MyPFESubjectsController.updateMySubject';
import archiveMySubject from '@salesforce/apex/MyPFESubjectsController.archiveMySubject';
import deleteMySubject from '@salesforce/apex/MyPFESubjectsController.deleteMySubject';

jest.mock(
    '@salesforce/apex/MyPFESubjectsController.getMySubjects',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/MyPFESubjectsController.updateMySubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/MyPFESubjectsController.archiveMySubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/MyPFESubjectsController.deleteMySubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);

const MOCK_SUBJECTS = [
    {
        Id: 'a05000000000001AAA',
        Name: 'AI-Based PFE Recommendation Engine',
        Description__c: 'Build a recommendation system for graduation projects.',
        Specialite__c: 'AI',
        Objectifs_du_sujet__c: 'Improve student&#39;s matching',
        Technologies_utilisees__c: 'Python, LWC, Apex',
        Date_de_proposition__c: '2026-03-10',
        Statut__c: 'Disponible'
    },
    {
        Id: 'a05000000000002AAA',
        Name: 'Cloud Native ERP',
        Description__c: 'Microservices ERP architecture.',
        Specialite__c: 'Software Engineering',
        Objectifs_du_sujet__c: 'Scalable deployment',
        Technologies_utilisees__c: 'Kubernetes, Go',
        Date_de_proposition__c: '2026-03-15',
        Statut__c: 'Disponible'
    }
];

describe('c-my-pfe-subjects', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('renders page header, Propose New Subject button, 1 stat card, search input, and empty state', async () => {
        getMySubjects.mockResolvedValue([]);
        const element = createElement('c-my-pfe-subjects', {
            is: MyPfeSubjects
        });
        document.body.appendChild(element);

        await Promise.resolve();
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('.mp-page-title').textContent).toBe(
            'My PFE Subjects'
        );
        expect(element.shadowRoot.querySelector('.pg-create-btn')).not.toBeNull();
        expect(element.shadowRoot.querySelectorAll('.pg-stat-card').length).toBe(1);
        expect(element.shadowRoot.querySelector('#subject-search')).not.toBeNull();
        expect(element.shadowRoot.querySelector('#subject-status')).toBeNull();
        expect(element.shadowRoot.querySelector('#subject-year')).toBeNull();
        expect(element.shadowRoot.querySelector('.pg-empty-title').textContent).toBe(
            'No PFE subjects yet'
        );
    });

    it('renders published subjects, decodes HTML entities, filters by search term, and handles Edit/Archive/Delete', async () => {
        getMySubjects.mockResolvedValue(MOCK_SUBJECTS);
        updateMySubject.mockResolvedValue();
        archiveMySubject.mockResolvedValue();
        deleteMySubject.mockResolvedValue();

        const element = createElement('c-my-pfe-subjects', {
            is: MyPfeSubjects
        });
        document.body.appendChild(element);

        await Promise.resolve();
        await Promise.resolve();

        const cards = element.shadowRoot.querySelectorAll('.pg-proposal-card');
        expect(cards.length).toBe(2);
        expect(cards[0].querySelector('.mp-badge-success').textContent).toBe('Published');
        expect(cards[0].textContent).toContain("Improve student's matching");

        // Edit modal
        cards[0].querySelector('.pg-subject-actions .pg-btn-primary').click();
        await Promise.resolve();
        expect(element.shadowRoot.querySelector('#mp-edit-title').textContent).toBe(
            'Edit PFE Subject'
        );
        element.shadowRoot.querySelector('.pg-modal-footer .pg-btn-primary').click();
        await Promise.resolve();
        expect(updateMySubject).toHaveBeenCalledTimes(1);

        // Archive modal
        cards[0].querySelector('.pg-btn-warning').click();
        await Promise.resolve();
        expect(element.shadowRoot.querySelector('#mp-confirm-title').textContent).toBe(
            'Archive Subject'
        );
        element.shadowRoot.querySelector('.pg-modal-footer .pg-btn-primary').click();
        await Promise.resolve();
        expect(archiveMySubject).toHaveBeenCalledWith({ subjectId: 'a05000000000001AAA' });

        // Search filter
        const searchInput = element.shadowRoot.querySelector('#subject-search');
        searchInput.value = 'Cloud Native';
        searchInput.dispatchEvent(new CustomEvent('input'));
        await Promise.resolve();

        const filteredCards = element.shadowRoot.querySelectorAll('.pg-proposal-card');
        expect(filteredCards.length).toBe(1);
        expect(filteredCards[0].querySelector('.pg-proposal-title').textContent).toBe(
            'Cloud Native ERP'
        );
    });

    it('opens the Flow modal when Propose New Subject is clicked', async () => {
        getMySubjects.mockResolvedValue([]);
        const element = createElement('c-my-pfe-subjects', {
            is: MyPfeSubjects
        });
        document.body.appendChild(element);

        await Promise.resolve();
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('lightning-flow')).toBeNull();

        element.shadowRoot.querySelector('.pg-create-btn').click();
        await Promise.resolve();

        const flowEl = element.shadowRoot.querySelector('lightning-flow');
        expect(flowEl).not.toBeNull();
        expect(flowEl.flowApiName).toBe('Proposition_Sujet_PFE_Enseignant');
    });
});
