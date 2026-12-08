import { createElement } from '@lwc/engine-dom';
import TeacherArchives from 'c/teacherArchives';
import getArchivedSubjects from '@salesforce/apex/MyPFESubjectsController.getArchivedSubjects';
import unarchiveMySubject from '@salesforce/apex/MyPFESubjectsController.unarchiveMySubject';

jest.mock(
    '@salesforce/apex/MyPFESubjectsController.getArchivedSubjects',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/MyPFESubjectsController.unarchiveMySubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);

describe('c-teacher-archives', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('renders My Archives empty state when no archived subjects exist', async () => {
        getArchivedSubjects.mockResolvedValue([]);
        const element = createElement('c-teacher-archives', { is: TeacherArchives });
        document.body.appendChild(element);

        await Promise.resolve();
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('.mp-page-title').textContent).toBe('My Archives');
        expect(element.shadowRoot.querySelector('.ta-empty-title').textContent).toBe(
            'No archived PFE subjects'
        );
    });

    it('renders archived subjects and calls unarchiveMySubject on Restore confirmation', async () => {
        getArchivedSubjects.mockResolvedValue([
            {
                Id: 'a02000000000001AAA',
                Name: 'Archived AI Subject',
                Description__c: 'Archived desc',
                Objectifs_du_sujet__c: 'Goal&#39;s check',
                Technologies_utilisees__c: 'Python',
                Specialite__c: 'IA',
                Date_de_proposition__c: '2026-03-10'
            }
        ]);
        unarchiveMySubject.mockResolvedValue();
        const element = createElement('c-teacher-archives', { is: TeacherArchives });
        document.body.appendChild(element);

        await Promise.resolve();
        await Promise.resolve();

        expect(element.shadowRoot.querySelectorAll('.ta-item').length).toBe(1);
        expect(element.shadowRoot.textContent).toContain("Goal's check");

        element.shadowRoot.querySelector('.ta-actions .ta-btn-primary').click();
        await Promise.resolve();

        element.shadowRoot.querySelector('.ta-modal-footer .ta-btn-primary').click();
        await Promise.resolve();

        expect(unarchiveMySubject).toHaveBeenCalledWith({ subjectId: 'a02000000000001AAA' });
    });
});
