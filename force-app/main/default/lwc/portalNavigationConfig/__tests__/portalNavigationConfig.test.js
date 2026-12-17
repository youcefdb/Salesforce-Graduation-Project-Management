import {
  getNavigationItems,
  getAllowedPagesForRole,
  resolveCurrentPageName,
  resolveActiveNavId
} from "c/portalNavigationConfig";

describe("c-portal-navigation-config", () => {
  it("orders Responsible navigation items cleanly with Responsible_Archives__c", () => {
    const items = getNavigationItems("responsible");
    const archiveItems = items.filter((item) => item.label === "My Archives");

    expect(archiveItems.length).toBe(1);
    expect(archiveItems[0].pageName).toBe("Responsible_Archives__c");
    expect(archiveItems[0].slug).toBe("responsible-archives");
    expect(items.some((item) => item.pageName === "Teacher_Archives__c")).toBe(
      false
    );

    expect(items.map((item) => item.pageName)).toEqual([
      "Responsible_Dashboard__c",
      "My_Supervised_Projects__c",
      "Teacher_Supervision_Requests__c",
      "Responsible_Subjects__c",
      "Responsible_Proposals__c",
      "My_PFE_Subjects__c",
      "Notifications__c",
      "Responsible_Archives__c",
      "My_Profile__c"
    ]);
    expect(items.map((item) => item.label)).toEqual([
      "Responsible Dashboard",
      "My Supervised Projects",
      "Supervision Requests",
      "Subject Management",
      "Subject Proposals",
      "My PFE Subjects",
      "Notifications",
      "My Archives",
      "My Profile"
    ]);

    // Role-based consistency across multiple calls
    expect(getNavigationItems("responsible")).toEqual(items);
  });

  it("gives Teacher navigation exactly one My Archives item pointing to Teacher_Archives__c after My PFE Subjects", () => {
    const items = getNavigationItems("teacher");
    const archiveItems = items.filter((item) => item.label === "My Archives");

    expect(archiveItems.length).toBe(1);
    expect(archiveItems[0].pageName).toBe("Teacher_Archives__c");
    expect(archiveItems[0].slug).toBe("my-archives");
    expect(
      items.some((item) => item.pageName === "Responsible_Archives__c")
    ).toBe(false);

    const mySubjIdx = items.findIndex(
      (item) => item.pageName === "My_PFE_Subjects__c"
    );
    const teacherArchIdx = items.findIndex(
      (item) => item.pageName === "Teacher_Archives__c"
    );
    expect(mySubjIdx).toBeGreaterThanOrEqual(0);
    expect(teacherArchIdx).toBe(mySubjIdx + 1);
  });

  it("isolates allowed pages and resolves archive routes for Teacher and Responsible", () => {
    const respAllowed = getAllowedPagesForRole("responsible");
    expect(respAllowed).toContain("Teacher_Supervision_Requests__c");
    expect(respAllowed).toContain("Responsible_Archives__c");
    expect(respAllowed).not.toContain("Teacher_Archives__c");

    const teacherAllowed = getAllowedPagesForRole("teacher");
    expect(teacherAllowed).toContain("Teacher_Archives__c");
    expect(teacherAllowed).not.toContain("Responsible_Archives__c");

    expect(resolveCurrentPageName(null, "/responsible-archives")).toBe(
      "Responsible_Archives__c"
    );
    expect(resolveCurrentPageName(null, "/my-archives")).toBe(
      "Teacher_Archives__c"
    );
    expect(
      resolveActiveNavId(
        null,
        "/responsible-archives",
        getNavigationItems("responsible")
      )
    ).toBe("responsible-archives");
    expect(
      resolveActiveNavId(null, "/my-archives", getNavigationItems("teacher"))
    ).toBe("teacher-archives");
  });

  it("groups Student My PFE into three independent routes and resolves active submenu items", () => {
    const studentItems = getNavigationItems("student");
    const pfeGroup = studentItems.find(
      (item) => item.id === "student-pfe-group"
    );
    expect(pfeGroup).toBeDefined();
    expect(pfeGroup.label).toBe("My PFE");
    expect(pfeGroup.children.map((c) => c.label)).toEqual([
      "Assigned Project",
      "My Subject Proposals",
      "My Subject Preferences",
      "Available Subjects"
    ]);

    const allowed = getAllowedPagesForRole("student");
    expect(allowed).toContain("Student_Assigned_Project__c");
    expect(allowed).toContain("Student_Proposals__c");
    expect(allowed).toContain("Student_Preferences__c");
    expect(allowed).toContain("Student_Available_Subjects__c");

    expect(resolveCurrentPageName(null, "/student-assigned-project")).toBe(
      "Student_Assigned_Project__c"
    );
    expect(resolveCurrentPageName(null, "/student-proposals")).toBe(
      "Student_Proposals__c"
    );
    expect(resolveCurrentPageName(null, "/student-preferences")).toBe(
      "Student_Preferences__c"
    );
    expect(resolveCurrentPageName(null, "/student-available-subjects")).toBe(
      "Student_Available_Subjects__c"
    );

    expect(
      resolveActiveNavId(null, "/student-assigned-project", studentItems)
    ).toBe("student-assigned-project");
    expect(resolveActiveNavId(null, "/student-proposals", studentItems)).toBe(
      "student-proposals"
    );
    expect(resolveActiveNavId(null, "/student-preferences", studentItems)).toBe(
      "student-preferences"
    );
    expect(
      resolveActiveNavId(null, "/student-available-subjects", studentItems)
    ).toBe("student-available-subjects");
  });
});
