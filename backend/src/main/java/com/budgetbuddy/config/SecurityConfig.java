package com.budgetbuddy.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.session.jdbc.config.annotation.web.http.EnableJdbcHttpSession;
import org.springframework.session.web.http.CookieSerializer;
import org.springframework.session.web.http.DefaultCookieSerializer;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.List;

/**
 * Spring Security 6 & Spring Session JDBC configuration.
 *
 * Provides:
 * 1. Unified CORS configuration in the Spring Security filter chain supporting Flutter Web credentials.
 * 2. PostgreSQL-persisted HTTP Sessions with 15-minute idle timeout.
 * 3. CookieSerializer configured with HttpOnly, SameSite=Lax, and root path.
 * 4. Dual-auth architecture: session cookies for browsers, bearer tokens for mobile/CLI/tests.
 */
@Configuration
@EnableWebSecurity
@EnableJdbcHttpSession(maxInactiveIntervalInSeconds = 900) // 15 minutes = 900 seconds
public class SecurityConfig {
    @org.springframework.beans.factory.annotation.Value("${budgetbuddy.security.allowed-origins:http://localhost:*,http://127.0.0.1:*,http://10.104.208.3:*,http://10.153.1.3:*,http://10.0.0.126:*}")
    private String allowedOrigins;
    @org.springframework.beans.factory.annotation.Value("${budgetbuddy.security.secure-cookie:false}")
    private boolean secureCookie;
    /** Release profile sets this false: API docs/Swagger then require authentication (and are disabled by springdoc). */
    @org.springframework.beans.factory.annotation.Value("${budgetbuddy.security.docs-public:true}")
    private boolean docsPublic;
    @org.springframework.beans.factory.annotation.Autowired
    private org.springframework.core.env.Environment environment;

    /**
     * GB-05S.1: fail closed at startup when the "release" profile is active but the effective configuration
     * violates the approved release policy ({@link ReleaseConfigurationGuard}). No secret values are read or printed.
     */
    private void requireReleaseSafeConfiguration() {
        if (!ReleaseConfigurationGuard.isRelease(environment)) return;
        List<String> problems = ReleaseConfigurationGuard.problems(environment);
        if (!problems.isEmpty()) throw new IllegalStateException("Release profile is not release-safe: " + String.join("; ", problems));
    }

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http, CorsConfigurationSource corsConfigurationSource, com.budgetbuddy.auth.AuthService authService) throws Exception {
        requireReleaseSafeConfiguration();
        http
                .cors(cors -> cors.configurationSource(corsConfigurationSource))
                .exceptionHandling(errors -> errors.authenticationEntryPoint((request, response, exception) -> {
                    response.setStatus(401);
                    response.setContentType("application/json");
                    response.getWriter().write("{\"message\":\"Authentication required\"}");
                }))
                .addFilterBefore(new com.budgetbuddy.common.security.RequestAuthenticationFilter(authService),
                        org.springframework.security.web.csrf.CsrfFilter.class)
                .csrf(csrf -> {
                    org.springframework.security.web.csrf.HttpSessionCsrfTokenRepository repository =
                            new org.springframework.security.web.csrf.HttpSessionCsrfTokenRepository();
                    repository.setHeaderName("X-XSRF-TOKEN");
                    csrf.csrfTokenRepository(repository);
                    csrf.csrfTokenRequestHandler(new org.springframework.security.web.csrf.CsrfTokenRequestAttributeHandler());
                    csrf.requireCsrfProtectionMatcher(request ->
                            !List.of("GET", "HEAD", "OPTIONS", "TRACE").contains(request.getMethod())
                            && !Boolean.TRUE.equals(request.getAttribute(
                                    com.budgetbuddy.common.security.RequestAuthenticationFilter.BEARER_AUTHENTICATED)));
                })
                .headers(headers -> headers.frameOptions(frame -> frame.deny()))
                .sessionManagement(session -> session
                        .sessionCreationPolicy(SessionCreationPolicy.IF_REQUIRED)
                )
                .authorizeHttpRequests(auth -> {
                    auth.requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                            .requestMatchers("/api/auth/login", "/api/auth/register", "/api/auth/csrf",
                                    "/api/health", "/error").permitAll();
                    // The H2 console is never exposed (spring.h2.console.enabled=false); its permit entry was removed.
                    if (docsPublic) auth.requestMatchers("/v3/api-docs", "/v3/api-docs.yaml", "/v3/api-docs/**", "/swagger-ui/**", "/swagger-ui.html").permitAll();
                    auth.anyRequest().authenticated();
                });

        return http.build();
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration configuration = new CorsConfiguration();
        // Dynamic origin support for Flutter Web running on random local ports (e.g. localhost:50731)
        configuration.setAllowedOriginPatterns(java.util.Arrays.stream(allowedOrigins.split(",")).map(String::trim).filter(origin -> !origin.isEmpty()).toList());
        configuration.setAllowedMethods(List.of("GET", "POST", "PUT", "DELETE", "OPTIONS", "PATCH"));
        configuration.setAllowedHeaders(List.of("*"));
        configuration.setExposedHeaders(List.of("Authorization"));
        configuration.setAllowCredentials(true);
        configuration.setMaxAge(3600L);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", configuration);
        return source;
    }

    @Bean
    public CookieSerializer cookieSerializer() {
        DefaultCookieSerializer serializer = new DefaultCookieSerializer();
        serializer.setCookieName("SESSION");
        serializer.setCookiePath("/");
        serializer.setUseHttpOnlyCookie(true);
        serializer.setSameSite("Lax");
        serializer.setUseSecureCookie(secureCookie); // Plain HTTP on localhost
        return serializer;
    }
}

