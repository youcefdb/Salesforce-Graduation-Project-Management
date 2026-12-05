@IsTest
private class ProfilePhotoControllerTest {
    @IsTest
    static void testSetPhotoValidation() {
        Boolean blankRejected = false;
        try {
            ProfilePhotoController.setPhotoFromUpload('', 'photo.png', 'image/png');
        } catch (AuraHandledException e) {
            blankRejected = true;
        }
        System.assert(blankRejected, 'Blank base64 data should be rejected');

        Boolean typeRejected = false;
        try {
            ProfilePhotoController.setPhotoFromUpload(
                EncodingUtil.base64Encode(Blob.valueOf('test')),
                'photo.gif',
                'image/gif'
            );
        } catch (AuraHandledException e) {
            typeRejected = true;
        }
        System.assert(typeRejected, 'Unsupported content type should be rejected');

        Boolean sizeRejected = false;
        String largeStr = 'A'.repeat(3145730);
        try {
            ProfilePhotoController.setPhotoFromUpload(
                EncodingUtil.base64Encode(Blob.valueOf(largeStr)),
                'big.jpg',
                'image/jpeg'
            );
        } catch (AuraHandledException e) {
            sizeRejected = true;
        }
        System.assert(sizeRejected, 'Images larger than 3 MB should be rejected');
    }
}
