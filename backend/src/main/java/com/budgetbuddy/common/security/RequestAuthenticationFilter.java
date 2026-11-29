package com.budgetbuddy.common.security;

import com.budgetbuddy.auth.AuthController;
import com.budgetbuddy.auth.AuthService;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.List;

/** Verifies credentials before authorization and CSRF decisions. */
public class RequestAuthenticationFilter extends OncePerRequestFilter {
    public static final String BEARER_AUTHENTICATED = RequestAuthenticationFilter.class.getName() + ".bearer";
    private final AuthService authService;

    public RequestAuthenticationFilter(AuthService authService) {
        this.authService = authService;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        String path = request.getRequestURI().substring(request.getContextPath().length());
        boolean publicEndpoint = request.getMethod().equals("OPTIONS") || path.equals("/api/auth/login")
                || path.equals("/api/auth/register") || path.equals("/api/auth/csrf")
                || path.equals("/api/health") || path.startsWith("/swagger-ui")
                || path.startsWith("/v3/api-docs") || path.equals("/error");
        if (publicEndpoint) {
            chain.doFilter(request, response);
            return;
        }
        Integer userId = null;
        String authorization = request.getHeader("Authorization");
        if (authorization != null) {
            if (authorization.startsWith("Bearer ")) {
                userId = authService.getUserIdByToken(authorization.substring(7).trim());
            }
            if (userId != null) request.setAttribute(BEARER_AUTHENTICATED, true);
        } else {
            HttpSession session = request.getSession(false);
            if (session != null && session.getAttribute(AuthController.SESSION_USER_ID_KEY) instanceof Integer id
                    && authService.getUserById(id).isPresent()) userId = id;
        }
        if (userId == null) {
            response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
            response.setContentType("application/json");
            response.getWriter().write("{\"message\":\"Authentication required\"}");
            return;
        }
        request.setAttribute(AuthenticatedUserResolver.AUTHENTICATED_USER_ID, userId);
        SecurityContextHolder.getContext().setAuthentication(
                new UsernamePasswordAuthenticationToken(userId, null, List.of()));
        chain.doFilter(request, response);
    }
}
