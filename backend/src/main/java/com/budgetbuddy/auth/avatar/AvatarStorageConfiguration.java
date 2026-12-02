package com.budgetbuddy.auth.avatar;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.regex.Pattern;

/**
 * Chooses the avatar storage from server configuration only. CLOUDINARY_CLOUD_NAME / CLOUDINARY_API_KEY /
 * CLOUDINARY_API_SECRET (via budgetbuddy.avatar.cloudinary.*) all present -> Cloudinary; otherwise the application
 * starts normally and avatar upload answers 503 AVATAR_STORAGE_NOT_CONFIGURED. Values are never logged.
 */
@Configuration
public class AvatarStorageConfiguration {
    private static final Logger log = LoggerFactory.getLogger(AvatarStorageConfiguration.class);
    private static final Pattern CLOUD_NAME = Pattern.compile("[A-Za-z0-9_-]{1,64}");

    @Bean
    public AvatarStorage avatarStorage(
            @Value("${budgetbuddy.avatar.cloudinary.cloud-name:}") String cloudName,
            @Value("${budgetbuddy.avatar.cloudinary.api-key:}") String apiKey,
            @Value("${budgetbuddy.avatar.cloudinary.api-secret:}") String apiSecret) {
        boolean any = !cloudName.isBlank() || !apiKey.isBlank() || !apiSecret.isBlank();
        boolean all = !cloudName.isBlank() && !apiKey.isBlank() && !apiSecret.isBlank();
        if (!all) {
            if (any) log.warn("Cloudinary avatar storage is partially configured; avatar upload stays disabled");
            else log.info("Cloudinary avatar storage is not configured; avatar upload is disabled (503)");
            return new UnconfiguredAvatarStorage();
        }
        if (!CLOUD_NAME.matcher(cloudName.trim()).matches()) {
            log.warn("CLOUDINARY_CLOUD_NAME has an invalid format; avatar upload stays disabled");
            return new UnconfiguredAvatarStorage();
        }
        log.info("Cloudinary avatar storage enabled");
        return new CloudinaryAvatarStorage(cloudName.trim(), apiKey.trim(), apiSecret.trim());
    }
}
