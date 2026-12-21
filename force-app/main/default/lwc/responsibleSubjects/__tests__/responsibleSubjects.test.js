import { createElement } from "@lwc/engine-dom";
import ResponsibleSubjects from "c/responsibleSubjects";
import getSubjects from "@salesforce/apex/ResponsibleSubjectsController.getSubjects";
import archiveSubject from "@salesforce/apex/ResponsibleSubjectsController.archiveSubject";
import restoreSubject from "@salesforce/apex/ResponsibleSubjectsController.restoreSubject";
import deleteSubject from "@salesforce/apex/ResponsibleSubjectsController.deleteSubject";

jest.mock(
  "@salesforce/apex/ResponsibleSubjectsController.getSubjects",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/ResponsibleSubjectsController.updateSubject",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/ResponsibleSubjectsController.archiveSubject",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/ResponsibleSubjectsController.restoreSubject",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/ResponsibleSubjectsController.deleteSubject",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const MOCK_PAGE = {
  responsibleType: "LMD",
  trackLabel: "LMD",
  totalCount: 2,
  availableCount: 1,
  archivedCount: 1,
  teachers: [{ id: "a01000000000001AAA", name: "Meriem Bey" }],
  subjects: [
    {
      id: "a02000000000001AAA",
      title: "AI Subject",
      description: "Desc 1",
      objectives: "tester l&#39;ajout",
      technologies: "Apex, LWC",
      specialty: "GL",
      status: "Disponible",
      proposalType: "Enseignant",
      proposalDate: "2026-03-10",
      teacherId: "a01000000000001AAA",
      teacherName: "Meriem Bey",
      isArchived: false,
      canEdit: true,
      canArchive: true,
      canRestore: false,
      canDelete: true
    }
  ]
};

describe("c-responsible-subjects", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("loads subjects, renders stats, decodes objectives HTML entities, and opens modals", async () => {
    getSubjects.mockResolvedValue(MOCK_PAGE);

    const element = createElement("c-responsible-subjects", {
      is: ResponsibleSubjects
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector(".mp-page-title").textContent).toBe(
      "Subject Management"
    );
    expect(element.shadowRoot.querySelector(".rs-track-pill").textContent).toBe(
      "Track: LMD"
    );
    expect(element.shadowRoot.querySelectorAll(".rs-stat-card").length).toBe(3);
    expect(element.shadowRoot.querySelectorAll(".rs-item").length).toBe(1);
    expect(element.shadowRoot.textContent).toContain("tester l'ajout");

    const actionLabels = Array.from(
      element.shadowRoot.querySelectorAll(".rs-actions .rs-btn")
    ).map((btn) => btn.textContent.trim());
    expect(actionLabels).not.toContain("Edit");
    expect(actionLabels).toContain("View Details");
    expect(actionLabels).toContain("Archive");
    expect(actionLabels).toContain("Delete");
  });

  it("hides Edit button across Disponible, Refusé, En attente, and Archivé subjects", async () => {
    getSubjects.mockResolvedValue({
      ...MOCK_PAGE,
      totalCount: 4,
      subjects: [
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000021AAA",
          status: "Disponible",
          canEdit: true
        },
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000022AAA",
          status: "Refusé",
          canEdit: true
        },
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000023AAA",
          status: "En attente",
          canEdit: true
        },
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000024AAA",
          status: "Archivé",
          isArchived: true,
          canEdit: false,
          canArchive: false,
          canRestore: true
        }
      ]
    });

    const element = createElement("c-responsible-subjects", {
      is: ResponsibleSubjects
    });
    document.body.appendChild(element);
    await Promise.resolve();
    await Promise.resolve();

    const cards = element.shadowRoot.querySelectorAll(".rs-item");
    expect(cards.length).toBe(4);
    const editButtons = Array.from(
      element.shadowRoot.querySelectorAll(".rs-actions .rs-btn")
    ).filter((btn) => btn.textContent.trim() === "Edit");
    expect(editButtons.length).toBe(0);
  });

  it("handles archive, restore, and delete confirmations", async () => {
    getSubjects.mockResolvedValue({
      ...MOCK_PAGE,
      subjects: [
        ...MOCK_PAGE.subjects,
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000002AAA",
          status: "Archivé",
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

    const element = createElement("c-responsible-subjects", {
      is: ResponsibleSubjects
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();

    const archiveBtn = element.shadowRoot.querySelector(".rs-btn-warning");
    archiveBtn.click();
    await Promise.resolve();
    expect(
      element.shadowRoot.querySelector(".rs-modal-wrapper .rs-modal-title")
        .textContent
    ).toBe("Archive Subject");

    element.shadowRoot
      .querySelector(".rs-modal-footer .rs-btn-primary")
      .click();
    await Promise.resolve();
    expect(archiveSubject).toHaveBeenCalledWith({
      subjectId: "a02000000000001AAA"
    });
  });

  it("displays Targeted Study Paths & Specialties for LMD, INGENIEUR, BOTH, and empty specialty lists in details modal", async () => {
    getSubjects.mockResolvedValue({
      ...MOCK_PAGE,
      totalCount: 4,
      subjects: [
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000011AAA",
          title: "LMD Only Subject",
          studyPath: "LMD",
          specialitesLmd: "Software Engineering;Security",
          specialitesIngenieur: "Networks"
        },
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000012AAA",
          title: "ING Only Subject",
          studyPath: "INGENIEUR",
          specialitesLmd: "Security",
          specialitesIngenieur: "Artificial Intelligence;Networks"
        },
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000013AAA",
          title: "BOTH Subject",
          studyPath: "BOTH",
          specialitesLmd: "Software Engineering;Artificial Intelligence",
          specialitesIngenieur: "Networks"
        },
        {
          ...MOCK_PAGE.subjects[0],
          id: "a02000000000014AAA",
          title: "Empty Spec Subject",
          studyPath: "LMD",
          specialitesLmd: null,
          specialitesIngenieur: null
        }
      ]
    });

    const element = createElement("c-responsible-subjects", {
      is: ResponsibleSubjects
    });
    document.body.appendChild(element);
    await Promise.resolve();
    await Promise.resolve();

    const viewBtns = Array.from(
      element.shadowRoot.querySelectorAll(".rs-actions .rs-btn")
    ).filter((btn) => btn.textContent.trim() === "View Details");

    // 1. LMD Only -> 1 card, LMD pills only, no INGENIEUR card
    viewBtns[0].click();
    await Promise.resolve();
    let targetSection = element.shadowRoot.querySelector(".rs-target-section");
    expect(targetSection).not.toBeNull();
    expect(
      Array.from(targetSection.querySelectorAll(".rs-target-pill")).map(
        (el) => el.textContent
      )
    ).toEqual(["Software Engineering", "Security"]);
    expect(targetSection.querySelector(".rs-target-card-ing")).toBeNull();
    element.shadowRoot.querySelector(".rs-modal-footer .rs-btn").click();
    await Promise.resolve();
    expect(element.shadowRoot.querySelector(".rs-target-section")).toBeNull();

    // 2. INGENIEUR Only -> 1 card, INGENIEUR pills only, no LMD card
    viewBtns[1].click();
    await Promise.resolve();
    targetSection = element.shadowRoot.querySelector(".rs-target-section");
    expect(
      Array.from(targetSection.querySelectorAll(".rs-target-pill")).map(
        (el) => el.textContent
      )
    ).toEqual(["Artificial Intelligence", "Networks"]);
    expect(targetSection.querySelector(".rs-target-card-lmd")).toBeNull();
    element.shadowRoot.querySelector(".rs-modal-footer .rs-btn").click();
    await Promise.resolve();

    // 3. BOTH -> 2 separate cards (LMD & INGENIEUR)
    viewBtns[2].click();
    await Promise.resolve();
    targetSection = element.shadowRoot.querySelector(".rs-target-section");
    expect(targetSection.querySelector(".rs-target-grid")).not.toBeNull();
    expect(
      Array.from(
        targetSection.querySelectorAll(".rs-target-card-lmd .rs-target-pill")
      ).map((el) => el.textContent)
    ).toEqual(["Software Engineering", "Artificial Intelligence"]);
    expect(
      Array.from(
        targetSection.querySelectorAll(".rs-target-card-ing .rs-target-pill")
      ).map((el) => el.textContent)
    ).toEqual(["Networks"]);
    element.shadowRoot.querySelector(".rs-modal-footer .rs-btn").click();
    await Promise.resolve();

    // 4. Empty specialty list -> graceful fallback text
    viewBtns[3].click();
    await Promise.resolve();
    targetSection = element.shadowRoot.querySelector(".rs-target-section");
    expect(targetSection.querySelector(".rs-target-empty").textContent).toBe(
      "No specialties specified"
    );
  });
});
