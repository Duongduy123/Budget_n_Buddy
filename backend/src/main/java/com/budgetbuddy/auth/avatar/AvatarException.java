package com.budgetbuddy.auth.avatar;

/** Avatar failure carrying the HTTP status and machine-readable code of the avatar contract. */
public class AvatarException extends RuntimeException {
    private final int status;
    private final String code;

    public AvatarException(int status, String code, String message) {
        super(message);
        this.status = status;
        this.code = code;
    }

    public int status() { return status; }
    public String code() { return code; }

    public static AvatarException invalid(String message) {
        return new AvatarException(400, "INVALID_IMAGE", message);
    }

    public static AvatarException tooLarge() {
        return new AvatarException(413, "IMAGE_TOO_LARGE", "Image must be at most 5 MiB");
    }

    public static AvatarException notConfigured() {
        return new AvatarException(503, "AVATAR_STORAGE_NOT_CONFIGURED", "Avatar storage is not configured on this server");
    }

    public static AvatarException uploadFailed() {
        return new AvatarException(502, "AVATAR_UPLOAD_FAILED", "Avatar storage could not process the image; your current avatar was not changed");
    }

    public static AvatarException persistenceFailed() {
        return new AvatarException(500, "AVATAR_PERSISTENCE_FAILED", "The avatar could not be saved; your current avatar was not changed");
    }
}
