import { createElement } from '@lwc/engine-dom';
import StudentPfe from 'c/studentPfe';
import getStudentPfeData from '@salesforce/apex/StudentPortalController.getStudentPfeData';
import searchEligibleTeammates from '@salesforce/apex/StudentPortalController.searchEligibleTeammates';
import sendTeamInvitation from '@salesforce/apex/StudentPortalController.sendTeamInvitation';
import respondToTeamInvitation from '@salesforce/apex/StudentPortalController.respondToTeamInvitation';

jest.mock('c/profileDesignTokens', () => [], { virtual: true });
jest.mock(
    '@salesforce/apex/StudentPortalController.getStudentPfeData',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/StudentPortalController.changeRequestedTeacher',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/StudentPortalController.searchEligibleTeammates',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/StudentPortalController.sendTeamInvitation',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/StudentPortalController.cancelTeamInvitation',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/StudentPortalController.respondToTeamInvitation',
    () => ({ default: jest.fn() }),
    { virtual: true }
);

async function flushPromises() {
    await Promise.resolve();
    await Promise.resolve();
    await Promise.resolve();
}

describe('c-student-pfe team formation', () => {
    beforeEach(() => {
        jest.clearAllMocks();
        searchEligibleTeammates.mockResolvedValue([
            { id: 'stu-2', fullName: 'Nadia Mate', matricule: 'M-1002', specialty: 'SE', studentType: 'Master' }
        ]);
        sendTeamInvitation.mockResolvedValue({});
        respondToTeamInvitation.mockResolvedValue();
    });

    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('shows assigned Monôme PFE details directly without Select Team Members button', async () => {
        const element = createElement('c-student-pfe', { is: StudentPfe });
        document.body.appendChild(element);

        getStudentPfeData.emit({
            hasActivePfe: true,
            hasConfirmedSubject: true,
            canSelectTeamMembers: false,
            pfeTitle: 'Monome Project',
            pfeDescription: 'Authoritative subject description',
            pfeTechnologies: 'Apex, LWC',
            pfeStatus: 'Affecté',
            groupName: 'GRP-1',
            pfeMemberNames: ['Amine Leader'],
            supervisorName: 'Dr. Karim',
            myProposals: [],
            incomingInvitations: []
        });
        await flushPromises();

        expect(element.shadowRoot.textContent).toContain('Authoritative subject description');
        expect(element.shadowRoot.textContent).toContain('Apex, LWC');
        const selectBtn = [...element.shadowRoot.querySelectorAll('button')].find(
            (b) => b.textContent.trim() === 'Select Team Members'
        );
        expect(selectBtn).toBeUndefined();
    });

    it('shows Select Team Members for Binôme confirmed subject and invites an eligible student', async () => {
        const element = createElement('c-student-pfe', { is: StudentPfe });
        document.body.appendChild(element);

        getStudentPfeData.emit({
            hasActivePfe: false,
            hasConfirmedSubject: true,
            confirmedSubjectId: 'subj-1',
            confirmedSubjectTitle: 'Binome Subject',
            confirmedSubjectDescription: 'Confirmed binome description',
            confirmedSubjectTechnologies: 'Python, React',
            confirmedSubjectStatus: 'Réservé',
            confirmedSubjectSupervisorName: 'Dr. Karim',
            canSelectTeamMembers: true,
            teamStatus: {
                subjectId: 'subj-1',
                maxMembers: 2,
                activeCount: 1,
                pendingCount: 0,
                remainingSlots: 1,
                activeMembers: [{ studentId: 'stu-1', fullName: 'Amine Leader', isLeader: true, status: 'Actif' }],
                invitations: []
            },
            myProposals: [],
            incomingInvitations: []
        });
        await flushPromises();

        const selectBtn = [...element.shadowRoot.querySelectorAll('button')].find(
            (b) => b.textContent.trim() === 'Select Team Members'
        );
        expect(selectBtn).toBeTruthy();
        selectBtn.click();
        await flushPromises();

        expect(searchEligibleTeammates).toHaveBeenCalledWith({
            subjectId: 'subj-1',
            searchTerm: ''
        });

        const inviteBtn = [...element.shadowRoot.querySelectorAll('button')].find(
            (b) => b.textContent.trim() === 'Invite'
        );
        expect(inviteBtn).toBeTruthy();
        inviteBtn.click();
        await flushPromises();

        expect(sendTeamInvitation).toHaveBeenCalledWith({
            subjectId: 'subj-1',
            invitedStudentId: 'stu-2'
        });
    });

    it('shows incoming invitations and allows accepting or rejecting', async () => {
        const element = createElement('c-student-pfe', { is: StudentPfe });
        document.body.appendChild(element);

        getStudentPfeData.emit({
            hasActivePfe: false,
            hasConfirmedSubject: false,
            canSelectTeamMembers: false,
            myProposals: [],
            incomingInvitations: [
                {
                    id: 'inv-1',
                    subjectTitle: 'Binome Subject',
                    leaderName: 'Amine Leader',
                    supervisorName: 'Dr. Karim',
                    specialty: 'SE',
                    status: 'En attente'
                }
            ]
        });
        await flushPromises();

        const acceptBtn = [...element.shadowRoot.querySelectorAll('button')].find(
            (b) => b.textContent.trim() === 'Accept Invitation'
        );
        expect(acceptBtn).toBeTruthy();
        acceptBtn.click();
        await flushPromises();

        expect(respondToTeamInvitation).toHaveBeenCalledWith({
            invitationId: 'inv-1',
            accept: true
        });
    });
});
