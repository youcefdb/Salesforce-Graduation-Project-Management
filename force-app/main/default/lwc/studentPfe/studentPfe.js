import { LightningElement, wire } from 'lwc';
import getStudentPfeData from '@salesforce/apex/StudentPortalController.getStudentPfeData';

export default class StudentPfe extends LightningElement {
    pfeData;
    errorMessage = '';
    isLoading = true;

    @wire(getStudentPfeData)
    wiredPfe({ data, error }) {
        if (data) {
            this.pfeData = data;
            this.errorMessage = '';
            this.isLoading = false;
        } else if (error) {
            this.pfeData = undefined;
            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'Unable to load Student PFE information.';
            this.isLoading = false;
        }
    }

    get hasActivePfe() {
        return Boolean(this.pfeData?.hasActivePfe);
    }

    get myProposals() {
        return this.pfeData?.myProposals || [];
    }

    get hasMyProposals() {
        return this.myProposals.length > 0;
    }

    get availableSubjects() {
        return this.pfeData?.availableSubjects || [];
    }

    get hasAvailableSubjects() {
        return this.availableSubjects.length > 0;
    }
}
