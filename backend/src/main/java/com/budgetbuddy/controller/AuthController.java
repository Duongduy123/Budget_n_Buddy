package com.budgetbuddy.controller;

import com.budgetbuddy.dto.AuthResponse;
import com.budgetbuddy.dto.LoginRequest;
import com.budgetbuddy.dto.RegisterRequest;
import com.budgetbuddy.entity.UserEntity;
import com.budgetbuddy.service.AuthService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/login")
    public ResponseEntity<?> login(@RequestBody LoginRequest request) {
        try {
            AuthResponse response = authService.login(request);
            return ResponseEntity.ok(response);
        } catch (IllegalArgumentException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @PostMapping("/register")
    public ResponseEntity<?> register(@RequestBody RegisterRequest request) {
        try {
            AuthResponse response = authService.register(request);
            return ResponseEntity.ok(response);
        } catch (IllegalArgumentException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @GetMapping("/users/{id}")
    public ResponseEntity<?> getUser(@PathVariable String id) {
        return authService.getUserById(id)
                .map(user -> ResponseEntity.ok(new AuthResponse.UserDto(
                        user.getId(),
                        user.getName(),
                        user.getEmail(),
                        user.getCurrency(),
                        user.isNotificationsEnabled(),
                        user.isBudgetAlertsEnabled()
                )))
                .orElse(ResponseEntity.notFound().build());
    }
}
