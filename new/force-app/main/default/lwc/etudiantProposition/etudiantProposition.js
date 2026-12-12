import { LightningElement, track } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import etudiantDashboard from "@salesforce/apex/PropositionSujetController.etudiantDashboard";
import listeEnseignants from "@salesforce/apex/PropositionSujetController.listeEnseignants";
import creerProposition from "@salesforce/apex/PropositionSujetController.creerProposition";
import modifierProposition from "@salesforce/apex/PropositionSujetController.modifierProposition";
import changerEnseignant from "@salesforce/apex/PropositionSujetController.changerEnseignant";

export default class EtudiantProposition extends LightningElement {
  @track loading = true;
  @track periodeOuverte = false;
  @track proposition = null;
  @track enseignantOptions = [];

  @track titre = "";
  @track description = "";
  @track objectifs = "";
  @track problematique = "";
  @track technologies = "";
  @track specialite = "";
  @track enseignantId = "";
  @track nouvelEnseignantId = "";
  @track soumissionEnCours = false;

  connectedCallback() {
    this.charger();
  }

  async charger() {
    this.loading = true;
    try {
      const res = await etudiantDashboard();
      if (res.ok) {
        this.proposition = res.propositionActive;
        this.periodeOuverte = res.periodeOuverte;
        if (this.proposition) {
          this.titre = this.proposition.Name;
          this.description = this.proposition.Description__c;
          this.objectifs = this.proposition.Objectifs_du_sujet__c;
          this.problematique = this.proposition.Probl_matique_du_sujet__c;
          this.technologies = this.proposition.Technologies_utilisees__c;
        }
      } else {
        this.toast("Erreur", res.message, "error");
      }
      const ens = await listeEnseignants();
      this.enseignantOptions = ens.map((e) => ({ label: e.Name, value: e.Id }));
    } catch (e) {
      this.toast("Erreur", this.errMsg(e), "error");
    } finally {
      this.loading = false;
    }
  }

  get hasProposition() {
    return !!this.proposition;
  }
  get modificationDemandee() {
    return (
      this.proposition &&
      this.proposition.D_cision_responsable__c === "Modification demandée"
    );
  }
  get encadrantRefuse() {
    return (
      this.proposition && this.proposition.Validation_Encadrant__c === "Refusé"
    );
  }

  handleTitre(e) {
    this.titre = e.target.value;
  }
  handleDescription(e) {
    this.description = e.target.value;
  }
  handleObjectifs(e) {
    this.objectifs = e.target.value;
  }
  handleProblematique(e) {
    this.problematique = e.target.value;
  }
  handleTechnologies(e) {
    this.technologies = e.target.value;
  }
  handleSpecialite(e) {
    this.specialite = e.target.value;
  }
  handleEnseignant(e) {
    this.enseignantId = e.detail.value;
  }
  handleNouvelEnseignant(e) {
    this.nouvelEnseignantId = e.detail.value;
  }

  async handleSoumettre() {
    this.soumissionEnCours = true;
    try {
      const res = await creerProposition({
        titre: this.titre,
        description: this.description,
        objectifs: this.objectifs,
        problematique: this.problematique,
        technologies: this.technologies,
        specialite: this.specialite,
        enseignantId: this.enseignantId
      });
      if (res.ok) {
        this.toast("Succès", "Proposition soumise", "success");
        await this.charger();
      } else {
        this.toast("Erreur", res.message, "error");
      }
    } catch (e) {
      this.toast("Erreur", this.errMsg(e), "error");
    } finally {
      this.soumissionEnCours = false;
    }
  }

  async handleResoumettre() {
    try {
      const res = await modifierProposition({
        sujetId: this.proposition.Id,
        titre: this.titre,
        description: this.description,
        objectifs: this.objectifs,
        problematique: this.problematique,
        technologies: this.technologies
      });
      if (res.ok) {
        this.toast("Succès", "Proposition resoumise", "success");
        await this.charger();
      } else {
        this.toast("Erreur", res.message, "error");
      }
    } catch (e) {
      this.toast("Erreur", this.errMsg(e), "error");
    }
  }

  async handleChangerEnseignant() {
    try {
      const res = await changerEnseignant({
        sujetId: this.proposition.Id,
        nouvelEnseignantId: this.nouvelEnseignantId
      });
      if (res.ok) {
        this.toast("Succès", "Enseignant changé", "success");
        await this.charger();
      } else {
        this.toast("Erreur", res.message, "error");
      }
    } catch (e) {
      this.toast("Erreur", this.errMsg(e), "error");
    }
  }

  toast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }
  errMsg(e) {
    return (e && e.body && e.body.message) || e.message || "Erreur";
  }
}
