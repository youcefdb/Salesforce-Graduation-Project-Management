import { LightningElement, api } from 'lwc';
import setPhotoFromUpload from '@salesforce/apex/ProfilePhotoController.setPhotoFromUpload';
import deletePhoto from '@salesforce/apex/ProfilePhotoController.deletePhoto';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const ALLOWED_TYPES = ['image/jpeg', 'image/png'];
const MAX_FILE_SIZE_BYTES = 3 * 1024 * 1024;

export default class ProfilePhotoUpload extends LightningElement {
    @api photoUrl = '';
    @api hasCustomPhoto = false;
    @api fullName = '';
    @api overviewMode = false;

    isLoading = false;
    localPreviewUrl = '';
    hasLocalOverride = false;
    localHasCustomPhoto = false;

    get containerClass() {
        return this.overviewMode ? 'photo-widget photo-widget-overview' : 'photo-widget';
    }

    get previewShellClass() {
        return this.overviewMode ? 'photo-preview-shell photo-preview-shell-lg' : 'photo-preview-shell';
    }

    get previewClass() {
        return this.overviewMode ? 'photo-preview photo-preview-lg' : 'photo-preview';
    }

    get initialsClass() {
        return this.overviewMode ? 'photo-initials photo-initials-lg' : 'photo-initials';
    }

    get effectivePhotoUrl() {
        if (this.hasLocalOverride) {
            return this.localPreviewUrl;
        }
        return this.photoUrl;
    }

    get effectiveHasCustomPhoto() {
        if (this.hasLocalOverride) {
            return this.localHasCustomPhoto;
        }
        return Boolean(this.hasCustomPhoto);
    }

    get showPhotoImage() {
        return Boolean(this.effectivePhotoUrl && this.effectiveHasCustomPhoto);
    }

    get photoAltText() {
        return this.fullName ? `${this.fullName} profile photo` : 'Profile photo';
    }

    get initials() {
        if (!this.fullName || this.fullName === 'Not provided') {
            return '';
        }
        const parts = this.fullName.trim().split(/\s+/);
        if (parts.length === 1) {
            return parts[0].charAt(0).toUpperCase();
        }
        return (parts[0].charAt(0) + parts[parts.length - 1].charAt(0)).toUpperCase();
    }

    handleChooseFile() {
        const input = this.template.querySelector('input[type="file"]');
        if (input) {
            input.click();
        }
    }

    async handleFileChange(event) {
        const input = event.target;
        const file = input.files && input.files[0];

        if (!file) {
            return;
        }

        if (!ALLOWED_TYPES.includes(file.type)) {
            this.showToast('Invalid File', 'Please select a JPG or PNG image.', 'error');
            input.value = '';
            return;
        }

        if (file.size > MAX_FILE_SIZE_BYTES) {
            this.showToast('File Too Large', 'Image size must not exceed 3 MB.', 'error');
            input.value = '';
            return;
        }

        this.isLoading = true;

        try {
            const dataUrl = await this.readFileAsDataUrl(file);
            const base64Data = dataUrl.split(',')[1];

            await setPhotoFromUpload({
                base64Data,
                fileName: file.name,
                contentType: file.type
            });

            this.localPreviewUrl = dataUrl;
            this.localHasCustomPhoto = true;
            this.hasLocalOverride = true;

            this.showToast('Success', 'Profile photo updated successfully.', 'success');

            this.dispatchEvent(
                new CustomEvent('photochange', {
                    detail: {
                        action: 'upload',
                        previewUrl: dataUrl
                    }
                })
            );
        } catch (error) {
            this.showError(error);
        } finally {
            this.isLoading = false;
            input.value = '';
        }
    }

    async handleDeletePhoto() {
        this.isLoading = true;

        try {
            await deletePhoto();

            this.localPreviewUrl = '';
            this.localHasCustomPhoto = false;
            this.hasLocalOverride = true;

            this.showToast('Success', 'Profile photo removed successfully.', 'success');

            this.dispatchEvent(
                new CustomEvent('photochange', {
                    detail: {
                        action: 'delete',
                        previewUrl: ''
                    }
                })
            );
        } catch (error) {
            this.showError(error);
        } finally {
            this.isLoading = false;
        }
    }

    readFileAsDataUrl(file) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => resolve(reader.result);
            reader.onerror = () => reject(new Error('Unable to read the selected file.'));
            reader.readAsDataURL(file);
        });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }

    showError(error) {
        const message =
            error?.body?.message ||
            error?.message ||
            'An unexpected error occurred while updating your photo.';
        this.showToast('Error', message, 'error');
    }
}
