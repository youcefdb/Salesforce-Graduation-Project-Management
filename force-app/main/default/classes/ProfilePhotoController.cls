
public with sharing class ProfilePhotoController {

    @AuraEnabled
    public static void setPhotoFromUpload(
        String base64Data,
        String fileName,
        String contentType
    ) {
        if (String.isBlank(base64Data) ||
            String.isBlank(fileName) ||
            String.isBlank(contentType)) {
            throw new AuraHandledException('Please select an image.');
        }

        if (contentType != 'image/jpeg' &&
            contentType != 'image/png') {
            throw new AuraHandledException(
                'Only JPG and PNG images are supported.'
            );
        }

        Blob imageBlob = EncodingUtil.base64Decode(base64Data);

        if (imageBlob.size() > 3 * 1024 * 1024) {
            throw new AuraHandledException(
                'Image size must not exceed 3 MB.'
            );
        }

        ConnectApi.BinaryInput fileUpload =
            new ConnectApi.BinaryInput(
                imageBlob,
                contentType,
                fileName
            );

        ConnectApi.UserProfiles.setPhoto(
            Network.getNetworkId(),
            UserInfo.getUserId(),
            fileUpload
        );
    }

    @AuraEnabled
    public static void deletePhoto() {
        ConnectApi.UserProfiles.deletePhoto(
            Network.getNetworkId(),
            UserInfo.getUserId()
        );
    }
}
