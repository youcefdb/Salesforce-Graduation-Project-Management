import {
    getNavigationItems,
    getAllowedPagesForRole,
    resolveCurrentPageName,
    resolveActiveNavId
} from 'c/portalNavigationConfig';

describe('c-portal-navigation-config', () => {
    it('gives Responsible navigation exactly one My Archives item pointing to Responsible_Archives__c after Subject Management', () => {
        const items = getNavigationItems('responsible');
        const archiveItems = items.filter((item) => item.label === 'My Archives');

        expect(archiveItems.length).toBe(1);
        expect(archiveItems[0].pageName).toBe('Responsible_Archives__c');
        expect(archiveItems[0].slug).toBe('responsible-archives');
        expect(items.some((item) => item.pageName === 'Teacher_Archives__c')).toBe(false);

        const subjMgmtIdx = items.findIndex((item) => item.pageName === 'Responsible_Subjects__c');
        const respArchIdx = items.findIndex((item) => item.pageName === 'Responsible_Archives__c');
        expect(subjMgmtIdx).toBeGreaterThanOrEqual(0);
        expect(respArchIdx).toBe(subjMgmtIdx + 1);

        // Role-based consistency across multiple calls
        expect(getNavigationItems('responsible')).toEqual(items);
    });

    it('gives Teacher navigation exactly one My Archives item pointing to Teacher_Archives__c after My PFE Subjects', () => {
        const items = getNavigationItems('teacher');
        const archiveItems = items.filter((item) => item.label === 'My Archives');

        expect(archiveItems.length).toBe(1);
        expect(archiveItems[0].pageName).toBe('Teacher_Archives__c');
        expect(archiveItems[0].slug).toBe('my-archives');
        expect(items.some((item) => item.pageName === 'Responsible_Archives__c')).toBe(false);

        const mySubjIdx = items.findIndex((item) => item.pageName === 'My_PFE_Subjects__c');
        const teacherArchIdx = items.findIndex((item) => item.pageName === 'Teacher_Archives__c');
        expect(mySubjIdx).toBeGreaterThanOrEqual(0);
        expect(teacherArchIdx).toBe(mySubjIdx + 1);
    });

    it('isolates allowed pages and resolves archive routes for Teacher and Responsible', () => {
        const respAllowed = getAllowedPagesForRole('responsible');
        expect(respAllowed).toContain('Responsible_Archives__c');
        expect(respAllowed).not.toContain('Teacher_Archives__c');

        const teacherAllowed = getAllowedPagesForRole('teacher');
        expect(teacherAllowed).toContain('Teacher_Archives__c');
        expect(teacherAllowed).not.toContain('Responsible_Archives__c');

        expect(resolveCurrentPageName(null, '/responsible-archives')).toBe('Responsible_Archives__c');
        expect(resolveCurrentPageName(null, '/my-archives')).toBe('Teacher_Archives__c');
        expect(resolveActiveNavId(null, '/responsible-archives', getNavigationItems('responsible'))).toBe(
            'responsible-archives'
        );
        expect(resolveActiveNavId(null, '/my-archives', getNavigationItems('teacher'))).toBe(
            'teacher-archives'
        );
    });
});
