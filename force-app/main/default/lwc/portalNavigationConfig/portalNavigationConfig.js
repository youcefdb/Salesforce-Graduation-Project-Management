const TEACHER_NAVIGATION = [
    {
        id: 'dashboard',
        label: 'Dashboard',
        pageName: 'Home',
        slug: '',
        iconName: 'utility:home'
    },
    {
        id: 'supervised-projects',
        label: 'My Supervised Projects',
        pageName: 'My_Supervised_Projects__c',
        slug: 'my-supervised-projects',
        iconName: 'utility:case'
    },
    {
        id: 'pfe-subjects',
        label: 'My PFE Subjects',
        pageName: 'My_PFE_Subjects__c',
        slug: 'my-pfe-subjects',
        iconName: 'utility:knowledge_base'
    },
    {
        id: 'notifications',
        label: 'Notifications',
        pageName: 'Notifications__c',
        slug: 'notifications',
        iconName: 'utility:notification'
    },
    {
        id: 'my-profile',
        label: 'My Profile',
        pageName: 'My_Profile__c',
        slug: 'my-profile',
        iconName: 'utility:user'
    }
];

const STUDENT_NAVIGATION = [
    {
        id: 'dashboard',
        label: 'Dashboard',
        pageName: 'Home',
        slug: '',
        iconName: 'utility:home'
    },
    {
        id: 'my-pfe',
        label: 'My PFE',
        pageName: 'My_PFE__c',
        slug: 'my-pfe',
        iconName: 'utility:education'
    },
    {
        id: 'notifications',
        label: 'Notifications',
        pageName: 'Notifications__c',
        slug: 'notifications',
        iconName: 'utility:notification'
    },
    {
        id: 'my-profile',
        label: 'My Profile',
        pageName: 'My_Profile__c',
        slug: 'my-profile',
        iconName: 'utility:user'
    }
];

const ROLE_NAV_MAP = {
    teacher: TEACHER_NAVIGATION,
    student: STUDENT_NAVIGATION
};

export function getNavigationItems(role = 'teacher') {
    const items = ROLE_NAV_MAP[role] || TEACHER_NAVIGATION;
    return items.map((item) => ({ ...item }));
}

export function resolveActiveNavId(pageReference, pathname, items = TEACHER_NAVIGATION) {
    const namedPage = pageReference?.attributes?.name;
    if (namedPage) {
        const byName = items.find((item) => item.pageName === namedPage);
        if (byName) {
            return byName.id;
        }
        if (namedPage === 'Teacher_Dashboard__c') {
            return 'dashboard';
        }
    }

    if (pathname) {
        const normalizedPath = pathname.toLowerCase();
        const bySlug = items.find(
            (item) => item.slug && normalizedPath.includes(`/${item.slug}`)
        );
        if (bySlug) {
            return bySlug.id;
        }
        const hasDashboard = items.some((item) => item.id === 'dashboard');
        if (hasDashboard) {
            return 'dashboard';
        }
    }

    return '';
}
