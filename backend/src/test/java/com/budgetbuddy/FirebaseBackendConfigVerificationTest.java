package com.budgetbuddy;

import com.budgetbuddy.config.DotenvEnvironmentPostProcessor;
import com.budgetbuddy.config.DotenvLoader;
import com.budgetbuddy.config.FirebaseConfig;
import com.budgetbuddy.notification.NotificationEntity;
import com.budgetbuddy.push.PushSubscriptionEntity;
import com.budgetbuddy.push.DefaultPushSender;
import com.budgetbuddy.push.FcmPushSender;
import com.budgetbuddy.push.SimulatedPushSender;
import com.budgetbuddy.push.WebPushProperties;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.source.ConfigurationPropertySources;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.StandardEnvironment;

import java.io.File;
import java.io.IOException;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@DisplayName("Slice 4E.4: Firebase Backend Configuration & Real Transport Verification")
public class FirebaseBackendConfigVerificationTest {

    private ConfigurableEnvironment environment;
    private WebPushProperties properties;

    @BeforeEach
    void setUp() {
        DotenvLoader.resetCache();
        environment = new StandardEnvironment();
        DotenvEnvironmentPostProcessor processor = new DotenvEnvironmentPostProcessor();
        processor.postProcessEnvironment(environment, new SpringApplication());

        ConfigurationPropertySources.attach(environment);
        properties = Binder.get(environment)
                .bindOrCreate("budgetbuddy.push", WebPushProperties.class);
    }

    @AfterEach
    void tearDown() {
        for (FirebaseApp app : FirebaseApp.getApps()) {
            try {
                app.delete();
            } catch (Exception ignored) {}
        }
        DotenvLoader.resetCache();
    }

    @Test
    @DisplayName("Check 1: Dotenv loads backend/.env into Spring Environment as SystemEnvironmentPropertySource")
    @org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable(named = "BB_LIVE_FIREBASE_VERIFICATION", matches = "true")
    void testCheck1_DotenvLoaded() {
        assertTrue(environment.getPropertySources().contains(DotenvEnvironmentPostProcessor.PROPERTY_SOURCE_NAME),
                "dotenvProperties property source must be present");
        assertNotNull(environment.getProperty("BUDGETBUDDY_PUSH_TRANSPORT_MODE"),
                "BUDGETBUDDY_PUSH_TRANSPORT_MODE should be present in Environment");
        assertEquals("real", environment.getProperty("BUDGETBUDDY_PUSH_TRANSPORT_MODE"));
    }

    @Test
    @DisplayName("Check 2: All BUDGETBUDDY_PUSH_* variables bind cleanly to WebPushProperties")
    @org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable(named = "BB_LIVE_FIREBASE_VERIFICATION", matches = "true")
    void testCheck2_PushVariablesMapped() {
        assertNotNull(properties, "WebPushProperties must not be null");
        assertEquals("real", properties.getTransportMode(),
                "Transport mode must be 'real'");
        assertTrue(properties.isWorkerEnabled(),
                "Push worker enabled should reflect configuration");
        assertNotNull(properties.getFcmCredentialsPath(),
                "FCM credentials path must be mapped from BUDGETBUDDY_PUSH_FCM_CREDENTIALS_PATH");
        assertEquals("D:/secrets/budgetbuddy/firebase-admin.json", properties.getFcmCredentialsPath());
        assertEquals("budget-buddy-d8bef", properties.getFcmProjectId(),
                "FCM project ID must be 'budget-buddy-d8bef'");
    }

    @Test
    @DisplayName("Check 3: Firebase Admin credentials file exists and is readable without exposing contents")
    @org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable(named = "BB_LIVE_FIREBASE_VERIFICATION", matches = "true")
    void testCheck3_CredentialsFileReadable() throws IOException {
        String path = properties.getFcmCredentialsPath();
        assertNotNull(path, "FCM credentials path must be set");
        File file = new File(path);
        assertTrue(file.exists(), "Credentials file must exist at " + path);
        assertTrue(file.isFile(), "Credentials path must be a regular file");
        assertTrue(file.canRead(), "Credentials file must be readable");
        assertTrue(file.length() > 0, "Credentials file must not be empty");

        FirebaseConfig config = new FirebaseConfig(properties);
        GoogleCredentials credentials = config.resolveGoogleCredentials();
        assertNotNull(credentials, "GoogleCredentials must resolve cleanly from credentials file");
    }

    @Test
    @DisplayName("Check 4: Firebase Admin SDK initializes against target project budget-buddy-d8bef")
    @org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable(named = "BB_LIVE_FIREBASE_VERIFICATION", matches = "true")
    void testCheck4_FirebaseAppInitializesWithCorrectProjectId() {
        FirebaseConfig config = new FirebaseConfig(properties);
        FirebaseApp app = config.firebaseApp();

        assertNotNull(app, "FirebaseApp must be initialized in real transport mode");
        assertEquals("budget-buddy-d8bef", app.getOptions().getProjectId(),
                "FirebaseApp project ID must match target 'budget-buddy-d8bef'");
    }

    @Test
    @DisplayName("Check 5: transport-mode=real selects FcmPushSender over SimulatedPushSender")
    @org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable(named = "BB_LIVE_FIREBASE_VERIFICATION", matches = "true")
    void testCheck5_RealTransportSelectsFcmSender() {
        assertFalse(properties.isSimulationMode(), "isSimulationMode() must be false for transport-mode=real");

        FcmPushSender mockFcmSender = mock(FcmPushSender.class);
        SimulatedPushSender mockSimSender = mock(SimulatedPushSender.class);
        DefaultPushSender defaultSender = new DefaultPushSender(properties, mockFcmSender, mockSimSender);

        PushSubscriptionEntity sub = new PushSubscriptionEntity(1, "fake-token", "WEB", "Chrome");
        NotificationEntity notif = new NotificationEntity();

        defaultSender.send(sub, notif);

        verify(mockFcmSender, times(1)).send(sub, notif);
        verifyNoInteractions(mockSimSender);
    }

    @Test
    @DisplayName("Check 6: Simulated mode operates without Firebase credentials")
    void testCheck6_SimulatedModeDoesNotRequireCredentials() {
        WebPushProperties simProperties = new WebPushProperties();
        simProperties.setTransportMode("simulated");

        FirebaseConfig config = new FirebaseConfig(simProperties);
        FirebaseApp app = config.firebaseApp();

        assertNull(app, "Simulated mode must skip FirebaseApp initialization");
        assertTrue(simProperties.isSimulationMode(), "Simulated mode must report isSimulationMode() == true");
    }

    @Test
    @DisplayName("Check 7: Real mode fails closed when credentials cannot be resolved")
    void testCheck7_RealModeFailsClosedWithoutCredentials() {
        WebPushProperties brokenProperties = new WebPushProperties();
        brokenProperties.setTransportMode("real");
        brokenProperties.setFcmCredentialsPath("D:/nonexistent/path/to/credentials.json");

        FirebaseConfig config = new FirebaseConfig(brokenProperties);
        assertThrows(IllegalStateException.class, config::firebaseApp,
                "Real mode must fail closed with IllegalStateException if credentials cannot be loaded");
    }
}
