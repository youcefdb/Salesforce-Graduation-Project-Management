import { createElement } from "@lwc/engine-dom";
import StudentPfe from "c/studentPfe";
import getStudentPfeData from "@salesforce/apex/StudentPortalController.getStudentPfeData";
import etudiantDashboard from "@salesforce/apex/PropositionSujetController.etudiantDashboard";
import listeEnseignants from "@salesforce/apex/PropositionSujetController.listeEnseignants";
import creerProposition from "@salesforce/apex/PropositionSujetController.creerProposition";
import modifierProposition from "@salesforce/apex/PropositionSujetController.modifierProposition";
import changerEnseignant from "@salesforce/apex/PropositionSujetController.changerEnseignant";

jest.mock(
  "@salesforce/apex/StudentPortalController.getStudentPfeData",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.etudiantDashboard",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.listeEnseignants",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.creerProposition",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.modifierProposition",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.changerEnseignant",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

async function flushPromises() {
  await Promise.resolve();
  await Promise.resolve();
  await Promise.resolve();
}

describe("c-student-pfe Individual PFE Proposals", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("renders Create Subject Proposal form with auto specialty, searchable supervisor selector, and submits creerProposition", async () => {
    etudiantDashboard.mockResolvedValue({
      ok: true,
      etudiant: {
        Id: "a01000000000001AAA",
        Sp_cialit__c: "a0S000000000001AAA",
        Sp_cialit__r: { Name: "Software Engineering" }
      },
      propositionActive: null,
      pfeActif: null
    });
    listeEnseignants.mockResolvedValue([
      { Id: "a02000000000001AAA", Name: "Mohamed Tadlaoui", Grade__c: "MCA" },
      {
        Id: "a02000000000002AAA",
        Name: "Amine Bensalem",
        Grade__c: "Professeur"
      }
    ]);
    creerProposition.mockResolvedValue({
      ok: true,
      sujetId: "a0I000000000001AAA"
    });

    const element = createElement("c-student-pfe", { is: StudentPfe });
    element.section = "proposals";
    document.body.appendChild(element);
    getStudentPfeData.emit({ availableSubjects: [], myProposals: [] });
    await flushPromises();

    expect(element.shadowRoot.querySelector('[role="dialog"]')).toBeNull();
    element.shadowRoot.querySelector(".pg-btn-primary").click();
    await flushPromises();

    expect(element.shadowRoot.querySelector('[role="dialog"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector(".sp-feedback-error")).toBeNull();

    // Specialty is read-only (no editable Specialty lightning-input)
    const inputs = Array.from(
      element.shadowRoot.querySelectorAll("lightning-input")
    );
    expect(inputs.some((inp) => inp.label === "Specialty")).toBe(false);
    expect(
      element.shadowRoot.querySelector(".sp-readonly-specialty-badge")
        .textContent
    ).toBe("Software Engineering");
    expect(
      element.shadowRoot.querySelector(".sp-readonly-specialty-hint")
        .textContent
    ).toContain("Automatically retrieved from your academic profile");

    // Fill Title, Technologies, Description, Objectives, Problem Statement
    const titleInput = inputs.find((inp) => inp.label === "Title");
    titleInput.dispatchEvent(
      new CustomEvent("change", { detail: { value: "New AI Subject" } })
    );
    const techInput = inputs.find((inp) => inp.label === "Technologies");
    techInput.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Apex, LWC" } })
    );
    const textareas = Array.from(
      element.shadowRoot.querySelectorAll("lightning-textarea")
    );
    textareas[0].dispatchEvent(
      new CustomEvent("change", { detail: { value: "Desc text" } })
    );
    textareas[1].dispatchEvent(
      new CustomEvent("change", { detail: { value: "Obj text" } })
    );
    textareas[2].dispatchEvent(
      new CustomEvent("change", { detail: { value: "Prob text" } })
    );

    // Searchable supervisor selector: filter by rank 'mca' (case-insensitive)
    const supInput = element.shadowRoot.querySelector(
      ".sp-supervisor-search-input"
    );
    supInput.dispatchEvent(new CustomEvent("focus"));
    supInput.value = "mca";
    supInput.dispatchEvent(new CustomEvent("input"));
    await flushPromises();

    let options = element.shadowRoot.querySelectorAll(".sp-supervisor-option");
    expect(options.length).toBe(1);
    expect(options[0].textContent).toContain("Mohamed Tadlaoui");
    expect(options[0].textContent).toContain("MCA");

    options[0].click();
    await flushPromises();

    expect(
      element.shadowRoot.querySelector(".sp-supervisor-selected-text")
        .textContent
    ).toContain("Mohamed Tadlaoui (MCA)");

    // Changing search query does not clear valid selection
    supInput.value = "zzz-nomatch";
    supInput.dispatchEvent(new CustomEvent("input"));
    await flushPromises();
    expect(
      element.shadowRoot.querySelector(".sp-supervisor-empty").textContent
    ).toContain("No supervisors found");
    expect(
      element.shadowRoot.querySelector(".sp-supervisor-selected-text")
        .textContent
    ).toContain("Mohamed Tadlaoui (MCA)");

    element.shadowRoot
      .querySelector(".sp-create-modal-footer .pg-btn-primary")
      .click();
    await flushPromises();

    expect(creerProposition).toHaveBeenCalledWith(
      expect.objectContaining({
        titre: "New AI Subject",
        description: "Desc text",
        objectifs: "Obj text",
        problematique: "Prob text",
        technologies: "Apex, LWC",
        specialite: "Software Engineering",
        enseignantId: "a02000000000001AAA"
      })
    );
    expect(element.shadowRoot.querySelector('[role="dialog"]')).toBeNull();
    expect(
      element.shadowRoot.querySelector(".sp-feedback-success-text").textContent
    ).toContain("submitted successfully");
  });

  it("blocks submission when student specialty is missing and filters supervisors by partial/full name", async () => {
    etudiantDashboard.mockResolvedValue({
      ok: true,
      etudiant: {
        Id: "a01000000000002AAA",
        Specialite__c: "Legacy Ignored",
        Sp_cialit__c: null,
        Sp_cialit__r: null
      },
      propositionActive: null,
      pfeActif: null
    });
    listeEnseignants.mockResolvedValue([
      { Id: "a02000000000001AAA", Name: "Mohamed Tadlaoui", Grade__c: "MCA" },
      {
        Id: "a02000000000002AAA",
        Name: "Amine Bensalem",
        Grade__c: "Professeur"
      }
    ]);

    const element = createElement("c-student-pfe", { is: StudentPfe });
    element.section = "proposals";
    document.body.appendChild(element);
    getStudentPfeData.emit({ availableSubjects: [], myProposals: [] });
    await flushPromises();

    element.shadowRoot.querySelector(".pg-btn-primary").click();
    await flushPromises();

    expect(
      element.shadowRoot.querySelector(".sp-readonly-specialty-badge")
    ).toBeNull();
    expect(
      element.shadowRoot.querySelector(".sp-readonly-specialty-box").textContent
    ).toContain("No academic specialty found on your profile");

    const titleInput = element.shadowRoot.querySelector("lightning-input");
    titleInput.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Blocked Subject" } })
    );

    const supInput = element.shadowRoot.querySelector(
      ".sp-supervisor-search-input"
    );
    supInput.dispatchEvent(new CustomEvent("focus"));
    supInput.value = "amine";
    supInput.dispatchEvent(new CustomEvent("input"));
    await flushPromises();
    const options = element.shadowRoot.querySelectorAll(
      ".sp-supervisor-option"
    );
    expect(options.length).toBe(1);
    expect(options[0].textContent).toContain("Amine Bensalem");
    options[0].click();
    await flushPromises();

    element.shadowRoot
      .querySelector(".sp-create-modal-footer .pg-btn-primary")
      .click();
    await flushPromises();

    expect(creerProposition).not.toHaveBeenCalled();
    expect(
      element.shadowRoot.querySelector(".sp-feedback-error-text").textContent
    ).toContain("academic specialty is missing");
  });

  it("displays Artificial Intelligence, Networks, and Security read-only specialties automatically", async () => {
    const assertSpecialty = async (specName) => {
      etudiantDashboard.mockResolvedValue({
        ok: true,
        etudiant: {
          Id: "a01000000000003AAA",
          Sp_cialit__c: "a0S000000000002AAA",
          Sp_cialit__r: { Name: specName }
        },
        propositionActive: null,
        pfeActif: null
      });
      listeEnseignants.mockResolvedValue([]);

      const element = createElement("c-student-pfe", { is: StudentPfe });
      element.section = "proposals";
      document.body.appendChild(element);
      getStudentPfeData.emit({ availableSubjects: [], myProposals: [] });
      await flushPromises();

      element.shadowRoot.querySelector(".pg-btn-primary").click();
      await flushPromises();

      expect(
        element.shadowRoot.querySelector(".sp-readonly-specialty-badge")
          .textContent
      ).toBe(specName);
      document.body.removeChild(element);
    };

    await assertSpecialty("Artificial Intelligence");
    await assertSpecialty("Networks");
    await assertSpecialty("Security");
  });

  it("shows modification form and supervisor change panel based on independent decisions", async () => {
    etudiantDashboard.mockResolvedValue({
      ok: true,
      propositionActive: {
        Id: "a0I000000000002AAA",
        Name: "Security Audit",
        Statut__c: "Modification demandée",
        Validation_Encadrant__c: "Refusé",
        D_cision_responsable__c: "Modification demandée",
        Commentaire_responsable__c: "Clarify scope",
        Encadrant__r: { Name: "Prof Karim" }
      },
      pfeActif: null
    });
    listeEnseignants.mockResolvedValue([
      { Id: "a02000000000002AAA", Name: "Prof Nadia", Grade__c: "Professeur" }
    ]);
    modifierProposition.mockResolvedValue({ ok: true });
    changerEnseignant.mockResolvedValue({ ok: true });

    const element = createElement("c-student-pfe", { is: StudentPfe });
    element.section = "proposals";
    document.body.appendChild(element);
    getStudentPfeData.emit({ availableSubjects: [], myProposals: [] });
    await flushPromises();

    expect(
      element.shadowRoot.querySelector(".sp-action-warning")
    ).not.toBeNull();
    expect(
      element.shadowRoot.querySelector(".sp-action-danger")
    ).not.toBeNull();

    // Resubmit modified proposal
    element.shadowRoot
      .querySelector(".sp-action-warning .pg-btn-primary")
      .click();
    await flushPromises();
    expect(modifierProposition).toHaveBeenCalledWith(
      expect.objectContaining({ sujetId: "a0I000000000002AAA" })
    );

    // Change supervisor
    const newSupCombo = element.shadowRoot.querySelector(
      ".sp-action-danger lightning-combobox"
    );
    newSupCombo.dispatchEvent(
      new CustomEvent("change", { detail: { value: "a02000000000002AAA" } })
    );
    await flushPromises();
    element.shadowRoot
      .querySelector(".sp-action-danger .pg-btn-primary")
      .click();
    await flushPromises();
    expect(changerEnseignant).toHaveBeenCalledWith({
      sujetId: "a0I000000000002AAA",
      nouvelEnseignantId: "a02000000000002AAA"
    });
  });

  it("renders Available Subjects dynamically, filters by supervisor, and toggles preferences", async () => {
    etudiantDashboard.mockResolvedValue({
      ok: true,
      propositionActive: null,
      pfeActif: null
    });
    listeEnseignants.mockResolvedValue([]);

    const element = createElement("c-student-pfe", { is: StudentPfe });
    element.section = "subjects";
    document.body.appendChild(element);
    getStudentPfeData.emit({
      availableSubjects: [
        {
          id: "a0I000000000010AAA",
          title: "AI Fraud Detection",
          status: "Disponible",
          supervisorName: "Prof Karim",
          specialty: "Artificial Intelligence",
          description: "Detect anomalies in transactions.",
          objectives: "Build ML pipeline",
          technologies: "Python, PyTorch"
        },
        {
          id: "a0I000000000011AAA",
          title: "Cloud Zero Trust",
          status: "Disponible",
          supervisorName: "Prof Nadia",
          specialty: "Security",
          description: "Secure cloud workloads.",
          objectives: "Implement IAM",
          technologies: "Kubernetes, Go"
        }
      ],
      myProposals: []
    });
    await flushPromises();

    expect(
      element.shadowRoot.querySelector(
        'select[aria-label="Filter by specialty"]'
      )
    ).toBeNull();
    expect(element.shadowRoot.querySelectorAll(".sp-cat-card").length).toBe(2);
    const chips = Array.from(
      element.shadowRoot.querySelectorAll(".sp-cat-tech-chip")
    ).map((c) => c.textContent);
    expect(chips).toEqual(["Python", "PyTorch", "Kubernetes", "Go"]);

    const supervisorSelect = element.shadowRoot.querySelector(
      'select[aria-label="Filter by supervisor"]'
    );
    supervisorSelect.value = "Prof Nadia";
    supervisorSelect.dispatchEvent(new CustomEvent("change"));
    await flushPromises();

    const filteredCards = element.shadowRoot.querySelectorAll(".sp-cat-card");
    expect(filteredCards.length).toBe(1);
    expect(filteredCards[0].textContent).toContain("Cloud Zero Trust");

    filteredCards[0].querySelector(".sp-cat-btn").click();
    await flushPromises();
    expect(
      element.shadowRoot.querySelector(".sp-cat-btn-added")
    ).not.toBeNull();
  });
});
