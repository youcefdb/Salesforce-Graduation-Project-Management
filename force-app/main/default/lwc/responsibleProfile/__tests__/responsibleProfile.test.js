import { createElement } from '@lwc/engine-dom';
import ResponsibleProfile from 'c/responsibleProfile';
import getResponsibleProfile from '@salesforce/apex/ResponsibleProfileController.getResponsibleProfile';

const MOCK_FULL_PROFILE = {
    userId: '005000000000001AAA',
    firstName: 'Meriem',
    lastName: 'Bey',
    fullName: 'Meriem Bey',
    email: 'meriem.bey@university.edu',
    phone: '+213555010101',
    photoUrl: 'https://example.com/photo.jpg',
    hasCustomPhoto: true,
    userRole: 'Responsible',
    isResponsible: true,
    hasMultipleResponsibleRecords: false,
    academicYear: '2025-2026',
    hasTeacherRecord: true,
    hasMultipleTeacherRecords: false,
    grade: 'MCA',
    recruitmentDate: '2020-09-15',
    departments: ['Computer Science', 'Mathematics'],
    hasDepartments: true,
    warnings: []
};

const MOCK_MISSING_DATA_PROFILE = {
    userId: '005000000000002AAA',
    firstName: 'Ali',
    lastName: 'Ben',
    fullName: 'Ali Ben',
    email: 'ali.ben@university.edu',
    phone: null,
    photoUrl: '',
    hasCustomPhoto: false,
    userRole: null,
    isResponsible: false,
    hasMultipleResponsibleRecords: false,
    academicYear: null,
    hasTeacherRecord: false,
    hasMultipleTeacherRecords: false,
    grade: null,
    recruitmentDate: null,
    departments: [],
    hasDepartments: false,
    warnings: [
        'No Responsible record is linked to your user account. Please contact the administration.'
    ]
};

jest.mock(
    '@salesforce/apex/ResponsibleProfileController.getResponsibleProfile',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return {
            default: createApexTestWireAdapter(jest.fn())
        };
    },
    { virtual: true }
);

describe('c-responsible-profile', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('renders full Responsible profile data including multiple departments', async () => {
        const element = createElement('c-responsible-profile', {
            is: ResponsibleProfile
        });
        document.body.appendChild(element);

        getResponsibleProfile.emit(MOCK_FULL_PROFILE);
        await Promise.resolve();

        const title = element.shadowRoot.querySelector('.mp-page-title');
        expect(title.textContent).toBe('My Profile');

        const overviewName = element.shadowRoot.querySelector('.mp-overview-name');
        expect(overviewName.textContent).toBe('Meriem Bey');

        const badges = Array.from(element.shadowRoot.querySelectorAll('.mp-badge')).map((b) =>
            b.textContent.trim()
        );
        expect(badges).toContain('Responsible');
        expect(badges).toContain('MCA');
        expect(badges).toContain('Computer Science');
        expect(badges).toContain('Mathematics');
    });

    it('renders neutral placeholders and warning banner when optional records are missing', async () => {
        const element = createElement('c-responsible-profile', {
            is: ResponsibleProfile
        });
        document.body.appendChild(element);

        getResponsibleProfile.emit(MOCK_MISSING_DATA_PROFILE);
        await Promise.resolve();

        const warnings = element.shadowRoot.querySelectorAll('.mp-warning-text');
        expect(warnings.length).toBe(1);

        const mutedValues = Array.from(
            element.shadowRoot.querySelectorAll('.mp-info-value-muted')
        ).map((el) => el.textContent.trim());
        expect(mutedValues.length).toBeGreaterThan(0);
        expect(mutedValues[0]).toBe('Not provided');
    });

    it('renders friendly error state when Apex wire returns an error', async () => {
        const element = createElement('c-responsible-profile', {
            is: ResponsibleProfile
        });
        document.body.appendChild(element);

        getResponsibleProfile.error({ body: { message: 'Access denied' } });
        await Promise.resolve();

        const errorMsg = element.shadowRoot.querySelector('.mp-error-message');
        expect(errorMsg).not.toBeNull();
        expect(errorMsg.textContent).toBe('Access denied');
    });
});
