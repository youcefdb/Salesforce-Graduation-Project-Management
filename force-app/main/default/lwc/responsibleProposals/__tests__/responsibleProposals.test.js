import { createElement } from "@lwc/engine-dom";
import ResponsibleProposals from "c/responsibleProposals";
import getProposalsAndCatalogue from "@salesforce/apex/ResponsiblePortalController.getProposalsAndCatalogue";
import toutesPropositions from "@salesforce/apex/PropositionSujetController.toutesPropositions";
import responsableAccepte from "@salesforce/apex/PropositionSujetController.responsableAccepte";
import responsableRefuse from "@salesforce/apex/PropositionSujetController.responsableRefuse";
import responsableDemandeModification from "@salesforce/apex/PropositionSujetController.responsableDemandeModification";

jest.mock(
  "@salesforce/apex/ResponsiblePortalController.getProposalsAndCatalogue",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.toutesPropositions",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.responsableAccepte",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.responsableRefuse",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.responsableDemandeModification",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const MOCK_PROPOSALS = [
  {
    Id: "a0I000000000010AAA",
    Name: "Cloud Security Audit",
    Description__c: "Analyze cloud posture.",
    Objectifs_du_sujet__c: "Reduce misconfigurations",
    Technologies_utilisees__c: "AWS, Terraform",
    Specialite__c: "Security",
    Date_de_proposition__c: "2026-12-15",
    Statut__c: "En attente",
    Validation_Encadrant__c: "Approuvé",
    D_cision_responsable__c: "En attente",
    Etudiant_proposant__r: { Name: "Ali Ben" },
    Encadrant__r: { Name: "Prof Karim" }
  }
];

async function flushPromises() {
  await Promise.resolve();
  await Promise.resolve();
  await Promise.resolve();
}

describe("c-responsible-proposals", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("loads individual proposals from PropositionSujetController into Pending Review and accepts via modal", async () => {
    toutesPropositions.mockResolvedValue(MOCK_PROPOSALS);
    responsableAccepte.mockResolvedValue({ ok: true });

    const element = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element);
    getProposalsAndCatalogue.emit({ catalogueSubjects: [], warnings: [] });
    await flushPromises();

    const items = element.shadowRoot.querySelectorAll(".rp-item");
    expect(items.length).toBe(1);
    expect(items[0].textContent).toContain("Cloud Security Audit");
    expect(items[0].textContent).toContain("Teacher: Approuvé");
    expect(items[0].textContent).toContain("Responsible: En attente");

    element.shadowRoot.querySelector(".rp-btn-secondary").click();
    await flushPromises();

    expect(element.shadowRoot.querySelector('[role="dialog"]')).not.toBeNull();
    element.shadowRoot.querySelector(".rp-btn-primary").click();
    await flushPromises();

    expect(responsableAccepte).toHaveBeenCalledWith({
      sujetId: "a0I000000000010AAA"
    });
    expect(
      element.shadowRoot.querySelector(".rp-banner-success-text").textContent
    ).toContain("Proposal decision saved");
  });

  it("requires comment for Reject/Modify and calls responsableRefuse and responsableDemandeModification", async () => {
    toutesPropositions.mockResolvedValue(MOCK_PROPOSALS);
    responsableRefuse.mockResolvedValue({ ok: true });
    responsableDemandeModification.mockResolvedValue({ ok: true });

    const element = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element);
    getProposalsAndCatalogue.emit({ catalogueSubjects: [], warnings: [] });
    await flushPromises();

    element.shadowRoot.querySelector(".rp-btn-secondary").click();
    await flushPromises();

    const combo = element.shadowRoot.querySelector("lightning-combobox");
    combo.value = "Refusé";
    combo.dispatchEvent(new CustomEvent("change", { detail: { value: "Refusé" } }));
    await flushPromises();

    // Missing comment -> inline error
    element.shadowRoot.querySelector(".rp-btn-primary").click();
    await flushPromises();
    expect(element.shadowRoot.querySelector(".rp-modal-error")).not.toBeNull();
    expect(responsableRefuse).not.toHaveBeenCalled();

    const textarea = element.shadowRoot.querySelector("lightning-textarea");
    textarea.value = "Out of scope";
    textarea.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Out of scope" } })
    );
    element.shadowRoot.querySelector(".rp-btn-primary").click();
    await flushPromises();
    expect(responsableRefuse).toHaveBeenCalledWith({
      sujetId: "a0I000000000010AAA",
      motif: "Out of scope"
    });

    // Reopen and request modification
    element.shadowRoot.querySelector(".rp-btn-secondary").click();
    await flushPromises();
    const combo2 = element.shadowRoot.querySelector("lightning-combobox");
    combo2.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Modification demandée" } })
    );
    const textarea2 = element.shadowRoot.querySelector("lightning-textarea");
    textarea2.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Clarify scope" } })
    );
    element.shadowRoot.querySelector(".rp-btn-primary").click();
    await flushPromises();
    expect(responsableDemandeModification).toHaveBeenCalledWith({
      sujetId: "a0I000000000010AAA",
      commentaire: "Clarify scope"
    });
  });
});
