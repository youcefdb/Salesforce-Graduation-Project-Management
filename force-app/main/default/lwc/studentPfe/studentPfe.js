import { LightningElement, wire } from 'lwc';
import getStudentPfeData from '@salesforce/apex/StudentPortalController.getStudentPfeData';

function decodeRichText(value) {
    if (!value) {
        return '';
    }
    const stripped = String(value)
        .replace(/<br\s*\/?>/gi, ' ')
        .replace(/<\/(p|div|li|h[1-6])>/gi, ' ')
        .replace(/<[^>]*>/g, '');
    return stripped
        .replace(/&#(\d+);/g, (_, dec) => String.fromCodePoint(Number(dec)))
        .replace(/&#x([0-9a-fA-F]+);/g, (_, hex) => String.fromCodePoint(parseInt(hex, 16)))
        .replace(/&nbsp;/gi, ' ')
        .replace(/&amp;/gi, '&')
        .replace(/&lt;/gi, '<')
        .replace(/&gt;/gi, '>')
        .replace(/&quot;/gi, '"')
        .replace(/&apos;/gi, "'")
        .replace(/\s+/g, ' ')
        .trim();
}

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
        const items = this.pfeData?.availableSubjects || [];
        return items.map((subj) => {
            const objectives = decodeRichText(subj.objectives);
            return {
                ...subj,
                objectives,
                hasDetails: Boolean(objectives || subj.technologies)
            };
        });
    }

    get hasAvailableSubjects() {
        return this.availableSubjects.length > 0;
    }
}