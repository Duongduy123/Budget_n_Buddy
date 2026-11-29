package com.budgetbuddy;

import com.budgetbuddy.auth.AuthController;
import com.budgetbuddy.auth.dto.LoginRequest;
import com.budgetbuddy.auth.dto.RegisterRequest;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.common.exception.GlobalExceptionHandler;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.push.PushSubscriptionService;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpSession;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockHttpSession;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

public class HttpSessionSecurityIntegrationTest {

    private UserRepository userRepository;
    private PushSubscriptionService pushSubscriptionService;
    private AuthService authService;
    private PasswordEncoder passwordEncoder;
    private AuthController authController;
    private MockMvc mockMvc;
    private ObjectMapper objectMapper;

    @BeforeEach
    void setUp() {
        userRepository = Mockito.mock(UserRepository.class);
        pushSubscriptionService = Mockito.mock(PushSubscriptionService.class);
        passwordEncoder = new BCryptPasswordEncoder();
        authService = new AuthService(userRepository, passwordEncoder);
        authController = new AuthController(authService, pushSubscriptionService);

        mockMvc = MockMvcBuilders.standaloneSetup(authController)
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
        objectMapper = new ObjectMapper();
    }

    @Test
    @DisplayName("Login creates active session with 15-minute idle timeout and USER_ID")
    void testLoginCreatesHttpSession() throws Exception {
        UserEntity user = new UserEntity("Test User", "test@budgetbuddy.vn", passwordEncoder.encode("password123"));
        user.setId(42);
        when(userRepository.findByEmailIgnoreCase("test@budgetbuddy.vn")).thenReturn(Optional.of(user));

        LoginRequest req = new LoginRequest("test@budgetbuddy.vn", "password123");
        MockHttpSession session = new MockHttpSession();

        MvcResult result = mockMvc.perform(post("/api/auth/login")
                        .session(session)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.user.id").value(42))
                .andExpect(jsonPath("$.user.email").value("test@budgetbuddy.vn"))
                .andReturn();

        HttpSession createdSession = result.getRequest().getSession(false);
        assertNotNull(createdSession, "HTTP session must be created upon login");
        assertEquals(42, createdSession.getAttribute(AuthController.SESSION_USER_ID_KEY));
        assertEquals(AuthController.SESSION_IDLE_TIMEOUT_SECONDS, createdSession.getMaxInactiveInterval(),
                "Session max inactive interval must be exactly 15 minutes (900 seconds)");
    }

    @Test
    @DisplayName("GET /api/auth/me returns authenticated user from active session without Authorization header")
    void testGetAuthMeWithSession() throws Exception {
        UserEntity user = new UserEntity("Session User", "session@budgetbuddy.vn", passwordEncoder.encode("secret"));
        user.setId(99);
        when(userRepository.findById(99)).thenReturn(Optional.of(user));

        MockHttpSession session = new MockHttpSession();
        session.setAttribute(AuthController.SESSION_USER_ID_KEY, 99);

        mockMvc.perform(get("/api/auth/me")
                        .session(session))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(99))
                .andExpect(jsonPath("$.email").value("session@budgetbuddy.vn"))
                .andExpect(jsonPath("$.name").value("Session User"));
    }

    @Test
    @DisplayName("GET /api/auth/me without session or token returns 401 Unauthorized")
    void testGetAuthMeUnauthenticated() throws Exception {
        mockMvc.perform(get("/api/auth/me"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("Logout invalidates active session")
    void testLogoutInvalidatesSession() throws Exception {
        UserEntity user = new UserEntity("Session User", "session@budgetbuddy.vn", passwordEncoder.encode("secret"));
        user.setId(99);
        when(userRepository.findById(99)).thenReturn(Optional.of(user));
        MockHttpSession session = new MockHttpSession();
        session.setAttribute(AuthController.SESSION_USER_ID_KEY, 99);

        mockMvc.perform(post("/api/auth/logout")
                        .session(session))
                .andExpect(status().isNoContent());

        assertTrue(session.isInvalid(), "Session must be invalidated upon logout");
    }
}

