package com.budgetbuddy.service;

import com.budgetbuddy.dto.AuthResponse;
import com.budgetbuddy.dto.LoginRequest;
import com.budgetbuddy.dto.RegisterRequest;
import com.budgetbuddy.entity.UserEntity;
import com.budgetbuddy.repository.UserRepository;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

@Service
public class AuthService {

    private final UserRepository userRepository;

    public AuthService(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    public AuthResponse login(LoginRequest request) {
        UserEntity user = userRepository.findByEmail(request.getEmail())
                .orElseThrow(() -> new IllegalArgumentException("Invalid email or password"));

        if (!user.getPassword().equals(request.getPassword())) {
            throw new IllegalArgumentException("Invalid email or password");
        }

        String token = "jwt_" + UUID.randomUUID().toString();
        return new AuthResponse(token, user);
    }

    public AuthResponse register(RegisterRequest request) {
        if (userRepository.findByEmail(request.getEmail()).isPresent()) {
            throw new IllegalArgumentException("Email is already registered");
        }

        String id = "user_" + UUID.randomUUID().toString().substring(0, 8);
        UserEntity newUser = new UserEntity(
                id,
                request.getName(),
                request.getEmail(),
                request.getPassword(),
                "VND",
                true,
                true,
                LocalDateTime.now()
        );

        userRepository.save(newUser);
        String token = "jwt_" + UUID.randomUUID().toString();
        return new AuthResponse(token, newUser);
    }

    public Optional<UserEntity> getUserById(String id) {
        return userRepository.findById(id);
    }
}

