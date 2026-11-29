package com.budgetbuddy.common.security;

import com.budgetbuddy.auth.AuthController;
import com.budgetbuddy.auth.AuthService;
import jakarta.servlet.http.HttpSession;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import org.springframework.web.server.ResponseStatusException;

@Component
public class AuthenticatedUserResolver {
    public static final String AUTHENTICATED_USER_ID = AuthenticatedUserResolver.class.getName() + ".userId";
    private final AuthService authService;

    public AuthenticatedUserResolver(AuthService authService) {
        this.authService = authService;
    }

    public Integer requireUserId(String authHeader) {
        if (RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attrs) {
            if (authHeader == null) authHeader = attrs.getRequest().getHeader("Authorization");
            if (attrs.getRequest().getAttribute(AUTHENTICATED_USER_ID) instanceof Integer id) return id;
        }
        // An explicitly supplied bearer credential takes precedence over cookies.
        if (authHeader != null) {
            Integer id = authService.getUserIdByToken(extractBearerToken(authHeader));
            if (id == null) throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid or expired credentials");
            return id;
        }
        if (RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attrs) {
            HttpSession session = attrs.getRequest().getSession(false);
            if (session != null && session.getAttribute(AuthController.SESSION_USER_ID_KEY) instanceof Integer id
                    && authService.getUserById(id).isPresent()) return id;
        }
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Authentication required");
    }

    public Integer resolveUserIdOrFallback(String authHeader, Integer ignoredUserId) {
        return requireUserId(authHeader);
    }

    public Integer resolveOptionalUserId(String authHeader, Integer ignoredUserId) {
        return requireUserId(authHeader);
    }

    public String extractBearerToken(String authHeader) {
        if (authHeader == null || !authHeader.startsWith("Bearer ")) return null;
        String token = authHeader.substring(7).trim();
        return token.isEmpty() ? null : token;
    }

    public static Integer currentUserId() {
        if (RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attrs
                && attrs.getRequest().getAttribute(AUTHENTICATED_USER_ID) instanceof Integer id) return id;
        throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Authentication required");
    }
}
