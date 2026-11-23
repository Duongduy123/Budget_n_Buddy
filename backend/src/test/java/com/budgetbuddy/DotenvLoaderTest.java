package com.budgetbuddy;

import com.budgetbuddy.config.DotenvLoader;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

@DisplayName("Slice 4E.2C: Dotenv Configuration Loader Tests")
public class DotenvLoaderTest {

    @Test
    @DisplayName("01. Dotenv loader correctly parses variables, trims, ignores comments, and handles quotes")
    void test01_DotenvParsing() throws IOException {
        File tempEnv = File.createTempFile("test-", ".env");
        tempEnv.deleteOnExit();

        try (FileWriter writer = new FileWriter(tempEnv)) {
            writer.write("# This is a comment\n");
            writer.write("\n");
            writer.write("TEST_SERVER_PORT=9090\n");
            writer.write("TEST_QUOTED_VAR=\"hello world\"\n");
            writer.write("TEST_SINGLE_QUOTED='single quote val'\n");
            writer.write("TEST_EMPTY=\n");
            writer.write("   # Indented comment\n");
            writer.write("TEST_SPACED_KEY = spaced value\n");
        }

        System.setProperty("ENV_FILE", tempEnv.getAbsolutePath());
        try {
            Map<String, Object> envMap = DotenvLoader.load();

            assertEquals("9090", envMap.get("TEST_SERVER_PORT"));
            assertEquals("hello world", envMap.get("TEST_QUOTED_VAR"));
            assertEquals("single quote val", envMap.get("TEST_SINGLE_QUOTED"));
            assertEquals("spaced value", envMap.get("TEST_SPACED_KEY"));
        } finally {
            System.clearProperty("ENV_FILE");
        }
    }
}
