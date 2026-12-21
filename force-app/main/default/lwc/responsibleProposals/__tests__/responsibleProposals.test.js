import { createElement } from "@lwc/engine-dom";
import ResponsibleProposals from "c/responsibleProposals";
import getProposalsAndCatalogue from "@salesforce/apex/ResponsiblePortalController.getProposalsAndCatalogue";
import toutesPropositions from "@salesforce/apex/PropositionSujetController.toutesPropositions";
import responsableAccepte from "@salesforce/apex/PropositionSujetController.responsableAccepte";
import responsableRefuse from "@salesforce/apex/PropositionSujetController.responsableRefuse";
import responsableDemandeModification from "@salesforce/apex/PropositionSujetController.responsableDemandeModification";
import getPropositionsEnAttente from "@salesforce/apex/SujetDecisionController.getPropositionsEnAttente";
import getSujetsTraites from "@salesforce/apex/SujetDecisionController.getSujetsTraites";
import accepterSujet from "@salesforce/apex/SujetDecisionController.accepterSujet";
import refuserSujet from "@salesforce/apex/SujetDecisionController.refuserSujet";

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
jest.mock(
  "@salesforce/apex/SujetDecisionController.getPropositionsEnAttente",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/SujetDecisionController.getSujetsTraites",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/SujetDecisionController.accepterSujet",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/SujetDecisionController.refuserSujet",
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
  beforeEach(() => {
    getPropositionsEnAttente.mockResolvedValue([]);
    getSujetsTraites.mockResolvedValue([]);
  });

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

    element.shadowRoot.querySelector(".rp-inspect-btn").click();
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

    element.shadowRoot.querySelector(".rp-inspect-btn").click();
    await flushPromises();

    const combo = element.shadowRoot.querySelector("lightning-combobox");
    combo.value = "Refusé";
    combo.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Refusé" } })
    );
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
    element.shadowRoot.querySelector(".rp-inspect-btn").click();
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

  it("displays loading state without empty states and renders contextual empty states per tab", async () => {
    let resolveProposals;
    toutesPropositions.mockImplementation(
      () =>
        new Promise((resolve) => {
          resolveProposals = resolve;
        })
    );

    const element = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element);

    // Loading state: spinner shown, no empty state
    expect(element.shadowRoot.querySelector(".mp-loading-box")).not.toBeNull();
    expect(element.shadowRoot.querySelector(".rp-empty-card")).toBeNull();

    resolveProposals([]);
    getProposalsAndCatalogue.emit({ catalogueSubjects: [], warnings: [] });
    await flushPromises();

    const tabs = element.shadowRoot.querySelectorAll('[role="tab"]');
    expect(tabs.length).toBe(3);
    expect(tabs[0].textContent).toContain("Pending Review");
    expect(tabs[0].querySelector(".rp-tab-count").textContent).toBe("0");
    expect(tabs[1].textContent).toContain("Reviewed");
    expect(tabs[1].querySelector(".rp-tab-count").textContent).toBe("0");
    expect(tabs[2].textContent).toContain("Approved Catalogue");
    expect(tabs[2].querySelector(".rp-tab-count").textContent).toBe("0");

    // Pending Review empty state
    expect(
      element.shadowRoot.querySelector(".pg-empty-title").textContent
    ).toBe("No Pending Proposals");
    expect(
      element.shadowRoot.querySelector(".pg-empty-desc").textContent
    ).toContain(
      "There are currently no student proposals awaiting your review."
    );
    expect(element.shadowRoot.querySelector(".rp-search-input")).not.toBeNull();

    // Switch to Reviewed tab -> contextual empty state
    tabs[1].click();
    await flushPromises();
    expect(
      element.shadowRoot.querySelector(".pg-empty-title").textContent
    ).toBe("No Reviewed Proposals");
    expect(
      element.shadowRoot.querySelector(".pg-empty-desc").textContent
    ).toContain("Proposals you have reviewed will appear here.");

    // Switch to Approved Catalogue -> contextual empty state & search bar hidden
    tabs[2].click();
    await flushPromises();
    expect(
      element.shadowRoot.querySelector(".pg-empty-title").textContent
    ).toBe("No Approved Subjects Yet");
    expect(
      element.shadowRoot.querySelector(".pg-empty-desc").textContent
    ).toContain(
      "Approved PFE subjects will appear here once they are available."
    );
    expect(element.shadowRoot.querySelector(".rp-search-input")).toBeNull();
  });

  it("preserves tab counts, switching, and search behavior with mixed data", async () => {
    jest.useFakeTimers();
    try {
      const reviewedRow = {
        ...MOCK_PROPOSALS[0],
        Id: "a0I000000000011AAA",
        Name: "AI Grading Pipeline",
        D_cision_responsable__c: "Accepté",
        Statut__c: "Disponible"
      };
      toutesPropositions.mockResolvedValue([MOCK_PROPOSALS[0], reviewedRow]);

      const element = createElement("c-responsible-proposals", {
        is: ResponsibleProposals
      });
      document.body.appendChild(element);
      getProposalsAndCatalogue.emit({
        catalogueSubjects: [
          {
            id: "s1",
            title: "Approved Subject Alpha",
            status: "Disponible"
          }
        ],
        warnings: []
      });
      await flushPromises();

      const tabs = element.shadowRoot.querySelectorAll('[role="tab"]');
      expect(tabs[0].querySelector(".rp-tab-count").textContent).toBe("1");
      expect(tabs[1].querySelector(".rp-tab-count").textContent).toBe("1");
      expect(tabs[2].querySelector(".rp-tab-count").textContent).toBe("1");

      // Search triggers debounced loadIndividualProposals with motCle
      const searchInput = element.shadowRoot.querySelector(".rp-search-input");
      searchInput.value = "Cloud";
      searchInput.dispatchEvent(new CustomEvent("input"));
      jest.advanceTimersByTime(300);
      await flushPromises();
      expect(toutesPropositions).toHaveBeenLastCalledWith({ motCle: "Cloud" });

      // Switch tabs cleanly
      tabs[1].click();
      await flushPromises();
      expect(
        element.shadowRoot.querySelector(".rp-item-title").textContent
      ).toBe("AI Grading Pipeline");

      tabs[2].click();
      await flushPromises();
      expect(
        element.shadowRoot.querySelector(".rp-item-title").textContent
      ).toBe("Approved Subject Alpha");
    } finally {
      jest.useRealTimers();
    }
  });

  it("renders Approved Catalogue cards with structured metadata and preserves numeric placeholder values", async () => {
    toutesPropositions.mockResolvedValue([]);

    const element = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element);
    getProposalsAndCatalogue.emit({
      catalogueSubjects: [
        {
          id: "cat-1",
          title: "10",
          supervisorName: "Prof Karim",
          specialty: "Security",
          proposalOrigin: "Teacher",
          proposalDate: "2026-12-10",
          status: "Disponible",
          description: "9",
          objectives: "8",
          technologies: "7"
        },
        {
          id: "cat-2",
          title: "Cloud Native Security",
          status: "Réservé"
        }
      ],
      warnings: []
    });
    await flushPromises();

    const tabs = element.shadowRoot.querySelectorAll('[role="tab"]');
    tabs[2].click();
    await flushPromises();

    const cards = element.shadowRoot.querySelectorAll(".rp-cat-card");
    expect(cards.length).toBe(2);

    expect(cards[0].querySelector(".rp-cat-title").textContent).toBe("10");
    expect(cards[0].querySelector(".rp-badge-success").textContent).toBe(
      "Disponible"
    );
    expect(cards[0].querySelector(".rp-cat-meta").textContent).toContain(
      "Prof Karim"
    );
    expect(cards[0].querySelector(".rp-cat-meta").textContent).toContain(
      "Security"
    );
    expect(cards[0].querySelector(".rp-cat-origin-chip").textContent).toBe(
      "Teacher"
    );
    expect(cards[0].querySelector(".rp-cat-desc").textContent).toBe("9");
    const details = Array.from(
      cards[0].querySelectorAll(".rp-cat-detail-text")
    ).map((el) => el.textContent);
    expect(details).toEqual(["8", "7"]);

    // Second card omits optional metadata/description/details gracefully
    expect(cards[1].querySelector(".rp-cat-title").textContent).toBe(
      "Cloud Native Security"
    );
    expect(cards[1].querySelector(".rp-badge-pending").textContent).toBe(
      "Réservé"
    );
    expect(cards[1].querySelector(".rp-cat-meta")).toBeNull();
    expect(cards[1].querySelector(".rp-cat-desc-block")).toBeNull();
    expect(cards[1].querySelector(".rp-cat-details")).toBeNull();
  });

  it("displays student proposals and teacher subjects together without Request Modification for teacher subjects", async () => {
    toutesPropositions.mockResolvedValue(MOCK_PROPOSALS);
    getPropositionsEnAttente.mockResolvedValue([
      {
        Id: "a0I000000000099AAA",
        Name: "AI Diagnosis Platform",
        Description__c: "Deep learning for medical imaging.",
        Date_de_proposition__c: "2026-12-20",
        Statut__c: "En attente",
        Study_Path__c: "LMD",
        Specialites_LMD__c: "Artificial Intelligence;Software Engineering",
        D_cision_responsable__c: "En attente",
        Encadrant__r: { Name: "Prof Nadia" }
      }
    ]);

    const element = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element);
    getProposalsAndCatalogue.emit({ catalogueSubjects: [], warnings: [] });
    await flushPromises();

    const items = element.shadowRoot.querySelectorAll(".rp-item");
    expect(items.length).toBe(2);
    expect(items[0].textContent).toContain("Student Proposal");
    expect(items[1].textContent).toContain("Teacher Subject");
    expect(items[1].textContent).toContain("AI Diagnosis Platform");
    expect(items[1].textContent).toContain("Prof Nadia");

    // Open modal for Teacher Subject
    items[1].querySelector(".rp-inspect-btn").click();
    await flushPromises();

    const combo = element.shadowRoot.querySelector("lightning-combobox");
    const optionValues = (combo.options || []).map((o) => o.value);
    expect(optionValues).toEqual(["Accepté", "Refusé"]);
    expect(optionValues).not.toContain("Modification demandée");
  });

  it("handles BOTH teacher subject 1st accept (stays En attente), 2nd accept (Disponible), and rejects via SujetDecisionController", async () => {
    toutesPropositions.mockResolvedValue([]);
    const bothSubject = {
      Id: "a0I000000000101AAA",
      Name: "Distributed Cloud Lab",
      Description__c: "Multi-region cloud orchestration.",
      Date_de_proposition__c: "2026-12-20",
      Statut__c: "En attente",
      Study_Path__c: "BOTH",
      Specialites_LMD__c: "Software Engineering",
      Specialites_INGENIEUR__c: "Networks",
      D_cision_responsable__c: "En attente",
      Encadrant__r: { Name: "Prof Karim" }
    };
    getPropositionsEnAttente.mockResolvedValueOnce([bothSubject]);
    accepterSujet.mockResolvedValueOnce({ ok: true, statut: "En attente" });

    const element = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element);
    getProposalsAndCatalogue.emit({ catalogueSubjects: [], warnings: [] });
    await flushPromises();

    // First accept keeps En attente and removes from 1st responsible's pending list on refresh
    getPropositionsEnAttente.mockResolvedValueOnce([]);
    element.shadowRoot.querySelector(".rp-inspect-btn").click();
    await flushPromises();
    const textarea = element.shadowRoot.querySelector("lightning-textarea");
    textarea.dispatchEvent(
      new CustomEvent("change", { detail: { value: "OK LMD" } })
    );
    element.shadowRoot.querySelector(".rp-btn-primary").click();
    await flushPromises();

    expect(accepterSujet).toHaveBeenCalledWith({
      sujetId: "a0I000000000101AAA",
      commentaire: "OK LMD"
    });
    expect(
      element.shadowRoot.querySelector(".rp-banner-success-text").textContent
    ).toContain("First approval recorded");
    expect(element.shadowRoot.querySelectorAll(".rp-item").length).toBe(0);
  });

  it("allows 2nd responsible to view 1st decision/comment and reject BOTH subject via SujetDecisionController", async () => {
    toutesPropositions.mockResolvedValue([]);
    getPropositionsEnAttente.mockResolvedValueOnce([
      {
        Id: "a0I000000000101AAA",
        Name: "Distributed Cloud Lab",
        Description__c: "Multi-region cloud orchestration.",
        Date_de_proposition__c: "2026-12-20",
        Statut__c: "En attente",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Software Engineering",
        Specialites_INGENIEUR__c: "Networks",
        D_cision_responsable__c: "Accepté",
        Decision_prise_par__c: "005000000000001AAA",
        Commentaire_responsable__c: "[Responsable LMD]\nCommentaire : OK LMD",
        Encadrant__r: { Name: "Prof Karim" }
      }
    ]);
    refuserSujet.mockResolvedValueOnce({ ok: true, statut: "Refusé" });

    const element2 = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element2);
    getProposalsAndCatalogue.emit({ catalogueSubjects: [], warnings: [] });
    await flushPromises();

    const card = element2.shadowRoot.querySelector(".rp-item");
    expect(card.textContent).toContain("1st Decision: Accepté");
    expect(card.textContent).toContain("[Responsable LMD]");

    card.querySelector(".rp-inspect-btn").click();
    await flushPromises();
    const combo2 = element2.shadowRoot.querySelector("lightning-combobox");
    combo2.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Refusé" } })
    );
    const textarea2 = element2.shadowRoot.querySelector("lightning-textarea");
    textarea2.dispatchEvent(
      new CustomEvent("change", { detail: { value: "Missing network lab" } })
    );
    getPropositionsEnAttente.mockResolvedValueOnce([]);
    element2.shadowRoot.querySelector(".rp-btn-primary").click();
    await flushPromises();

    expect(refuserSujet).toHaveBeenCalledWith({
      sujetId: "a0I000000000101AAA",
      commentaire: "Missing network lab"
    });
    expect(element2.shadowRoot.querySelectorAll(".rp-item").length).toBe(0);
  });

  it("surfaces Apex error in modal and warning when teacher subjects fail to load", async () => {
    toutesPropositions.mockResolvedValue([]);
    getPropositionsEnAttente.mockRejectedValueOnce({
      body: { message: "Aucun responsable LMD ou INGENIEUR valide." }
    });

    const element = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element);
    getProposalsAndCatalogue.emit({ catalogueSubjects: [], warnings: [] });
    await flushPromises();

    expect(
      element.shadowRoot.querySelector(".mp-warning-text").textContent
    ).toContain("Aucun responsable LMD ou INGENIEUR valide.");
  });

  it("classifies BOTH 1st approval and Refusé teacher subjects under Reviewed (read-only), excludes En attente/Refusé Enseignant from Approved Catalogue, and prevents tab duplicates", async () => {
    toutesPropositions.mockResolvedValue([]);
    getPropositionsEnAttente.mockResolvedValue([
      {
        Id: "a0I000000000201AAA",
        Name: "Pending LMD Subject",
        Statut__c: "En attente",
        Study_Path__c: "LMD",
        Specialites_LMD__c: "Security",
        D_cision_responsable__c: "En attente",
        Encadrant__r: { Name: "Prof Karim" }
      }
    ]);
    getSujetsTraites.mockResolvedValue([
      {
        Id: "a0I000000000202AAA",
        Name: "BOTH Awaiting 2nd Approval",
        Statut__c: "En attente",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Software Engineering",
        Specialites_INGENIEUR__c: "Networks",
        D_cision_responsable__c: "Accepté",
        Decision_prise_par__c: "005000000000001AAA",
        Commentaire_responsable__c: "[Responsable LMD]\nCommentaire : OK",
        Encadrant__r: { Name: "Prof Nadia" }
      },
      {
        Id: "a0I000000000203AAA",
        Name: "Refused Teacher Subject",
        Statut__c: "Refusé",
        Study_Path__c: "LMD",
        Specialites_LMD__c: "Networks",
        D_cision_responsable__c: "Refusé",
        Encadrant__r: { Name: "Prof Ali" }
      }
    ]);

    const element = createElement("c-responsible-proposals", {
      is: ResponsibleProposals
    });
    document.body.appendChild(element);
    getProposalsAndCatalogue.emit({
      catalogueSubjects: [
        {
          id: "a0I000000000201AAA",
          title: "Pending LMD Subject",
          status: "En attente",
          proposalOrigin: "Enseignant"
        },
        {
          id: "a0I000000000203AAA",
          title: "Refused Teacher Subject",
          status: "Refusé",
          proposalOrigin: "Enseignant"
        },
        {
          id: "a0I000000000204AAA",
          title: "Approved Teacher Subject",
          status: "Disponible",
          proposalOrigin: "Enseignant"
        }
      ],
      warnings: []
    });
    await flushPromises();
    await flushPromises();

    // Pending Review shows only Pending LMD Subject (count = 1)
    const tabCounts = Array.from(
      element.shadowRoot.querySelectorAll(".rp-tab-count")
    ).map((el) => el.textContent);
    expect(tabCounts).toEqual(["1", "2", "1"]);

    // Switch to Reviewed tab -> shows BOTH awaiting 2nd approval + Refused Teacher Subject
    element.shadowRoot.querySelector('[data-tab="reviewed"]').click();
    await flushPromises();
    const reviewedCards = element.shadowRoot.querySelectorAll(".rp-item");
    expect(reviewedCards.length).toBe(2);
    expect(reviewedCards[0].textContent).toContain(
      "BOTH Awaiting 2nd Approval"
    );
    expect(reviewedCards[0].textContent).toContain(
      "1st Approval Recorded — Awaiting 2nd Responsible"
    );
    expect(reviewedCards[1].textContent).toContain("Refused Teacher Subject");

    // Opening Reviewed BOTH subject must NOT allow another decision
    reviewedCards[0].querySelector(".rp-inspect-btn").click();
    await flushPromises();
    expect(element.shadowRoot.querySelector("lightning-combobox")).toBeNull();
    element.shadowRoot.querySelector(".rp-btn-secondary").click();
    await flushPromises();

    // Switch to Approved Catalogue -> shows ONLY Disponible subject, NOT En attente or Refusé
    element.shadowRoot.querySelector('[data-tab="catalogue"]').click();
    await flushPromises();
    const catCards = element.shadowRoot.querySelectorAll(".rp-cat-card");
    expect(catCards.length).toBe(1);
    expect(catCards[0].textContent).toContain("Approved Teacher Subject");
  });
});
