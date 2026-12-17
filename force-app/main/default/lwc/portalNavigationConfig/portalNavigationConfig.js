const STUDENT_NAVIGATION = [
  {
    id: "student-dashboard",
    label: "Dashboard",
    pageName: "Student_Dashboard__c",
    slug: "student-dashboard",
    iconName: "utility:home"
  },
  {
    id: "student-pfe-group",
    label: "My PFE",
    iconName: "utility:education",
    children: [
      {
        id: "student-assigned-project",
        label: "Assigned Project",
        pageName: "Student_Assigned_Project__c",
        slug: "student-assigned-project",
        iconName: "utility:case"
      },
      {
        id: "student-proposals",
        label: "My Subject Proposals",
        pageName: "Student_Proposals__c",
        slug: "student-proposals",
        iconName: "utility:knowledge_base"
      },
      {
        id: "student-preferences",
        label: "My Subject Preferences",
        pageName: "Student_Preferences__c",
        slug: "student-preferences",
        iconName: "utility:favorite"
      },
      {
        id: "student-available-subjects",
        label: "Available Subjects",
        pageName: "Student_Available_Subjects__c",
        slug: "student-available-subjects",
        iconName: "utility:list"
      }
    ]
  },
  {
    id: "notifications",
    label: "Notifications",
    pageName: "Notifications__c",
    slug: "notifications",
    iconName: "utility:notification"
  },
  {
    id: "student-profile",
    label: "My Profile",
    pageName: "Student_Profile__c",
    slug: "student-profile",
    iconName: "utility:user"
  }
];

const TEACHER_NAVIGATION = [
  {
    id: "dashboard",
    label: "Dashboard",
    pageName: "Home",
    slug: "",
    iconName: "utility:home"
  },
  {
    id: "supervised-projects",
    label: "My Supervised Projects",
    pageName: "My_Supervised_Projects__c",
    slug: "my-supervised-projects",
    iconName: "utility:case"
  },
  {
    id: "teacher-supervision-requests",
    label: "Supervision Requests",
    pageName: "Teacher_Supervision_Requests__c",
    slug: "student-supervision-requests",
    iconName: "utility:approval"
  },
  {
    id: "pfe-subjects",
    label: "My PFE Subjects",
    pageName: "My_PFE_Subjects__c",
    slug: "my-pfe-subjects",
    iconName: "utility:knowledge_base"
  },
  {
    id: "notifications",
    label: "Notifications",
    pageName: "Notifications__c",
    slug: "notifications",
    iconName: "utility:notification"
  },
  {
    id: "teacher-archives",
    label: "My Archives",
    pageName: "Teacher_Archives__c",
    slug: "my-archives",
    iconName: "utility:archive"
  },
  {
    id: "my-profile",
    label: "My Profile",
    pageName: "My_Profile__c",
    slug: "my-profile",
    iconName: "utility:user"
  }
];

const RESPONSIBLE_NAVIGATION = [
  {
    id: "responsible-dashboard",
    label: "Responsible Dashboard",
    pageName: "Responsible_Dashboard__c",
    slug: "responsible-dashboard",
    iconName: "utility:home"
  },
  {
    id: "supervised-projects",
    label: "My Supervised Projects",
    pageName: "My_Supervised_Projects__c",
    slug: "my-supervised-projects",
    iconName: "utility:case"
  },
  {
    id: "teacher-supervision-requests",
    label: "Supervision Requests",
    pageName: "Teacher_Supervision_Requests__c",
    slug: "student-supervision-requests",
    iconName: "utility:approval"
  },
  {
    id: "responsible-subjects",
    label: "Subject Management",
    pageName: "Responsible_Subjects__c",
    slug: "responsible-subjects",
    iconName: "utility:knowledge_base"
  },
  {
    id: "responsible-proposals",
    label: "Subject Proposals",
    pageName: "Responsible_Proposals__c",
    slug: "responsible-proposals",
    iconName: "utility:approval"
  },
  {
    id: "pfe-subjects",
    label: "My PFE Subjects",
    pageName: "My_PFE_Subjects__c",
    slug: "my-pfe-subjects",
    iconName: "utility:knowledge_base"
  },
  {
    id: "notifications",
    label: "Notifications",
    pageName: "Notifications__c",
    slug: "notifications",
    iconName: "utility:notification"
  },
  {
    id: "responsible-archives",
    label: "My Archives",
    pageName: "Responsible_Archives__c",
    slug: "responsible-archives",
    iconName: "utility:archive"
  },
  {
    id: "my-profile",
    label: "My Profile",
    pageName: "My_Profile__c",
    slug: "my-profile",
    iconName: "utility:user"
  }
];

export const WORKSPACE_TEACHER = "TEACHER";
export const WORKSPACE_RESPONSIBLE = "RESPONSIBLE";

const ROLE_NAV_MAP = {
  student: STUDENT_NAVIGATION,
  teacher: TEACHER_NAVIGATION,
  responsible: RESPONSIBLE_NAVIGATION
};

const ROLE_ALLOWED_PAGES_MAP = {
  student: [
    "Student_Dashboard__c",
    "Student_PFE__c",
    "Student_Assigned_Project__c",
    "Student_Proposals__c",
    "Student_Preferences__c",
    "Student_Available_Subjects__c",
    "Notifications__c",
    "Student_Profile__c"
  ],
  teacher: [
    "Home",
    "Teacher_Dashboard__c",
    "My_Supervised_Projects__c",
    "Teacher_Supervision_Requests__c",
    "My_PFE_Subjects__c",
    "Teacher_Archives__c",
    "Notifications__c",
    "My_Profile__c"
  ],
  responsible: [
    "Responsible_Dashboard__c",
    "Responsible_Proposals__c",
    "Responsible_Subjects__c",
    "Responsible_Archives__c",
    "My_Supervised_Projects__c",
    "Teacher_Supervision_Requests__c",
    "My_PFE_Subjects__c",
    "Notifications__c",
    "My_Profile__c"
  ]
};

export function getAllowedPagesForRole(portalType) {
  return ROLE_ALLOWED_PAGES_MAP[portalType] || [];
}

const SLUG_TO_PAGE_NAME = [
  { slug: "/my-supervised-projects", pageName: "My_Supervised_Projects__c" },
  {
    slug: "/student-supervision-requests",
    pageName: "Teacher_Supervision_Requests__c"
  },
  { slug: "/my-pfe-subjects", pageName: "My_PFE_Subjects__c" },
  { slug: "/my-archives", pageName: "Teacher_Archives__c" },
  { slug: "/my-profile", pageName: "My_Profile__c" },
  { slug: "/notifications", pageName: "Notifications__c" },
  { slug: "/student-dashboard", pageName: "Student_Dashboard__c" },
  {
    slug: "/student-assigned-project",
    pageName: "Student_Assigned_Project__c"
  },
  { slug: "/student-proposals", pageName: "Student_Proposals__c" },
  { slug: "/student-preferences", pageName: "Student_Preferences__c" },
  {
    slug: "/student-available-subjects",
    pageName: "Student_Available_Subjects__c"
  },
  { slug: "/student-pfe", pageName: "Student_PFE__c" },
  { slug: "/student-profile", pageName: "Student_Profile__c" },
  { slug: "/responsible-dashboard", pageName: "Responsible_Dashboard__c" },
  { slug: "/responsible-proposals", pageName: "Responsible_Proposals__c" },
  { slug: "/responsible-subjects", pageName: "Responsible_Subjects__c" },
  { slug: "/responsible-archives", pageName: "Responsible_Archives__c" },
  { slug: "/teacher-dashboard", pageName: "Teacher_Dashboard__c" }
];

/**
 * Returns a copy of the navigation items strictly for the resolved portal type.
 * Never defaults to Teacher or Responsible when unresolved or internal_admin.
 */
export function getNavigationItems(portalType) {
  const items = ROLE_NAV_MAP[portalType];
  if (!items) {
    return [];
  }
  return items.map((item) => ({
    ...item,
    ...(item.children
      ? { children: item.children.map((child) => ({ ...child })) }
      : {})
  }));
}

export function resolveCurrentPageName(pageReference, pathname) {
  const namedPage = pageReference?.attributes?.name;
  if (namedPage) {
    return namedPage;
  }

  if (pathname) {
    const normalized = pathname.toLowerCase();
    const match = SLUG_TO_PAGE_NAME.find((entry) =>
      normalized.includes(entry.slug)
    );
    if (match) {
      return match.pageName;
    }
    return "Home";
  }

  return "";
}

export function resolveActiveNavId(pageReference, pathname, items = []) {
  if (!items || items.length === 0) {
    return "";
  }

  const currentPageName = resolveCurrentPageName(pageReference, pathname);
  if (currentPageName) {
    for (const item of items) {
      if (item.pageName === currentPageName) {
        return item.id;
      }
      if (item.children) {
        const childMatch = item.children.find(
          (child) => child.pageName === currentPageName
        );
        if (childMatch) {
          return childMatch.id;
        }
      }
    }
    if (currentPageName === "Student_PFE__c") {
      return "student-assigned-project";
    }
  }

  return "";
}
