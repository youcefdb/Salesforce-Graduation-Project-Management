import { createElement } from '@lwc/engine-dom';
import ProfilePhotoUpload from 'c/profilePhotoUpload';

describe('c-profile-photo-upload', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('renders initials placeholder and hides Remove Photo when no custom photo is set', () => {
        const element = createElement('c-profile-photo-upload', {
            is: ProfilePhotoUpload
        });
        element.fullName = 'Meriem Bey';
        element.hasCustomPhoto = false;
        document.body.appendChild(element);

        const initials = element.shadowRoot.querySelector('.photo-initials');
        expect(initials).not.toBeNull();
        expect(initials.textContent).toBe('MB');

        const uploadBtn = element.shadowRoot.querySelector('.btn-upload');
        expect(uploadBtn).not.toBeNull();

        const removeBtn = element.shadowRoot.querySelector('.btn-remove');
        expect(removeBtn).toBeNull();
    });

    it('renders photo image and Remove Photo when custom photo is present', () => {
        const element = createElement('c-profile-photo-upload', {
            is: ProfilePhotoUpload
        });
        element.fullName = 'Meriem Bey';
        element.photoUrl = 'https://example.com/avatar.png';
        element.hasCustomPhoto = true;
        document.body.appendChild(element);

        const img = element.shadowRoot.querySelector('.photo-img');
        expect(img).not.toBeNull();
        expect(img.src).toBe('https://example.com/avatar.png');

        const removeBtn = element.shadowRoot.querySelector('.btn-remove');
        expect(removeBtn).not.toBeNull();
        expect(removeBtn.disabled).toBe(false);
    });
});
