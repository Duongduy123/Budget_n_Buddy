package com.budgetbuddy;

import com.budgetbuddy.config.DotenvEnvironmentPostProcessor;
import com.budgetbuddy.config.DotenvLoader;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.SpringApplication;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.StandardEnvironment;

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

@DisplayName("Slice 4E.2C: Dotenv Property Precedence & Determinism Tests")
public class DotenvPrecedenceTest {

    private File tempEnv;

    @BeforeEach
    void setUp() throws IOException {
        DotenvLoader.resetCache();
        tempEnv = File.createTempFile("precedence-test-", ".env");
        tempEnv.deleteOnExit();

        try (FileWriter writer = new FileWriter(tempEnv)) {
            writer.write("SERVER_PORT=9099\n");
            writer.write("TEST_OVERRIDDEN_BY_SYS=from-env\n");
            writer.write("TEST_ENV_ONLY=secret-123\n");
            writer.write("GOOGLE_APPLICATION_CREDENTIALS=/path/from/env.json\n");
        }
        System.setProperty("ENV_FILE", tempEnv.getAbsolutePath());
    }

    @AfterEach
    void tearDown() {
        System.clearProperty("ENV_FILE");
        System.clearProperty("TEST_OVERRIDDEN_BY_SYS");
        System.clearProperty("GOOGLE_APPLICATION_CREDENTIALS");
        DotenvLoader.resetCache();
    }

    @Test
    @DisplayName("01. DotenvEnvironmentPostProcessor injects .env properties after systemEnvironment")
    void test01_PostProcessorInjectsAfterSystemEnvironment() {
        ConfigurableEnvironment env = new StandardEnvironment();
        DotenvEnvironmentPostProcessor processor = new DotenvEnvironmentPostProcessor();
        SpringApplication app = new SpringApplication();

        processor.postProcessEnvironment(env, app);

        assertTrue(env.getPropertySources().contains(DotenvEnvironmentPostProcessor.PROPERTY_SOURCE_NAME));
        assertEquals("secret-123", env.getProperty("TEST_ENV_ONLY"));
    }

    @Test
    @DisplayName("02. JVM System Property takes precedence over .env property")
    void test02_SystemPropertyOverridesDotenv() {
        System.setProperty("TEST_OVERRIDDEN_BY_SYS", "from-system-properties");

        ConfigurableEnvironment env = new StandardEnvironment();
        DotenvEnvironmentPostProcessor processor = new DotenvEnvironmentPostProcessor();
        SpringApplication app = new SpringApplication();

        processor.postProcessEnvironment(env, app);

        assertEquals("from-system-properties", env.getProperty("TEST_OVERRIDDEN_BY_SYS"),
                "JVM System Property must override .env property");
    }

    @Test
    @DisplayName("03. Dotenv property takes precedence over default application.properties")
    void test03_DotenvOverridesApplicationPropertiesDefaults() {
        ConfigurableEnvironment env = new StandardEnvironment();

        // Simulate application.properties already loaded by
        // ConfigDataEnvironmentPostProcessor
        env.getPropertySources().addLast(new MapPropertySource(
                "applicationConfig: [classpath:/application.properties]",
                Map.of("SERVER_PORT", "8081")));

        DotenvEnvironmentPostProcessor processor = new DotenvEnvironmentPostProcessor();
        SpringApplication app = new SpringApplication();

        processor.postProcessEnvironment(env, app);

        assertEquals("9099", env.getProperty("SERVER_PORT"),
                ".env must take precedence over default application.properties");
    }

    @Test
    @DisplayName("04. DotenvLoader caches results across multiple calls without re-reading disk")
    void test04_CachingWorks() {
        Map<String, Object> first = DotenvLoader.load();
        Map<String, Object> second = DotenvLoader.load();

        assertSame(first, second, "Subsequent calls to DotenvLoader.load() must return the cached instance");
    }
}
