import { createElement } from "@lwc/engine-dom";
import MyPfeSubjects from "c/myPfeSubjects";
import getMySubjects from "@salesforce/apex/MyPFESubjectsController.getMySubjects";
import getResponsibleTracksByUserIds from "@salesforce/apex/MyPFESubjectsController.getResponsibleTracksByUserIds";
import updateMySubject from "@salesforce/apex/MyPFESubjectsController.updateMySubject";
import archiveMySubject from "@salesforce/apex/MyPFESubjectsController.archiveMySubject";
import deleteMySubject from "@salesforce/apex/MyPFESubjectsController.deleteMySubject";

jest.mock(
  "@salesforce/apex/MyPFESubjectsController.getMySubjects",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/MyPFESubjectsController.getResponsibleTracksByUserIds",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/MyPFESubjectsController.updateMySubject",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/MyPFESubjectsController.archiveMySubject",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/MyPFESubjectsController.deleteMySubject",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const MOCK_SUBJECTS = [
  {
    Id: "a05000000000001AAA",
    Name: "AI-Based PFE Recommendation Engine",
    Description__c: "Build a recommendation system for graduation projects.",
    Specialite__c: "AI",
    Objectifs_du_sujet__c: "Improve student&#39;s matching",
    Technologies_utilisees__c: "Python, LWC, Apex",
    Date_de_proposition__c: "2026-03-10",
    Statut__c: "Disponible"
  },
  {
    Id: "a05000000000002AAA",
    Name: "Cloud Native ERP",
    Description__c: "Microservices ERP architecture.",
    Specialite__c: "Software Engineering",
    Objectifs_du_sujet__c: "Scalable deployment",
    Technologies_utilisees__c: "Kubernetes, Go",
    Date_de_proposition__c: "2026-03-15",
    Statut__c: "Disponible"
  }
];

describe("c-my-pfe-subjects", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("renders page header, Propose New Subject button, 1 stat card, search input, and empty state", async () => {
    getMySubjects.mockResolvedValue([]);
    const element = createElement("c-my-pfe-subjects", {
      is: MyPfeSubjects
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector(".mp-page-title").textContent).toBe(
      "My PFE Subjects"
    );
    expect(element.shadowRoot.querySelector(".pg-create-btn")).not.toBeNull();
    expect(element.shadowRoot.querySelectorAll(".pg-stat-card").length).toBe(1);
    expect(
      element.shadowRoot.querySelector('input[type="search"]')
    ).not.toBeNull();
    expect(
      element.shadowRoot.querySelector('select[aria-label="Filter by status"]')
    ).toBeNull();
    expect(
      element.shadowRoot.querySelector(
        'select[aria-label="Filter by academic year"]'
      )
    ).toBeNull();
    expect(
      element.shadowRoot.querySelector(".pg-empty-title").textContent
    ).toBe("No PFE subjects yet");
  });

  it("renders published subjects, decodes HTML entities, filters by search term, and handles Archive/Delete without Edit", async () => {
    getMySubjects.mockResolvedValue(MOCK_SUBJECTS);
    archiveMySubject.mockResolvedValue();
    deleteMySubject.mockResolvedValue();

    const element = createElement("c-my-pfe-subjects", {
      is: MyPfeSubjects
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();

    const cards = element.shadowRoot.querySelectorAll(".pg-proposal-card");
    expect(cards.length).toBe(2);
    expect(cards[0].querySelector(".mp-badge-success").textContent).toBe(
      "Published"
    );
    expect(cards[0].textContent).toContain("Improve student's matching");
    expect(
      cards[0].querySelector(".pg-subject-actions .pg-btn-primary")
    ).toBeNull();
    expect(cards[0].querySelector(".pg-btn-warning")).not.toBeNull();
    expect(cards[0].querySelector(".pg-btn-danger")).not.toBeNull();

    // Archive modal
    cards[0].querySelector(".pg-btn-warning").click();
    await Promise.resolve();
    expect(
      element.shadowRoot.querySelector(".pg-modal-wrapper .pg-modal-title")
        .textContent
    ).toBe("Archive Subject");
    element.shadowRoot
      .querySelector(".pg-modal-card-sm .pg-modal-footer .pg-btn-primary")
      .click();
    await Promise.resolve();
    expect(archiveMySubject).toHaveBeenCalledWith({
      subjectId: "a05000000000001AAA"
    });
    await Promise.resolve();
    await Promise.resolve();
    await Promise.resolve();

    // Delete modal
    cards[1].querySelector(".pg-btn-danger").click();
    await Promise.resolve();
    expect(
      element.shadowRoot.querySelector(".pg-modal-wrapper .pg-modal-title")
        .textContent
    ).toBe("Permanently Delete Subject");
    element.shadowRoot
      .querySelector(".pg-modal-card-sm .pg-modal-footer .pg-btn-danger-solid")
      .click();
    await Promise.resolve();
    expect(deleteMySubject).toHaveBeenCalledWith({
      subjectId: "a05000000000002AAA"
    });
    await Promise.resolve();
    await Promise.resolve();
    await Promise.resolve();

    // Search filter
    const searchInput = element.shadowRoot.querySelector(
      'input[type="search"]'
    );
    searchInput.value = "Cloud Native";
    searchInput.dispatchEvent(new CustomEvent("input"));
    await Promise.resolve();

    const filteredCards =
      element.shadowRoot.querySelectorAll(".pg-proposal-card");
    expect(filteredCards.length).toBe(1);
    expect(
      filteredCards[0].querySelector(".pg-proposal-title").textContent
    ).toBe("Cloud Native ERP");
  });

  it("hides Edit for Disponible, En attente, and Refusé, but keeps Edit functional for other statuses", async () => {
    getMySubjects.mockResolvedValue([
      {
        Id: "a05000000000010AAA",
        Name: "Published Subject",
        Description__c: "Already published.",
        Specialite__c: "AI",
        Objectifs_du_sujet__c: "Obj 1",
        Technologies_utilisees__c: "Apex",
        Date_de_proposition__c: "2026-03-10",
        Statut__c: "Disponible"
      },
      {
        Id: "a05000000000011AAA",
        Name: "Under Review Subject",
        Description__c: "Waiting for responsible decision.",
        Specialite__c: "Networks",
        Objectifs_du_sujet__c: "Obj 2",
        Technologies_utilisees__c: "Python",
        Date_de_proposition__c: "2026-03-12",
        Statut__c: "En attente"
      },
      {
        Id: "a05000000000012AAA",
        Name: "Rejected Subject",
        Description__c: "Rejected by responsible.",
        Specialite__c: "Security",
        Objectifs_du_sujet__c: "Obj 3",
        Technologies_utilisees__c: "Java",
        Date_de_proposition__c: "2026-03-14",
        Statut__c: "Refusé"
      },
      {
        Id: "a05000000000013AAA",
        Name: "Modification Requested Subject",
        Description__c: "Needs revision.",
        Specialite__c: "Software Engineering",
        Objectifs_du_sujet__c: "Obj 4",
        Technologies_utilisees__c: "LWC",
        Date_de_proposition__c: "2026-03-16",
        Statut__c: "Modification demandée"
      }
    ]);
    updateMySubject.mockResolvedValue();

    const element = createElement("c-my-pfe-subjects", {
      is: MyPfeSubjects
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();

    const cards = element.shadowRoot.querySelectorAll(".pg-proposal-card");
    expect(cards.length).toBe(4);

    // 1. Disponible: Published badge, no Edit, Archive & Delete remain
    expect(cards[0].querySelector(".mp-badge-success").textContent).toBe(
      "Published"
    );
    expect(
      cards[0].querySelector(".pg-subject-actions .pg-btn-primary")
    ).toBeNull();
    expect(cards[0].querySelector(".pg-btn-warning")).not.toBeNull();
    expect(cards[0].querySelector(".pg-btn-danger")).not.toBeNull();

    // 2. En attente: En attente badge, no Edit, Archive & Delete remain
    expect(cards[1].querySelector(".mp-badge-success").textContent).toBe(
      "En attente"
    );
    expect(
      cards[1].querySelector(".pg-subject-actions .pg-btn-primary")
    ).toBeNull();
    expect(cards[1].querySelector(".pg-btn-warning")).not.toBeNull();
    expect(cards[1].querySelector(".pg-btn-danger")).not.toBeNull();

    // 3. Refusé: red final-result badge, no Edit, Archive & Delete remain
    const refusedBadge = cards[2].querySelector(".mp-badge-error");
    expect(refusedBadge).not.toBeNull();
    expect(refusedBadge.textContent).toBe("Résultat final : Refusé");
    expect(
      cards[2].querySelector(".pg-subject-actions .pg-btn-primary")
    ).toBeNull();
    expect(cards[2].querySelector(".pg-btn-warning")).not.toBeNull();
    expect(cards[2].querySelector(".pg-btn-danger")).not.toBeNull();

    // 4. Other editable status: Edit is rendered and Edit modal + save work
    expect(cards[3].querySelector(".mp-badge-success").textContent).toBe(
      "Modification demandée"
    );
    const editBtn = cards[3].querySelector(
      ".pg-subject-actions .pg-btn-primary"
    );
    expect(editBtn).not.toBeNull();
    expect(editBtn.textContent.trim()).toBe("Edit");
    expect(cards[3].querySelector(".pg-btn-warning")).not.toBeNull();
    expect(cards[3].querySelector(".pg-btn-danger")).not.toBeNull();

    editBtn.click();
    await Promise.resolve();
    expect(
      element.shadowRoot.querySelector(".pg-modal-wrapper .pg-modal-title")
        .textContent
    ).toBe("Edit PFE Subject");

    const titleInput = element.shadowRoot.querySelector(
      'input[data-field="title"]'
    );
    titleInput.value = "Updated Subject Title";
    titleInput.dispatchEvent(new CustomEvent("input"));
    await Promise.resolve();

    element.shadowRoot
      .querySelector(".pg-modal-footer .pg-btn-primary")
      .click();
    await Promise.resolve();
    await Promise.resolve();
    await Promise.resolve();

    expect(updateMySubject).toHaveBeenCalledTimes(1);
    expect(updateMySubject).toHaveBeenCalledWith({
      subjectId: "a05000000000013AAA",
      subjectTitle: "Updated Subject Title",
      description: "Needs revision.",
      objectives: "Obj 4",
      technologies: "LWC"
    });
  });

  it("opens the Flow modal when Propose New Subject is clicked", async () => {
    getMySubjects.mockResolvedValue([]);
    const element = createElement("c-my-pfe-subjects", {
      is: MyPfeSubjects
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector("lightning-flow")).toBeNull();

    element.shadowRoot.querySelector(".pg-create-btn").click();
    await Promise.resolve();

    const flowEl = element.shadowRoot.querySelector("lightning-flow");
    expect(flowEl).not.toBeNull();
    expect(flowEl.flowApiName).toBe("Proposition_Sujet_PFE_Enseignant");
  });

  it("displays complete BOTH decision details for all approval, rejection, comment, and specialty scenarios while keeping single-track cards unchanged", async () => {
    const LMD_USER_ID = "005000000000101AAA";
    const ING_USER_ID = "005000000000102AAA";

    getResponsibleTracksByUserIds.mockResolvedValue({
      [LMD_USER_ID]: "LMD",
      [ING_USER_ID]: "INGENIEUR"
    });

    getMySubjects.mockResolvedValue([
      {
        Id: "a05000000000201AAA",
        Name: "BOTH Initial",
        Description__c: "Initial state.",
        Date_de_proposition__c: "2026-04-01",
        Statut__c: "En attente",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: null,
        Specialites_INGENIEUR__c: null,
        D_cision_responsable__c: "En attente",
        Decision_Responsable_2__c: "En attente",
        Decision_prise_par__c: null,
        Commentaire_responsable__c: null,
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000202AAA",
        Name: "BOTH LMD First Approved",
        Description__c: "LMD approved first.",
        Date_de_proposition__c: "2026-04-02",
        Statut__c: "En attente",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Artificial Intelligence;Security",
        Specialites_INGENIEUR__c: "Networks",
        D_cision_responsable__c: "Accepté",
        Decision_Responsable_2__c: "En attente",
        Decision_prise_par__c: LMD_USER_ID,
        Commentaire_responsable__c:
          "[Responsable LMD]\nCommentaire : Good for LMD",
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000203AAA",
        Name: "BOTH ING First Approved",
        Description__c: "ING approved first.",
        Date_de_proposition__c: "2026-04-03",
        Statut__c: "En attente",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Software Engineering",
        Specialites_INGENIEUR__c: "Artificial Intelligence",
        D_cision_responsable__c: "Accepté",
        Decision_Responsable_2__c: "En attente",
        Decision_prise_par__c: ING_USER_ID,
        Commentaire_responsable__c:
          "[Responsable INGENIEUR]\nCommentaire : Approved by ING",
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000204AAA",
        Name: "BOTH LMD then ING Approved",
        Description__c: "Both approved LMD first.",
        Date_de_proposition__c: "2026-04-04",
        Statut__c: "Disponible",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Networks",
        Specialites_INGENIEUR__c: "Software Engineering",
        D_cision_responsable__c: "Accepté",
        Decision_Responsable_2__c: "Accepté",
        Decision_prise_par__c: LMD_USER_ID,
        Commentaire_responsable__c:
          "[Responsable LMD]\nCommentaire : LMD ok\n\n[Responsable INGENIEUR]\nCommentaire : ING ok",
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000205AAA",
        Name: "BOTH ING then LMD Approved",
        Description__c: "Both approved ING first.",
        Date_de_proposition__c: "2026-04-05",
        Statut__c: "Disponible",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Security",
        Specialites_INGENIEUR__c: "Networks",
        D_cision_responsable__c: "Accepté",
        Decision_Responsable_2__c: "Accepté",
        Decision_prise_par__c: ING_USER_ID,
        Commentaire_responsable__c:
          "[Responsable INGENIEUR]\nCommentaire : ING first\n\n[Responsable LMD]\nCommentaire : LMD second",
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000206AAA",
        Name: "BOTH LMD First Rejected",
        Description__c: "LMD rejected first.",
        Date_de_proposition__c: "2026-04-06",
        Statut__c: "Refusé",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Artificial Intelligence",
        Specialites_INGENIEUR__c: "Networks",
        D_cision_responsable__c: "Refusé",
        Decision_Responsable_2__c: "En attente",
        Decision_prise_par__c: LMD_USER_ID,
        Commentaire_responsable__c:
          "[Responsable LMD]\nCommentaire : Scope too broad",
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000207AAA",
        Name: "BOTH ING First Rejected",
        Description__c: "ING rejected first.",
        Date_de_proposition__c: "2026-04-07",
        Statut__c: "Refusé",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Software Engineering",
        Specialites_INGENIEUR__c: "Artificial Intelligence",
        D_cision_responsable__c: "Refusé",
        Decision_Responsable_2__c: "En attente",
        Decision_prise_par__c: ING_USER_ID,
        Commentaire_responsable__c:
          "[Responsable INGENIEUR]\nCommentaire : Out of ING scope",
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000208AAA",
        Name: "BOTH LMD Approved ING Rejected",
        Description__c: "Second rejected (ING).",
        Date_de_proposition__c: "2026-04-08",
        Statut__c: "Refusé",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Networks",
        Specialites_INGENIEUR__c: "Software Engineering",
        D_cision_responsable__c: "Accepté",
        Decision_Responsable_2__c: "Refusé",
        Decision_prise_par__c: LMD_USER_ID,
        Commentaire_responsable__c:
          "[Responsable LMD]\nCommentaire : Valid\n\n[Responsable INGENIEUR]\nCommentaire : Missing hardware",
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000209AAA",
        Name: "BOTH ING Approved LMD Rejected",
        Description__c: "Second rejected (LMD).",
        Date_de_proposition__c: "2026-04-09",
        Statut__c: "Refusé",
        Study_Path__c: "BOTH",
        Specialites_LMD__c: "Security",
        Specialites_INGENIEUR__c: "Artificial Intelligence",
        D_cision_responsable__c: "Accepté",
        Decision_Responsable_2__c: "Refusé",
        Decision_prise_par__c: ING_USER_ID,
        Commentaire_responsable__c:
          "[Responsable INGENIEUR]\nCommentaire : Good\n\n[Responsable LMD]\nCommentaire : Insufficient theory",
        Encadrant__r: { Name: "Prof. Amine" }
      },
      {
        Id: "a05000000000210AAA",
        Name: "LMD Only Subject",
        Description__c: "Only LMD.",
        Specialite__c: "Security",
        Date_de_proposition__c: "2026-04-10",
        Statut__c: "En attente",
        Study_Path__c: "LMD"
      },
      {
        Id: "a05000000000211AAA",
        Name: "ING Only Subject",
        Description__c: "Only ING.",
        Specialite__c: "Networks",
        Date_de_proposition__c: "2026-04-11",
        Statut__c: "Disponible",
        Study_Path__c: "INGENIEUR"
      }
    ]);

    const element = createElement("c-my-pfe-subjects", {
      is: MyPfeSubjects
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();
    await Promise.resolve();

    const cards = element.shadowRoot.querySelectorAll(".pg-proposal-card");
    expect(cards.length).toBe(11);

    const assertTimelineSteps = (card, expected) => {
      const items = card.querySelectorAll(".pg-timeline-item");
      expect(items.length).toBe(2);
      expected.forEach((exp, idx) => {
        expect(
          items[idx].querySelector(".pg-timeline-circle").textContent
        ).toBe(String(idx + 1));
        expect(items[idx].querySelector(".pg-timeline-track").textContent).toBe(
          exp.track
        );
        expect(items[idx].querySelector(".mp-badge").textContent).toBe(
          exp.decision
        );
      });
      expect(card.textContent).not.toContain("1st Decision:");
      expect(card.textContent).not.toContain("2nd Decision:");
      expect(card.textContent).not.toContain("1st Responsible:");
      expect(card.textContent).not.toContain("2nd Responsible:");
      expect(card.textContent).not.toContain(
        "Second Responsible Rejected — Subject Refusé"
      );
      expect(card.textContent).not.toContain(
        "1st Approval Recorded — Awaiting 2nd Responsible"
      );
      expect(card.textContent).not.toContain(
        "Both Approvals Completed — Subject Published"
      );
      expect(card.textContent).not.toContain(
        "Subject Rejected by First Responsible"
      );
    };

    // 1. BOTH initial state + empty comments + null specialties
    const c0 = cards[0];
    expect(c0.textContent).toContain("Teacher: Prof. Amine");
    expect(c0.textContent).toContain("Study Path: BOTH");
    expect(c0.textContent).toContain("Responsible Review");
    assertTimelineSteps(c0, [
      { track: "LMD", decision: "En attente" },
      { track: "INGENIEUR", decision: "En attente" }
    ]);
    expect(c0.querySelector(".pg-proposal-header .mp-badge").textContent).toBe(
      "En attente"
    );
    expect(c0.querySelector(".pg-both-comments")).toBeNull();
    expect(c0.querySelector(".pg-both-specialties").textContent).toContain(
      "LMD:—"
    );
    expect(c0.querySelector(".pg-both-specialties").textContent).toContain(
      "INGENIEUR:—"
    );

    // 2. LMD first approval
    const c1 = cards[1];
    assertTimelineSteps(c1, [
      { track: "LMD", decision: "Accepté" },
      { track: "INGENIEUR", decision: "En attente" }
    ]);
    expect(c1.querySelector(".pg-proposal-header .mp-badge").textContent).toBe(
      "En attente"
    );
    expect(c1.textContent).toContain("Artificial Intelligence;Security");
    expect(c1.textContent).toContain("Networks");
    expect(c1.querySelector(".pg-both-comment-author").textContent).toBe("LMD");
    expect(c1.querySelector(".pg-both-comment-text").textContent).toBe(
      "Good for LMD"
    );

    // 3. INGENIEUR first approval
    const c2 = cards[2];
    assertTimelineSteps(c2, [
      { track: "INGENIEUR", decision: "Accepté" },
      { track: "LMD", decision: "En attente" }
    ]);
    expect(c2.querySelector(".pg-both-comment-author").textContent).toBe(
      "INGENIEUR"
    );
    expect(c2.querySelector(".pg-both-comment-text").textContent).toBe(
      "Approved by ING"
    );

    // 4. LMD -> INGENIEUR both approvals
    const c3 = cards[3];
    assertTimelineSteps(c3, [
      { track: "LMD", decision: "Accepté" },
      { track: "INGENIEUR", decision: "Accepté" }
    ]);
    expect(c3.querySelector(".pg-proposal-header .mp-badge").textContent).toBe(
      "Published"
    );
    const c3Authors = Array.from(
      c3.querySelectorAll(".pg-both-comment-author")
    ).map((el) => el.textContent);
    const c3Texts = Array.from(
      c3.querySelectorAll(".pg-both-comment-text")
    ).map((el) => el.textContent);
    expect(c3Authors).toEqual(["LMD", "INGENIEUR"]);
    expect(c3Texts).toEqual(["LMD ok", "ING ok"]);

    // 5. INGENIEUR -> LMD both approvals
    const c4 = cards[4];
    assertTimelineSteps(c4, [
      { track: "INGENIEUR", decision: "Accepté" },
      { track: "LMD", decision: "Accepté" }
    ]);
    expect(c4.querySelector(".pg-proposal-header .mp-badge").textContent).toBe(
      "Published"
    );

    // 6. LMD first rejection
    const c5 = cards[5];
    assertTimelineSteps(c5, [
      { track: "LMD", decision: "Refusé" },
      { track: "INGENIEUR", decision: "En attente" }
    ]);
    const c5HeaderBadge = c5.querySelector(".pg-proposal-header .mp-badge");
    expect(c5HeaderBadge.classList.contains("mp-badge-error")).toBe(true);
    expect(c5HeaderBadge.textContent).toBe("Résultat final : Refusé");

    // 7. INGENIEUR first rejection
    const c6 = cards[6];
    assertTimelineSteps(c6, [
      { track: "INGENIEUR", decision: "Refusé" },
      { track: "LMD", decision: "En attente" }
    ]);
    const c6HeaderBadge = c6.querySelector(".pg-proposal-header .mp-badge");
    expect(c6HeaderBadge.classList.contains("mp-badge-error")).toBe(true);
    expect(c6HeaderBadge.textContent).toBe("Résultat final : Refusé");

    // 8. LMD approval followed by INGENIEUR rejection
    const c7 = cards[7];
    assertTimelineSteps(c7, [
      { track: "LMD", decision: "Accepté" },
      { track: "INGENIEUR", decision: "Refusé" }
    ]);
    const c7HeaderBadge = c7.querySelector(".pg-proposal-header .mp-badge");
    expect(c7HeaderBadge.classList.contains("mp-badge-error")).toBe(true);
    expect(c7HeaderBadge.textContent).toBe("Résultat final : Refusé");
    expect(c7.textContent).toContain("Missing hardware");

    // 9. INGENIEUR approval followed by LMD rejection
    const c8 = cards[8];
    assertTimelineSteps(c8, [
      { track: "INGENIEUR", decision: "Accepté" },
      { track: "LMD", decision: "Refusé" }
    ]);
    const c8HeaderBadge = c8.querySelector(".pg-proposal-header .mp-badge");
    expect(c8HeaderBadge.classList.contains("mp-badge-error")).toBe(true);
    expect(c8HeaderBadge.textContent).toBe("Résultat final : Refusé");
    expect(c8.textContent).toContain("Insufficient theory");

    // 14 & 15. LMD-only & INGENIEUR-only UI unchanged
    expect(cards[9].querySelector(".pg-both-review-box")).toBeNull();
    expect(cards[9].textContent).toContain("Specialty: Security");
    expect(cards[10].querySelector(".pg-both-review-box")).toBeNull();
    expect(cards[10].textContent).toContain("Specialty: Networks");
  });
});
