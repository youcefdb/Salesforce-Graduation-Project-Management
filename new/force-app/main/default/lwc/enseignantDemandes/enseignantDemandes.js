import { LightningElement, track } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import demandesEnseignant from "@salesforce/apex/PropositionSujetController.demandesEnseignant";
import enseignantAccepte from "@salesforce/apex/PropositionSujetController.enseignantAccepte";
import enseignantRefuse from "@salesforce/apex/PropositionSujetController.enseignantRefuse";

const COLUMNS = [
  { label: "Titre", fieldName: "Name" },
  { label: "Étudiant", fieldName: "etudiantName" },
  { label: "Spécialité", fieldName: "specialite" },
  { label: "Date", fieldName: "Date_de_proposition__c", type: "date" },
  { label: "Statut", fieldName: "Statut__c" },
  { label: "Validation", fieldName: "Validation_Encadrant__c" },
  {
    type: "action",
    typeAttributes: {
      rowActions: [
        { label: "Approuver", name: "approuver" },
        { label: "Refuser", name: "refuser" }
      ]
    }
  }
];

export default class EnseignantDemandes extends LightningElement {
  @track loading = true;
  @track demandes = [];
  columns = COLUMNS;

  connectedCallback() {
    this.charger();
  }

  async charger() {
    this.loading = true;
    try {
      const data = await demandesEnseignant();
      this.demandes = data.map((d) => ({
        ...d,
        etudiantName: d.Etudiant_proposant__r
          ? d.Etudiant_proposant__r.Name
          : "",
        specialite: d.Etudiant_proposant__r
          ? d.Etudiant_proposant__r.Specialite__c
          : ""
      }));
    } catch (e) {
      this.toast("Erreur", this.errMsg(e), "error");
    } finally {
      this.loading = false;
    }
  }

  get hasDemandes() {
    return this.demandes.length > 0;
  }

  async handleRowAction(event) {
    const action = event.detail.action.name;
    const row = event.detail.row;

    if (action === "approuver") {
      const res = await enseignantAccepte({ sujetId: row.Id, commentaire: "" });
      if (res.ok) {
        this.toast("Succès", "Encadrement approuvé", "success");
        await this.charger();
      } else {
        this.toast("Erreur", res.message, "error");
      }
    } else if (action === "refuser") {
      const motif = window.prompt("Motif du refus (optionnel) :");
      const res = await enseignantRefuse({
        sujetId: row.Id,
        commentaire: motif || ""
      });
      if (res.ok) {
        this.toast("Succès", "Encadrement refusé", "success");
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
