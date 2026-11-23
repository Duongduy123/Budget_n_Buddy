package com.budgetbuddy.service;

import com.budgetbuddy.dto.AuthResponse;
import com.budgetbuddy.dto.LoginRequest;
import com.budgetbuddy.dto.RegisterRequest;
import com.budgetbuddy.dto.UpdateUserRequest;
import com.budgetbuddy.entity.UserEntity;
import com.budgetbuddy.repository.UserRepository;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

@Service
public class AuthService {

    private final UserRepository userRepository;
    /** Guest members (people added to a trip without an account) use this reserved e-mail suffix and cannot log in. */
    public static final String GUEST_EMAIL_SUFFIX = "@guest.invalid";

    private final PasswordEncoder passwordEncoder;
    private final Map<String, Integer> tokenSessionMap = new ConcurrentHashMap<>();

    public AuthService(UserRepository userRepository, PasswordEncoder passwordEncoder) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
    }

    @Transactional
    public AuthResponse login(LoginRequest request) {
        String email = request.getEmail() != null ? request.getEmail().trim() : "";
        if (email.toLowerCase().endsWith(GUEST_EMAIL_SUFFIX)) {
            throw new IllegalArgumentException("Invalid email or password");
        }
        UserEntity user = userRepository.findByEmailIgnoreCase(email)
                .orElseThrow(() -> new IllegalArgumentException("Invalid email or password"));

        boolean matches = passwordEncoder.matches(request.getPassword(), user.getPassword())
                || user.getPassword().equals(request.getPassword()); // backwards compatibility

        if (!matches) {
            throw new IllegalArgumentException("Invalid email or password");
        }

        // Auto-upgrade plain text passwords to BCrypt
        if (!user.getPassword().startsWith("$2a$") && !user.getPassword().startsWith("$2b$") && !user.getPassword().startsWith("$2y$")) {
            user.setPassword(passwordEncoder.encode(request.getPassword()));
            userRepository.save(user);
        }

        String token = "jwt_" + UUID.randomUUID().toString();
        tokenSessionMap.put(token, user.getId());
        return new AuthResponse(token, user);
    }

    @Transactional
    public AuthResponse register(RegisterRequest request) {
        String name = request.getName() != null ? request.getName().trim() : "";
        String email = request.getEmail() != null ? request.getEmail().trim().toLowerCase() : "";

        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new IllegalArgumentException("Email is already registered");
        }

        // Database-generated identity ID and trigger-assigned audit timestamps
        UserEntity newUser = new UserEntity(
                name,
                email,
                passwordEncoder.encode(request.getPassword())
        );

        UserEntity saved = userRepository.save(newUser);
        String token = "jwt_" + UUID.randomUUID().toString();
        tokenSessionMap.put(token, saved.getId());
        return new AuthResponse(token, saved);
    }

    public Integer getUserIdByToken(String token) {
        if (token == null) return null;
        return tokenSessionMap.get(token);
    }

    public void registerToken(String token, Integer userId) {
        if (token != null && userId != null) {
            tokenSessionMap.put(token, userId);
        }
    }

    public void revokeToken(String token) {
        if (token != null) {
            tokenSessionMap.remove(token);
        }
    }

    public Optional<UserEntity> getUserById(Integer id) {
        return userRepository.findById(id);
    }

    @Transactional
    public UserEntity updateUser(Integer id, UpdateUserRequest request) {
        UserEntity user = userRepository.findById(id)
                .orElseThrow(() -> new java.util.NoSuchElementException("User not found: " + id));

        if (request.getName() != null && !request.getName().trim().isEmpty()) {
            user.setName(request.getName().trim());
        }
        if (request.getAvatarUrl() != null) {
            user.setAvatarUrl(request.getAvatarUrl());
        }
        if (request.getCurrency() != null && !request.getCurrency().trim().isEmpty()) {
            user.setCurrency(request.getCurrency().trim());
        }
        if (request.getNotificationsEnabled() != null) {
            user.setNotificationsEnabled(request.getNotificationsEnabled());
        }
        if (request.getBudgetAlertsEnabled() != null) {
            user.setBudgetAlertsEnabled(request.getBudgetAlertsEnabled());
        }

        return userRepository.save(user);
    }
}
