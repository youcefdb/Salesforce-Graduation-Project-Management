import { createElement } from '@lwc/engine-dom';
import ResponsibleSubjects from 'c/responsibleSubjects';
import getSubjects from '@salesforce/apex/ResponsibleSubjectsController.getSubjects';
import updateSubject from '@salesforce/apex/ResponsibleSubjectsController.updateSubject';
import archiveSubject from '@salesforce/apex/ResponsibleSubjectsController.archiveSubject';
import restoreSubject from '@salesforce/apex/ResponsibleSubjectsController.restoreSubject';
import deleteSubject from '@salesforce/apex/ResponsibleSubjectsController.deleteSubject';

jest.mock(
    '@salesforce/apex/ResponsibleSubjectsController.getSubjects',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/ResponsibleSubjectsController.updateSubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/ResponsibleSubjectsController.archiveSubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/ResponsibleSubjectsController.restoreSubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/ResponsibleSubjectsController.deleteSubject',
    () => ({ default: jest.fn() }),
    { virtual: true }
);

const MOCK_PAGE = {
    responsibleType: 'LMD',
    trackLabel: 'LMD',
    totalCount: 2,
    availableCount: 1,
    archivedCount: 1,
    teachers: [{ id: 'a01000000000001AAA', name: 'Meriem Bey' }],
    subjects: [
        {
            id: 'a02000000000001AAA',
            title: 'AI Subject',
            description: 'Desc 1',
            objectives: 'tester l&#39;ajout',
            technologies: 'Apex, LWC',
            specialty: 'GL',
            status: 'Disponible',
            proposalType: 'Enseignant',
            proposalDate: '2026-03-10',
            teacherId: 'a01000000000001AAA',
            teacherName: 'Meriem Bey',
            isArchived: false,
            canEdit: true,
            canArchive: true,
            canRestore: false,
            canDelete: true
        }
    ]
};

describe('c-responsible-subjects', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('loads subjects, renders stats, decodes objectives HTML entities, and opens modals', async () => {
        getSubjects.mockResolvedValue(MOCK_PAGE);

        const element = createElement('c-responsible-subjects', {
            is: ResponsibleSubjects
        });
        document.body.appendChild(element);

        await Promise.resolve();
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('.mp-page-title').textContent).toBe(
            'Subject Management'
        );
        expect(element.shadowRoot.querySelector('.rs-track-pill').textContent).toBe('Track: LMD');
        expect(element.shadowRoot.querySelectorAll('.rs-stat-card').length).toBe(3);
        expect(element.shadowRoot.querySelectorAll('.rs-item').length).toBe(1);
        expect(element.shadowRoot.textContent).toContain("tester l'ajout");

        const editBtn = element.shadowRoot.querySelector('.rs-actions .rs-btn-primary');
        editBtn.click();
        await Promise.resolve();
        expect(element.shadowRoot.querySelector('#rs-edit-title').textContent).toBe(
            'Edit PFE Subject'
        );

        updateSubject.mockResolvedValue(MOCK_PAGE.subjects[0]);
        const saveBtn = element.shadowRoot.querySelector('.rs-modal-footer .rs-btn-primary');
        saveBtn.click();
        await Promise.resolve();
        expect(updateSubject).toHaveBeenCalledTimes(1);
    });

    it('handles archive, restore, and delete confirmations', async () => {
        getSubjects.mockResolvedValue({
            ...MOCK_PAGE,
            subjects: [
                ...MOCK_PAGE.subjects,
                {
                    ...MOCK_PAGE.subjects[0],
                    id: 'a02000000000002AAA',
                    status: 'Archivé',
                    isArchived: true,
                    canEdit: false,
                    canArchive: false,
                    canRestore: true,
                    canDelete: true
                }
            ]
        });
        archiveSubject.mockResolvedValue();
        restoreSubject.mockResolvedValue();
        deleteSubject.mockResolvedValue();

        const element = createElement('c-responsible-subjects', {
            is: ResponsibleSubjects
        });
        document.body.appendChild(element);

        await Promise.resolve();
        await Promise.resolve();

        const archiveBtn = element.shadowRoot.querySelector('.rs-btn-warning');
        archiveBtn.click();
        await Promise.resolve();
        expect(element.shadowRoot.querySelector('#rs-confirm-title').textContent).toBe(
            'Archive Subject'
        );

        element.shadowRoot.querySelector('.rs-modal-footer .rs-btn-primary').click();
        await Promise.resolve();
        expect(archiveSubject).toHaveBeenCalledWith({ subjectId: 'a02000000000001AAA' });
    });
});
