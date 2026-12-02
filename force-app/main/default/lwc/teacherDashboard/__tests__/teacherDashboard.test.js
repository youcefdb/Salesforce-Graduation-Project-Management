import { createElement } from '@lwc/engine-dom';
import TeacherDashboard from 'c/teacherDashboard';
import getTeacherDashboardData from '@salesforce/apex/TeacherDashboardController.getTeacherDashboardData';

const MOCK_DASHBOARD_DATA = {
    userId: '005000000000001AAA',
    teacherName: 'Yacine Mansouri',
    academicGrade: 'MCA',
    photoUrl: 'https://example.com/photo.jpg',
    hasCustomPhoto: true,
    hasTeacherRecord: true,
    supervisedProjectsCount: 4,
    proposedSubjectsCount: 3,
    activeProjectsCount: 2,
    unreadNotificationsCount: 1,
    recentProjects: [
        {
            id: 'a01000000000001AAA',
            projectNumber: 'PFE-0001',
            title: 'AI Anomaly Detection',
            groupName: 'Grp-0001',
            teamLeaderName: 'Sara Khelifi',
            status: 'En cours',
            startDate: '2026-02-01',
            expectedEndDate: '2026-06-15'
        }
    ],
    recentProposals: [
        {
            id: 'a02000000000001AAA',
            title: 'AI Anomaly Detection',
            description: 'Deep learning for network traffic.',
            submissionDate: '2026-01-15',
            reviewStatus: 'Acceptée',
            responsibleComment: 'Approved for 2025-2026.'
        }
    ],
    recentNotifications: [
        {
            id: 'a03000000000001AAA',
            title: 'Subject Accepted',
            message: 'Your subject has been approved.',
            notificationDate: '2026-02-10T10:30:00.000Z',
            isRead: false,
            notificationType: 'Sujet'
        }
    ],
    warnings: []
};

jest.mock(
    '@salesforce/apex/TeacherDashboardController.getTeacherDashboardData',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return {
            default: createApexTestWireAdapter(jest.fn())
        };
    },
    { virtual: true }
);

describe('c-teacher-dashboard', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('renders welcome greeting, 4 stat cards, projects, proposals, and notifications', async () => {
        const element = createElement('c-teacher-dashboard', {
            is: TeacherDashboard
        });
        document.body.appendChild(element);

        getTeacherDashboardData.emit(MOCK_DASHBOARD_DATA);
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('.td-welcome-title').textContent).toBe(
            'Welcome back, Yacine Mansouri'
        );

        const statValues = Array.from(
            element.shadowRoot.querySelectorAll('.td-stat-value')
        ).map((el) => el.textContent.trim());
        expect(statValues).toEqual(['4', '3', '2', '1']);
    });

    it('renders empty states when teacher has no projects, proposals, or notifications', async () => {
        const element = createElement('c-teacher-dashboard', {
            is: TeacherDashboard
        });
        document.body.appendChild(element);

        getTeacherDashboardData.emit({
            ...MOCK_DASHBOARD_DATA,
            supervisedProjectsCount: 0,
            proposedSubjectsCount: 0,
            activeProjectsCount: 0,
            unreadNotificationsCount: 0,
            recentProjects: [],
            recentProposals: [],
            recentNotifications: []
        });
        await Promise.resolve();

        const emptyStates = element.shadowRoot.querySelectorAll('.td-empty-state');
        expect(emptyStates.length).toBe(3);
    });

    it('renders friendly error state when Apex returns an error', async () => {
        const element = createElement('c-teacher-dashboard', {
            is: TeacherDashboard
        });
        document.body.appendChild(element);

        getTeacherDashboardData.error({ body: { message: 'Permission denied' } });
        await Promise.resolve();

        expect(element.shadowRoot.querySelector('.td-error-message').textContent).toBe(
            'Permission denied'
        );
    });
});
