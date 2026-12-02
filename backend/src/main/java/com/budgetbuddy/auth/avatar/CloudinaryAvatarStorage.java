package com.budgetbuddy.auth.avatar;

import com.cloudinary.Cloudinary;
import com.cloudinary.Transformation;
import com.cloudinary.utils.ObjectUtils;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.security.SecureRandom;
import java.util.HexFormat;
import java.util.Map;

/**
 * Cloudinary-backed avatar storage. Credentials come only from server configuration. Public ids are generated
 * here (never taken from a client), live in the dedicated {@code budgetbuddy/avatars/} namespace and carry
 * 128 random bits so the stored original cannot be guessed. The stored URL is an HTTPS delivery URL with a
 * square 256 px face-aware derivative (metadata of the original is not delivered) and the asset version, so a
 * replacement always yields a new URL (no stale client cache).
 * Nothing in this class logs credentials, signatures or request parameters.
 */
public final class CloudinaryAvatarStorage implements AvatarStorage {
    private static final Logger log = LoggerFactory.getLogger(CloudinaryAvatarStorage.class);
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final int TIMEOUT_SECONDS = 15;

    private final Cloudinary cloudinary;

    public CloudinaryAvatarStorage(String cloudName, String apiKey, String apiSecret) {
        this.cloudinary = new Cloudinary(ObjectUtils.asMap(
                "cloud_name", cloudName, "api_key", apiKey, "api_secret", apiSecret, "secure", true));
        this.cloudinary.config.timeout = TIMEOUT_SECONDS;
        this.cloudinary.config.analytics = false; // keep the stored delivery URL clean (no SDK analytics query suffix)
    }

    @Override public boolean isConfigured() { return true; }

    @Override
    public StoredAvatar upload(int userId, byte[] bytes) {
        byte[] token = new byte[16];
        RANDOM.nextBytes(token);
        String publicId = AvatarStorage.namespacePrefix(userId) + HexFormat.of().formatHex(token);
        Map<?, ?> result;
        try {
            result = cloudinary.uploader().upload(bytes, ObjectUtils.asMap(
                    "public_id", publicId,
                    "resource_type", "image",
                    "type", "upload",
                    "overwrite", false,
                    "unique_filename", false,
                    "use_filename", false,
                    "allowed_formats", "jpg,png,webp"));
        } catch (Exception e) {
            log.warn("Avatar upload rejected or failed for user {} ({})", userId, e.getClass().getSimpleName());
            if (e.getMessage() != null && e.getMessage().toLowerCase(java.util.Locale.ROOT).contains("invalid image")) {
                throw AvatarException.invalid("The image could not be processed");
            }
            throw AvatarException.uploadFailed();
        }
        Object returnedId = result.get("public_id");
        Object version = result.get("version");
        if (!publicId.equals(returnedId) || version == null) {
            log.warn("Avatar upload for user {} returned an unexpected response", userId);
            tryDelete(publicId);
            throw AvatarException.uploadFailed();
        }
        String url = cloudinary.url().secure(true).version(version)
                .transformation(new Transformation<>().width(256).height(256).crop("fill").gravity("auto")
                        .fetchFormat("auto").quality("auto"))
                .generate(publicId);
        if (url == null || !url.startsWith("https://")) {
            log.warn("Avatar delivery URL for user {} is not HTTPS; discarding the upload", userId);
            tryDelete(publicId);
            throw AvatarException.uploadFailed();
        }
        return new StoredAvatar(publicId, url);
    }

    @Override
    public void delete(String publicId) {
        try {
            Map<?, ?> result = cloudinary.uploader().destroy(publicId, ObjectUtils.asMap("resource_type", "image", "type", "upload", "invalidate", true));
            Object outcome = result == null ? null : result.get("result");
            if (!"ok".equals(outcome) && !"not found".equals(outcome)) {
                throw new IllegalStateException("unexpected delete result");
            }
        } catch (Exception e) {
            throw new IllegalStateException("Avatar asset delete failed (" + e.getClass().getSimpleName() + ")");
        }
    }

    private void tryDelete(String publicId) {
        try { delete(publicId); } catch (RuntimeException ignored) { /* best effort; logged by caller context */ }
    }
}
