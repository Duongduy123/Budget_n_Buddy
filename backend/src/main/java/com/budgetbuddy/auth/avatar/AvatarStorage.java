package com.budgetbuddy.auth.avatar;

/**
 * Remote avatar storage. The only production implementation is Cloudinary; when credentials are absent the
 * application uses {@link UnconfiguredAvatarStorage}, which never pretends to store anything.
 */
public interface AvatarStorage {

    /** Result of a successful remote upload. {@code url} is the HTTPS delivery URL (versioned: changes on every upload). */
    record StoredAvatar(String publicId, String url) {}

    boolean isConfigured();

    /** Uploads validated image bytes under a server-generated public id; throws {@link AvatarException} on any failure. */
    StoredAvatar upload(int userId, byte[] bytes);

    /** Deletes one asset by public id. Callers must verify namespace ownership first; failures may throw. */
    void delete(String publicId);

    /** Public ids this application creates for a user always start with this prefix; nothing else may be deleted. */
    static String namespacePrefix(int userId) {
        return "budgetbuddy/avatars/user-" + userId + "-";
    }

    static boolean ownedBy(int userId, String publicId) {
        return publicId != null && publicId.startsWith(namespacePrefix(userId))
                && publicId.length() > namespacePrefix(userId).length() && publicId.indexOf("..") < 0;
    }
}
