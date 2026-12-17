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

  it("renders Create Subject Proposal form and submits creerProposition", async () => {
    etudiantDashboard.mockResolvedValue({
      ok: true,
      propositionActive: null,
      pfeActif: null
    });
    listeEnseignants.mockResolvedValue([
      { Id: "a02000000000001AAA", Name: "Prof Karim", Grade__c: "MCA" }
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

    const titleInput = element.shadowRoot.querySelector("lightning-input");
    titleInput.dispatchEvent(
      new CustomEvent("change", { detail: { value: "New AI Subject" } })
    );
    const supervisorCombo =
      element.shadowRoot.querySelector("lightning-combobox");
    supervisorCombo.dispatchEvent(
      new CustomEvent("change", { detail: { value: "a02000000000001AAA" } })
    );
    await flushPromises();

    element.shadowRoot
      .querySelector(".sp-create-modal-footer .pg-btn-primary")
      .click();
    await flushPromises();

    expect(creerProposition).toHaveBeenCalledWith(
      expect.objectContaining({
        titre: "New AI Subject",
        enseignantId: "a02000000000001AAA"
      })
    );
    expect(element.shadowRoot.querySelector('[role="dialog"]')).toBeNull();
    expect(
      element.shadowRoot.querySelector(".sp-feedback-success-text").textContent
    ).toContain("submitted successfully");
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

    expect(element.shadowRoot.querySelector(".sp-action-warning")).not.toBeNull();
    expect(element.shadowRoot.querySelector(".sp-action-danger")).not.toBeNull();

    // Resubmit modified proposal
    element.shadowRoot.querySelector(".sp-action-warning .pg-btn-primary").click();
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
    element.shadowRoot.querySelector(".sp-action-danger .pg-btn-primary").click();
    await flushPromises();
    expect(changerEnseignant).toHaveBeenCalledWith({
      sujetId: "a0I000000000002AAA",
      nouvelEnseignantId: "a02000000000002AAA"
    });
  });
});
