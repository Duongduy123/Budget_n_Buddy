package com.budgetbuddy.config;

import com.budgetbuddy.service.push.WebPushProperties;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.io.ByteArrayInputStream;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.Base64;

@Configuration
public class FirebaseConfig {

    private static final Logger logger = LoggerFactory.getLogger(FirebaseConfig.class);

    private final WebPushProperties properties;

    public FirebaseConfig(WebPushProperties properties) {
        this.properties = properties;
    }

    @Bean
    public FirebaseApp firebaseApp() {
        if (!FirebaseApp.getApps().isEmpty()) {
            return FirebaseApp.getInstance();
        }

        if (properties.isSimulationMode()) {
            logger.info("[FCM] Running in simulated mode. FirebaseApp initialization skipped.");
            return null;
        }

        try {
            GoogleCredentials credentials = resolveGoogleCredentials();
            if (credentials == null) {
                throw new IllegalStateException(
                        "FCM transport is enabled in 'real' mode, but no valid Firebase credentials could be resolved. " +
                        "Configure 'budgetbuddy.push.fcm-credentials-path', 'budgetbuddy.push.fcm-credentials-json', " +
                        "or provide Google Application Default Credentials via the GOOGLE_APPLICATION_CREDENTIALS environment variable."
                );
            }

            FirebaseOptions.Builder optionsBuilder = FirebaseOptions.builder()
                    .setCredentials(credentials);

            if (properties.getFcmProjectId() != null && !properties.getFcmProjectId().isBlank()) {
                optionsBuilder.setProjectId(properties.getFcmProjectId().trim());
            }

            FirebaseApp app = FirebaseApp.initializeApp(optionsBuilder.build());
            logger.info("[FCM] Successfully initialized FirebaseApp '{}' for project '{}'",
                    app.getName(), app.getOptions().getProjectId());
            return app;
        } catch (Exception ex) {
            logger.error("[FCM] Failed to initialize FirebaseApp in real transport mode: {}", ex.getMessage());
            throw new IllegalStateException("Failed to initialize FirebaseApp in real transport mode: " + ex.getMessage(), ex);
        }
    }

    public GoogleCredentials resolveGoogleCredentials() throws IOException {
        // 1. Explicit file path
        String path = properties.getFcmCredentialsPath();
        if (path != null && !path.isBlank()) {
            logger.info("[FCM] Resolving Firebase credentials from configured file path");
            try (InputStream is = new FileInputStream(path.trim())) {
                return GoogleCredentials.fromStream(is);
            }
        }

        // 2. Explicit JSON or Base64 string from environment
        String jsonOrBase64 = properties.getFcmCredentialsJson();
        if (jsonOrBase64 != null && !jsonOrBase64.isBlank()) {
            logger.info("[FCM] Resolving Firebase credentials from configured JSON/Base64 property");
            String trimmed = jsonOrBase64.trim();
            byte[] bytes;
            if (trimmed.startsWith("{")) {
                bytes = trimmed.getBytes(StandardCharsets.UTF_8);
            } else {
                try {
                    bytes = Base64.getDecoder().decode(trimmed);
                } catch (IllegalArgumentException e) {
                    bytes = trimmed.getBytes(StandardCharsets.UTF_8);
                }
            }
            try (InputStream is = new ByteArrayInputStream(bytes)) {
                return GoogleCredentials.fromStream(is);
            }
        }

        // 3. Neither configured -> fallback to Google Application Default Credentials (ADC)
        logger.info("[FCM] No explicit credential path or JSON configured. Attempting Google Application Default Credentials (ADC)...");
        return GoogleCredentials.getApplicationDefault();
    }
}
