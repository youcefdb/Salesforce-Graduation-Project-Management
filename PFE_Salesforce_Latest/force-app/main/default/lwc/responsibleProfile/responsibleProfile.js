import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getResponsibleProfile from '@salesforce/apex/ResponsibleProfileController.getResponsibleProfile';
import { REFRESH_DOMAIN, publishRefresh } from 'c/portalRefreshBus';

const NOT_PROVIDED = 'Not provided';

export default class ResponsibleProfile extends LightningElement {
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

    @wire(getResponsibleProfile)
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
                // Keep the local preview state if refreshApex fails transiently
            }
        }
        publishRefresh([REFRESH_DOMAIN.PROFILE]);
    }

    /* ── Overview Getters ── */

    get displayedPhotoUrl() {
        if (this.hasPhotoOverride) {
            return this.photoOverrideUrl;
        }
        return this.profileData?.photoUrl || '';
    }

    get displayedHasCustomPhoto() {
        if (this.hasPhotoOverride) {
            return this.overrideHasCustomPhoto;
        }
        return Boolean(this.profileData?.hasCustomPhoto);
    }

    get showOverviewPhoto() {
        return Boolean(this.displayedPhotoUrl && this.displayedHasCustomPhoto);
    }

    get fullName() {
        return this.profileData?.fullName || NOT_PROVIDED;
    }

    get initials() {
        const name = this.profileData?.fullName;
        if (!name) {
            return '';
        }
        const parts = name.trim().split(/\s+/);
        if (parts.length === 1) {
            return parts[0].charAt(0).toUpperCase();
        }
        return (parts[0].charAt(0) + parts[parts.length - 1].charAt(0)).toUpperCase();
    }

    get userRole() {
        if (!this.profileData) {
            return '';
        }
        if (this.profileData.userRole) {
            return this.profileData.userRole;
        }
        return this.profileData.isResponsible ? 'Teacher · Responsible' : 'Teacher';
    }

    get academicYear() {
        return this.profileData?.academicYear || '';
    }

    get hasAcademicYear() {
        return Boolean(this.academicYear);
    }

    /* ── Personal Information Getters ── */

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

    /* ── Professional Information Getters ── */

    get departments() {
        return this.profileData?.departments || [];
    }

    get hasDepartments() {
        return Boolean(this.profileData?.hasDepartments && this.departments.length > 0);
    }

    get grade() {
        return this.profileData?.grade || '';
    }

    get hasGrade() {
        return Boolean(this.grade);
    }

    get gradeDisplay() {
        return this.grade || NOT_PROVIDED;
    }

    get gradeClass() {
        return this.valueClass(this.grade);
    }

    get recruitmentDateDisplay() {
        const rawDate = this.profileData?.recruitmentDate;
        if (!rawDate) {
            return NOT_PROVIDED;
        }
        try {
            const parsed = new Date(`${rawDate}T00:00:00`);
            return new Intl.DateTimeFormat('en-US', {
                year: 'numeric',
                month: 'long',
                day: 'numeric'
            }).format(parsed);
        } catch {
            return rawDate;
        }
    }

    get recruitmentDateClass() {
        return this.valueClass(this.profileData?.recruitmentDate);
    }

    /* ── Warnings ── */

    get warnings() {
        return this.profileData?.warnings || [];
    }

    get hasWarnings() {
        return this.warnings.length > 0;
    }

    valueClass(val) {
        return val ? 'mp-info-value' : 'mp-info-value mp-info-value-muted';
    }
}