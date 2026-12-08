import { createElement } from '@lwc/engine-dom';
import ResponsibleArchives from 'c/responsibleArchives';
import getSubjects from '@salesforce/apex/ResponsibleSubjectsController.getSubjects';
import restoreSubject from '@salesforce/apex/ResponsibleSubjectsController.restoreSubject';

jest.mock(
    '@salesforce/apex/ResponsibleSubjectsController.getSubjects',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/ResponsibleSubjectsController.restoreSubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);

describe('c-responsible-archives', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('loads personal archived subjects and restores on confirmation', async () => {
        getSubjects.mockResolvedValue({
            responsibleType: 'LMD',
            trackLabel: 'LMD',
            archivedCount: 1,
            subjects: [
                {
                    id: 'a02000000000002AAA',
                    title: 'Resp Archived Subject',
                    description: 'Desc',
                    objectives: 'Test&#39;s goal',
                    technologies: 'Apex',
                    specialty: 'GL',
                    status: 'Archivé',
                    proposalType: 'Enseignant',
                    proposalDate: '2026-03-10',
                    canRestore: true
                }
            ]
        });
        restoreSubject.mockResolvedValue();

        const element = createElement('c-responsible-archives', { is: ResponsibleArchives });
        document.body.appendChild(element);

        await Promise.resolve();
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('.mp-page-title').textContent).toBe('My Archives');
        expect(element.shadowRoot.querySelector('.ra-track-pill').textContent).toBe('Track: LMD');
        expect(element.shadowRoot.querySelectorAll('.ra-item').length).toBe(1);
        expect(element.shadowRoot.textContent).toContain("Test's goal");

        element.shadowRoot.querySelector('.ra-actions .ra-btn-primary').click();
        await Promise.resolve();

        element.shadowRoot.querySelector('.ra-modal-footer .ra-btn-primary').click();
        await Promise.resolve();

        expect(restoreSubject).toHaveBeenCalledWith({ subjectId: 'a02000000000002AAA' });
    });
});
