import { createElement } from "@lwc/engine-dom";
import TeacherSupervisionRequests from "c/teacherSupervisionRequests";
import demandesEnseignant from "@salesforce/apex/PropositionSujetController.demandesEnseignant";
import enseignantAccepte from "@salesforce/apex/PropositionSujetController.enseignantAccepte";
import enseignantRefuse from "@salesforce/apex/PropositionSujetController.enseignantRefuse";

jest.mock(
  "@salesforce/apex/PropositionSujetController.demandesEnseignant",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.enseignantAccepte",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/PropositionSujetController.enseignantRefuse",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const MOCK_REQUESTS = [
  {
    Id: "a0I000000000001AAA",
    Name: "Smart PFE Matching",
    Description__c: "Use ML to match students and subjects.",
    Objectifs_du_sujet__c: "Improve matching accuracy",
    Technologies_utilisees__c: "Python, Apex",
    Specialite__c: "Artificial Intelligence",
    Date_de_proposition__c: "2026-12-15",
    Statut__c: "En attente",
    Validation_Encadrant__c: "En attente",
    D_cision_responsable__c: "En attente",
    Etudiant_proposant__r: { Name: "Ali Ben" }
  }
];

async function flushPromises() {
  await Promise.resolve();
  await Promise.resolve();
  await Promise.resolve();
}

describe("c-teacher-supervision-requests", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("renders requests with Accept and Refuse only (no Request Modification) and accepts a request", async () => {
    demandesEnseignant.mockResolvedValue(MOCK_REQUESTS);
    enseignantAccepte.mockResolvedValue({ ok: true });

    const element = createElement("c-teacher-supervision-requests", {
      is: TeacherSupervisionRequests
    });
    document.body.appendChild(element);
    await flushPromises();

    const cards = element.shadowRoot.querySelectorAll(".tsr-card");
    expect(cards.length).toBe(1);
    expect(cards[0].textContent).toContain("Smart PFE Matching");
    expect(cards[0].textContent).toContain("Ali Ben");

    const buttons = Array.from(
      element.shadowRoot.querySelectorAll(".tsr-actions button")
    );
    expect(buttons.map((b) => b.textContent.trim())).toEqual([
      "Refuse",
      "Accept"
    ]);

    buttons[1].click();
    await flushPromises();

    expect(enseignantAccepte).toHaveBeenCalledWith({
      sujetId: "a0I000000000001AAA"
    });
    expect(
      element.shadowRoot.querySelector(".tsr-banner-success-text").textContent
    ).toContain("Supervision request accepted.");
  });

  it("opens refusal modal and calls enseignantRefuse", async () => {
    demandesEnseignant.mockResolvedValue(MOCK_REQUESTS);
    enseignantRefuse.mockResolvedValue({ ok: true });

    const element = createElement("c-teacher-supervision-requests", {
      is: TeacherSupervisionRequests
    });
    document.body.appendChild(element);
    await flushPromises();

    const refuseBtn = element.shadowRoot.querySelector(".tsr-btn-secondary");
    refuseBtn.click();
    await flushPromises();

    const modal = element.shadowRoot.querySelector('[role="dialog"]');
    expect(modal).not.toBeNull();

    const confirmBtn = element.shadowRoot.querySelector(".tsr-btn-danger");
    confirmBtn.click();
    await flushPromises();

    expect(enseignantRefuse).toHaveBeenCalledWith({
      sujetId: "a0I000000000001AAA",
      commentaire: ""
    });
    expect(
      element.shadowRoot.querySelector(".tsr-banner-success-text").textContent
    ).toContain("Supervision request refused.");
  });
});
