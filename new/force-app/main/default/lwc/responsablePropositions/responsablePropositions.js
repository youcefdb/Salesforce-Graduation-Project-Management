import { LightningElement, track } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import toutesPropositions from "@salesforce/apex/PropositionSujetController.toutesPropositions";
import responsableAccepte from "@salesforce/apex/PropositionSujetController.responsableAccepte";
import responsableRefuse from "@salesforce/apex/PropositionSujetController.responsableRefuse";
import responsableDemandeModification from "@salesforce/apex/PropositionSujetController.responsableDemandeModification";

const COLUMNS = [
  { label: "Titre", fieldName: "Name" },
  { label: "Étudiant", fieldName: "etudiantName" },
  { label: "Encadrant", fieldName: "encadrantName" },
  { label: "Date", fieldName: "Date_de_proposition__c", type: "date" },
  { label: "Statut", fieldName: "Statut__c" },
  { label: "Validation encadrant", fieldName: "Validation_Encadrant__c" },
  { label: "Décision responsable", fieldName: "D_cision_responsable__c" },
  {
    type: "action",
    typeAttributes: {
      rowActions: [
        { label: "Accepter", name: "accepter" },
        { label: "Refuser", name: "refuser" },
        { label: "Demander modification", name: "modifier" }
      ]
    }
  }
];

export default class ResponsablePropositions extends LightningElement {
  @track loading = true;
  @track propositions = [];
  @track motCle = "";
  columns = COLUMNS;
  searchTimer;

  connectedCallback() {
    this.charger();
  }

  async charger() {
    this.loading = true;
    try {
      const data = await toutesPropositions({ motCle: this.motCle });
      this.propositions = data.map((d) => ({
        ...d,
        etudiantName: d.Etudiant_proposant__r
          ? d.Etudiant_proposant__r.Name
          : "",
        encadrantName: d.Encadrant__r ? d.Encadrant__r.Name : ""
      }));
    } catch (e) {
      this.toast("Erreur", this.errMsg(e), "error");
    } finally {
      this.loading = false;
    }
  }

  get hasPropositions() {
    return this.propositions.length > 0;
  }

  handleSearch(event) {
    this.motCle = event.target.value;
    window.clearTimeout(this.searchTimer);
    this.searchTimer = window.setTimeout(() => this.charger(), 300);
  }
  handleSearchClick() {
    this.charger();
  }

  async handleRowAction(event) {
    const action = event.detail.action.name;
    const row = event.detail.row;

    if (action === "accepter") {
      const res = await responsableAccepte({ sujetId: row.Id });
      if (res.ok) {
        this.toast("Succès", "Sujet accepté", "success");
        await this.charger();
      } else {
        this.toast("Erreur", res.message, "error");
      }
    } else if (action === "refuser") {
      const motif = window.prompt("Motif du refus :");
      if (motif === null) return;
      const res = await responsableRefuse({ sujetId: row.Id, motif: motif });
      if (res.ok) {
        this.toast("Succès", "Sujet refusé", "success");
        await this.charger();
      } else {
        this.toast("Erreur", res.message, "error");
      }
    } else if (action === "modifier") {
      const commentaire = window.prompt("Commentaire pour l'étudiant :");
      if (commentaire === null) return;
      const res = await responsableDemandeModification({
        sujetId: row.Id,
        commentaire: commentaire
      });
      if (res.ok) {
        this.toast("Succès", "Modification demandée", "success");
        await this.charger();
      } else {
        this.toast("Erreur", res.message, "error");
      }
    }
  }

  toast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }
  errMsg(e) {
    return (e && e.body && e.body.message) || e.message || "Erreur";
  }
}
