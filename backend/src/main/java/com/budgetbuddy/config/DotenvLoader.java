package com.budgetbuddy.config;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Utility to parse and load environment variables from a local .env file.
 *
 * Search paths:
 * 1. ENV_FILE system property / environment variable
 * 2. backend/.env (when running from project root)
 * 3. .env (when running from backend dir or project root)
 * 4. ../backend/.env or ../.env
 *
 * Does not mutate global JVM system properties except for GOOGLE_APPLICATION_CREDENTIALS
 * if not already set, ensuring compatibility with Google Cloud SDK.
 */
public final class DotenvLoader {

    private static final Logger logger = LoggerFactory.getLogger(DotenvLoader.class);
    private static volatile Map<String, Object> cachedProperties = null;

    private DotenvLoader() {}

    public static Map<String, Object> load() {
        if (cachedProperties != null) {
            return cachedProperties;
        }

        synchronized (DotenvLoader.class) {
            if (cachedProperties != null) {
                return cachedProperties;
            }

            File envFile = resolveEnvFile();
            if (envFile == null || !envFile.exists() || !envFile.isFile()) {
                cachedProperties = Collections.emptyMap();
                return cachedProperties;
            }

            Map<String, Object> map = new LinkedHashMap<>();
            try (BufferedReader reader = new BufferedReader(new FileReader(envFile, StandardCharsets.UTF_8))) {
                String line;
                while ((line = reader.readLine()) != null) {
                    line = line.trim();
                    if (line.isEmpty() || line.startsWith("#")) {
                        continue;
                    }
                    int eqIdx = line.indexOf('=');
                    if (eqIdx <= 0) {
                        continue;
                    }
                    String key = line.substring(0, eqIdx).trim();
                    String value = line.substring(eqIdx + 1).trim();

                    // Strip matching quotes
                    if ((value.startsWith("\"") && value.endsWith("\"") && value.length() >= 2) ||
                        (value.startsWith("'") && value.endsWith("'") && value.length() >= 2)) {
                        value = value.substring(1, value.length() - 1);
                    }

                    if (!key.isEmpty()) {
                        map.put(key, value);
                        // Forward GOOGLE_APPLICATION_CREDENTIALS to JVM property if not set in OS
                        // so third-party GoogleCredentials SDK can locate it
                        if ("GOOGLE_APPLICATION_CREDENTIALS".equals(key) &&
                                System.getProperty(key) == null && System.getenv(key) == null) {
                            System.setProperty(key, value);
                        }
                    }
                }
                logger.info("[Dotenv] Loaded {} environment properties from {}", map.size(), envFile.getName());
            } catch (IOException e) {
                logger.warn("[Dotenv] Could not read .env file at {}: {}", envFile.getAbsolutePath(), e.getMessage());
            }

            cachedProperties = Collections.unmodifiableMap(map);
            return cachedProperties;
        }
    }

    public static synchronized void resetCache() {
        cachedProperties = null;
    }

    public static File resolveEnvFile() {
        String customPath = System.getProperty("ENV_FILE", System.getenv("ENV_FILE"));
        if (customPath != null && !customPath.isBlank()) {
            File f = new File(customPath.trim());
            if (f.exists() && f.isFile()) return f;
        }

        File f1 = new File("backend/.env");
        if (f1.exists() && f1.isFile()) return f1;

        File f2 = new File(".env");
        if (f2.exists() && f2.isFile()) return f2;

        File f3 = new File("../backend/.env");
        if (f3.exists() && f3.isFile()) return f3;

        File f4 = new File("../.env");
        if (f4.exists() && f4.isFile()) return f4;

        return null;
    }
}
