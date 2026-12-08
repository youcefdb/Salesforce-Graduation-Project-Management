import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getStudentProfile from '@salesforce/apex/StudentProfileController.getStudentProfile';
import { REFRESH_DOMAIN, publishRefresh } from 'c/portalRefreshBus';

const NOT_PROVIDED = 'Not provided';

export default class StudentProfile extends LightningElement {
    wiredProfileResult;
    profileData;
    errorMessage = '';
    isLoading = true;

    photoOverrideUrl = '';
    hasPhotoOverride = false;
    overrideHasCustomPhoto = false;
    pendingMountRefresh = false;

    connectedCallback() {
        this.pendingMountRefresh = true;
    }

    @wire(getStudentProfile)
    wiredProfile(result) {
        this.wiredProfileResult = result;
        const { data, error } = result;

        if (data) {
            this.profileData = data;
            this.errorMessage = '';
            this.isLoading = false;
        } else if (error) {
            this.profileData = undefined;
            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'An unexpected error occurred while loading your profile.';
            this.isLoading = false;
        }
        if (this.pendingMountRefresh && (data !== undefined || error !== undefined)) {
            this.pendingMountRefresh = false;
            refreshApex(result);
        }
    }

    async handlePhotoChange(event) {
        const { action, previewUrl } = event.detail || {};

        if (action === 'upload') {
            this.photoOverrideUrl = previewUrl || '';
            this.overrideHasCustomPhoto = true;
            this.hasPhotoOverride = true;
        } else if (action === 'delete') {
            this.photoOverrideUrl = '';
            this.overrideHasCustomPhoto = false;
            this.hasPhotoOverride = true;
        }

        if (this.wiredProfileResult) {
            try {
                await refreshApex(this.wiredProfileResult);
            } catch {
                // Keep local preview state
            }
        }
        publishRefresh([REFRESH_DOMAIN.PROFILE]);
    }

    get displayedPhotoUrl() {
        return this.hasPhotoOverride ? this.photoOverrideUrl : this.profileData?.photoUrl || '';
    }

    get displayedHasCustomPhoto() {
        return this.hasPhotoOverride
            ? this.overrideHasCustomPhoto
            : Boolean(this.profileData?.hasCustomPhoto);
    }

    get fullName() {
        return this.profileData?.fullName || NOT_PROVIDED;
    }

    get matricule() {
        return this.profileData?.matricule || '';
    }

    get studentType() {
        return this.profileData?.studentType || '';
    }

    get isMaster() {
        return this.studentType === 'Master';
    }

    get isIngenieur() {
        return this.studentType === 'Ingenieur';
    }

    get firstNameDisplay() {
        return this.profileData?.firstName || NOT_PROVIDED;
    }
    get firstNameClass() {
        return this.valueClass(this.profileData?.firstName);
    }

    get lastNameDisplay() {
        return this.profileData?.lastName || NOT_PROVIDED;
    }
    get lastNameClass() {
        return this.valueClass(this.profileData?.lastName);
    }

    get emailDisplay() {
        return this.profileData?.email || NOT_PROVIDED;
    }
    get emailClass() {
        return this.valueClass(this.profileData?.email);
    }

    get phoneDisplay() {
        return this.profileData?.phone || NOT_PROVIDED;
    }
    get phoneClass() {
        return this.valueClass(this.profileData?.phone);
    }

    get matriculeDisplay() {
        return this.matricule || NOT_PROVIDED;
    }
    get matriculeClass() {
        return this.valueClass(this.matricule);
    }

    get studentTypeDisplay() {
        return this.studentType || NOT_PROVIDED;
    }
    get studentTypeClass() {
        return this.valueClass(this.studentType);
    }

    get specialtyDisplay() {
        return this.profileData?.specialty || NOT_PROVIDED;
    }
    get specialtyClass() {
        return this.valueClass(this.profileData?.specialty);
    }

    get moyenneGeneraleDisplay() {
        const val = this.profileData?.moyenneGenerale;
        return val !== undefined && val !== null ? `${val}` : NOT_PROVIDED;
    }
    get moyenneGeneraleClass() {
        return this.valueClass(this.profileData?.moyenneGenerale);
    }

    get moyenneM1Display() {
        const val = this.profileData?.moyenneM1;
        return val !== undefined && val !== null ? `${val}` : NOT_PROVIDED;
    }

    get moyenne3emeDisplay() {
        const val = this.profileData?.moyenne3emeAnnee;
        return val !== undefined && val !== null ? `${val}` : NOT_PROVIDED;
    }

    get moyenne4emeDisplay() {
        const val = this.profileData?.moyenne4emeAnnee;
        return val !== undefined && val !== null ? `${val}` : NOT_PROVIDED;
    }

    get warnings() {
        return this.profileData?.warnings || [];
    }

    get hasWarnings() {
        return this.warnings.length > 0;
    }

    valueClass(val) {
        return val !== undefined && val !== null && val !== ''
            ? 'mp-info-value'
            : 'mp-info-value mp-info-value-muted';
    }
}