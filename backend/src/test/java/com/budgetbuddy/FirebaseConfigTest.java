package com.budgetbuddy;

import com.budgetbuddy.config.FirebaseConfig;
import com.budgetbuddy.service.push.WebPushProperties;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.util.Base64;

import static org.junit.jupiter.api.Assertions.*;

@DisplayName("Slice 4E.2C: Firebase Credential Configuration & Fail-Closed Tests")
public class FirebaseConfigTest {

    private static String validPemKey;

    @BeforeAll
    static void generateTestKey() throws Exception {
        KeyPairGenerator kpg = KeyPairGenerator.getInstance("RSA");
        kpg.initialize(2048);
        KeyPair kp = kpg.generateKeyPair();
        String base64 = Base64.getEncoder().encodeToString(kp.getPrivate().getEncoded());
        validPemKey = "-----BEGIN PRIVATE KEY-----\\n" + base64 + "\\n-----END PRIVATE KEY-----\\n";
    }

    private String createSyntheticServiceAccountJson(String projectId) {
        return """
                {
                  "type": "service_account",
                  "project_id": "%s",
                  "private_key_id": "key-test-123",
                  "private_key": "%s",
                  "client_email": "firebase-adminsdk@%s.iam.gserviceaccount.com",
                  "client_id": "123456789012345678901",
                  "auth_uri": "https://accounts.google.com/o/oauth2/auth",
                  "token_uri": "https://oauth2.googleapis.com/token"
                }
                """.formatted(projectId, validPemKey, projectId);
    }

    @Test
    @DisplayName("01. Simulation mode returns null FirebaseApp without attempting credential resolution")
    void test01_SimulationMode_ReturnsNull() {
        WebPushProperties props = new WebPushProperties();
        props.setTransportMode("simulated");

        FirebaseConfig config = new FirebaseConfig(props);
        FirebaseApp app = config.firebaseApp();

        assertNull(app, "In simulation mode, FirebaseApp must be null and credential resolution skipped");
    }

    @Test
    @DisplayName("02. Real transport mode fails closed when credentials cannot be resolved")
    void test02_RealMode_FailsClosedWhenCredentialsMissing() {
        WebPushProperties props = new WebPushProperties();
        props.setTransportMode("real");
        props.setFcmCredentialsPath("/nonexistent/path/to/service-account.json");

        FirebaseConfig config = new FirebaseConfig(props);

        IllegalStateException ex = assertThrows(IllegalStateException.class, config::firebaseApp);
        assertTrue(ex.getMessage().contains("Failed to initialize FirebaseApp in real transport mode")
                || ex.getMessage().contains("could not be resolved"));
    }

    @Test
    @DisplayName("03. Explicit credentials JSON resolves to GoogleCredentials from stream")
    void test03_ExplicitJsonCredentials_ResolvesCredentials() throws IOException {
        WebPushProperties props = new WebPushProperties();
        props.setTransportMode("real");

        String syntheticJson = createSyntheticServiceAccountJson("test-budget-buddy");
        props.setFcmCredentialsJson(syntheticJson);

        FirebaseConfig config = new FirebaseConfig(props);
        GoogleCredentials credentials = config.resolveGoogleCredentials();

        assertNotNull(credentials, "Credentials must be resolved from explicit JSON property");
    }

    @Test
    @DisplayName("04. Explicit file path resolves to GoogleCredentials")
    void test04_ExplicitFilePathCredentials_ResolvesCredentials() throws IOException {
        File tempFile = File.createTempFile("fcm-test-sa-", ".json");
        tempFile.deleteOnExit();

        String syntheticJson = createSyntheticServiceAccountJson("test-file-project");
        try (FileWriter writer = new FileWriter(tempFile)) {
            writer.write(syntheticJson);
        }

        WebPushProperties props = new WebPushProperties();
        props.setTransportMode("real");
        props.setFcmCredentialsPath(tempFile.getAbsolutePath());

        FirebaseConfig config = new FirebaseConfig(props);
        GoogleCredentials credentials = config.resolveGoogleCredentials();

        assertNotNull(credentials, "Credentials must be resolved from configured file path");
    }
}
