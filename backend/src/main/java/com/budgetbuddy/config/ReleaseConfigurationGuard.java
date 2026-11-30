package com.budgetbuddy.config;

import org.springframework.core.env.Environment;

import java.net.InetAddress;
import java.net.URI;
import java.net.URISyntaxException;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;

/**
 * GB-05S.1: release-profile policy evaluated against the <b>effective</b> Spring {@link Environment}
 * (property files, environment variables and command-line overrides). Pure and side-effect free: it reads only
 * non-secret security settings, never performs DNS lookups and never prints values other than the offending keys.
 *
 * Approved release policy: explicit HTTPS origins only (no wildcard, local/loopback, credentials, path, query or
 * fragment); Secure session cookies; H2 console off; public docs off; Swagger UI and OpenAPI disabled;
 * Hibernate ddl-auto=none; Flyway enabled.
 */
final class ReleaseConfigurationGuard {
    private static final Pattern IPV4 = Pattern.compile("^(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})$");
    private static final Pattern NUMERIC_HOST = Pattern.compile("^(0x[0-9a-f]+|\\d+)(\\.(0x[0-9a-f]+|\\d+))*$");

    private ReleaseConfigurationGuard() {}

    static boolean isRelease(Environment env) {
        return env != null && env.acceptsProfiles(org.springframework.core.env.Profiles.of("release"));
    }

    /** Returns every violated rule (empty when the effective configuration is release-safe). */
    static List<String> problems(Environment env) {
        List<String> problems = new ArrayList<>();
        requireValue(env, "budgetbuddy.security.secure-cookie", "true", problems, "session cookies must be Secure");
        requireValue(env, "budgetbuddy.security.docs-public", "false", problems, "public documentation access must be disabled");
        requireValue(env, "springdoc.api-docs.enabled", "false", problems, "OpenAPI endpoints must be disabled");
        requireValue(env, "springdoc.swagger-ui.enabled", "false", problems, "Swagger UI must be disabled");
        requireValue(env, "spring.jpa.hibernate.ddl-auto", "none", problems, "Flyway must be the only schema authority");
        requireValue(env, "spring.flyway.enabled", "true", problems, "Flyway must be enabled");
        if (trimmed(env.getProperty("spring.h2.console.enabled")).equalsIgnoreCase("true"))
            problems.add("spring.h2.console.enabled must not be true");
        problems.addAll(originProblems(env.getProperty("budgetbuddy.security.allowed-origins")));
        return problems;
    }

    private static void requireValue(Environment env, String key, String expected, List<String> problems, String why) {
        if (!trimmed(env.getProperty(key)).equalsIgnoreCase(expected)) problems.add(key + " must be " + expected + " (" + why + ")");
    }

    private static String trimmed(String value) { return value == null ? "" : value.trim(); }

    /** Structural validation of the comma-separated CORS origin list. */
    static List<String> originProblems(String raw) {
        List<String> problems = new ArrayList<>();
        String key = "budgetbuddy.security.allowed-origins";
        List<String> origins = new ArrayList<>();
        if (raw != null) for (String part : raw.split(",", -1)) if (!part.isBlank()) origins.add(part.trim());
        if (origins.isEmpty()) {
            problems.add(key + " must list at least one explicit https origin");
            return problems;
        }
        for (int i = 0; i < origins.size(); i++) {
            String reason = originProblem(origins.get(i));
            if (reason != null) problems.add(key + " entry #" + (i + 1) + " is not an allowed release origin: " + reason);
        }
        return problems;
    }

    /** Returns a short reason (no origin value) when the origin violates the release policy, else null. */
    static String originProblem(String origin) {
        if (origin.contains("*")) return "wildcard";
        URI uri;
        try {
            uri = new URI(origin);
        } catch (URISyntaxException e) {
            return "malformed";
        }
        if (uri.getScheme() == null || !uri.getScheme().equalsIgnoreCase("https")) return "scheme must be https";
        if (uri.getRawUserInfo() != null) return "credentials not allowed";
        if (uri.getRawQuery() != null) return "query not allowed";
        if (uri.getRawFragment() != null) return "fragment not allowed";
        if (uri.getRawPath() != null && !uri.getRawPath().isEmpty()) return "path not allowed";
        String host = uri.getHost();
        if (host == null || host.isBlank()) return "malformed host";
        if (uri.getPort() == 0 || uri.getPort() > 65535) return "invalid port";
        return localHostProblem(host);
    }

    private static String localHostProblem(String rawHost) {
        String host = rawHost.toLowerCase(Locale.ROOT);
        if (host.startsWith("[") && host.endsWith("]")) {
            try {
                InetAddress address = InetAddress.getByName(host); // IPv6 literal only: no DNS lookup
                if (address.isLoopbackAddress() || address.isAnyLocalAddress() || address.isLinkLocalAddress()) return "local or loopback address";
            } catch (java.net.UnknownHostException e) {
                return "malformed host";
            }
            return null;
        }
        while (host.endsWith(".")) host = host.substring(0, host.length() - 1);
        if (host.equals("localhost") || host.endsWith(".localhost") || host.endsWith(".local") || host.equals("localdomain")
                || host.endsWith(".localdomain")) return "local host name";
        var quad = IPV4.matcher(host);
        if (quad.matches()) {
            int first = Integer.parseInt(quad.group(1));
            for (int i = 1; i <= 4; i++) if (Integer.parseInt(quad.group(i)) > 255) return "malformed host";
            int second = Integer.parseInt(quad.group(2));
            if (first == 127 || first == 0 || (first == 169 && second == 254)) return "local or loopback address";
            return null;
        }
        if (NUMERIC_HOST.matcher(host).matches()) return "non-canonical numeric host";
        return null;
    }
}
