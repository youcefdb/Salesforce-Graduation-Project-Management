import { createElement } from '@lwc/engine-dom';
import ResponsibleSubjects from 'c/responsibleSubjects';
import getSubjects from '@salesforce/apex/ResponsibleSubjectsController.getSubjects';
import updateSubject from '@salesforce/apex/ResponsibleSubjectsController.updateSubject';

jest.mock('c/profileDesignTokens', () => [], { virtual: true });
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
    archivedCount: 0,
    teachers: [{ id: 't1', name: 'Dr. Alice' }],
    subjects: [
        {
            id: 's-student',
            title: 'Confirmed Student Subject',
            description: 'Proposed by a student and approved.',
            objectives: 'Research goal',
            technologies: 'Python',
            specialty: 'AI',
            status: 'Réservé',
            proposalType: 'Étudiant',
            proposalDate: '2026-12-01',
            teacherId: 't1',
            teacherName: 'Dr. Alice',
            proposingStudentId: 'stu1',
            proposingStudentName: 'Sara Boudiaf',
            isArchived: false,
            isStudentOriginated: true,
            // Intentionally true to confirm LWC defense-in-depth hides Edit
            canEdit: true,
            canArchive: false,
            canRestore: false,
            canDelete: false
        },
        {
            id: 's-teacher',
            title: 'Teacher Subject',
            description: 'Proposed by a teacher.',
            objectives: 'Build app',
            technologies: 'Apex, LWC',
            specialty: 'GL',
            status: 'Disponible',
            proposalType: 'Enseignant',
            proposalDate: '2026-12-02',
            teacherId: 't1',
            teacherName: 'Dr. Alice',
            proposingStudentId: null,
            proposingStudentName: null,
            isArchived: false,
            isStudentOriginated: false,
            canEdit: true,
            canArchive: true,
            canRestore: false,
            canDelete: true
        }
    ]
};

async function flushPromises() {
    await Promise.resolve();
    await Promise.resolve();
}

describe('c-responsible-subjects', () => {
    beforeEach(() => {
        jest.clearAllMocks();
        getSubjects.mockResolvedValue(MOCK_PAGE);
        updateSubject.mockResolvedValue({});
    });

    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('hides Edit and preserves View Details for confirmed student-originated subjects while keeping Edit for teacher subjects', async () => {
        const element = createElement('c-responsible-subjects', {
            is: ResponsibleSubjects
        });
        document.body.appendChild(element);
        await flushPromises();

        const editButtons = [...element.shadowRoot.querySelectorAll('button')].filter(
            (btn) => btn.textContent.trim() === 'Edit'
        );
        expect(editButtons).toHaveLength(1);
        expect(editButtons[0].dataset.id).toBe('s-teacher');

        const viewDetailsButtons = [...element.shadowRoot.querySelectorAll('button')].filter(
            (btn) => btn.textContent.trim() === 'View Details'
        );
        expect(viewDetailsButtons).toHaveLength(2);

        const studentDetailsBtn = viewDetailsButtons.find(
            (btn) => btn.dataset.id === 's-student'
        );
        expect(studentDetailsBtn).toBeTruthy();
        studentDetailsBtn.click();
        await flushPromises();

        const detailsTitle = element.shadowRoot.querySelector('.rs-modal-title');
        expect(detailsTitle).not.toBeNull();
        expect(detailsTitle.textContent).toBe('Confirmed Student Subject');
    });

    it('opens the Edit modal for teacher-originated subjects', async () => {
        const element = createElement('c-responsible-subjects', {
            is: ResponsibleSubjects
        });
        document.body.appendChild(element);
        await flushPromises();

        const teacherEditBtn = [...element.shadowRoot.querySelectorAll('button')].find(
            (btn) => btn.textContent.trim() === 'Edit' && btn.dataset.id === 's-teacher'
        );
        expect(teacherEditBtn).toBeTruthy();
        teacherEditBtn.click();
        await flushPromises();

        const editTitle = element.shadowRoot.querySelector('.rs-modal-title');
        expect(editTitle).not.toBeNull();
        expect(editTitle.textContent).toBe('Edit PFE Subject');

        const titleInput = element.shadowRoot.querySelector('[data-field="title"]');
        expect(titleInput.value).toBe('Teacher Subject');
        expect(updateSubject).not.toHaveBeenCalled();
    });
});
