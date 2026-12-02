package com.budgetbuddy.auth;

import com.budgetbuddy.auth.dto.AuthResponse;
import com.budgetbuddy.auth.dto.ChangePasswordRequest;
import com.budgetbuddy.auth.dto.LoginRequest;
import com.budgetbuddy.auth.dto.RegisterRequest;
import com.budgetbuddy.auth.dto.UpdateUserRequest;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;
import java.util.NoSuchElementException;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

@Service
public class AuthService {

    private com.budgetbuddy.payment.FinancialMutationGuard mutationGuard;
    @org.springframework.beans.factory.annotation.Autowired
    public void setMutationGuard(com.budgetbuddy.payment.FinancialMutationGuard guard) { mutationGuard = guard; }

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private record TokenSession(Integer userId, java.time.Instant expiresAt) {}
    private final Map<String, TokenSession> tokenSessionMap = new ConcurrentHashMap<>();
    private final org.springframework.jdbc.core.JdbcTemplate tokenDatabase;
    private static final java.time.Duration TOKEN_LIFETIME = java.time.Duration.ofHours(12);

    public AuthService(UserRepository userRepository, PasswordEncoder passwordEncoder) {
        this(userRepository, passwordEncoder, null);
    }

    @org.springframework.beans.factory.annotation.Autowired
    public AuthService(UserRepository userRepository, PasswordEncoder passwordEncoder,
                       org.springframework.jdbc.core.JdbcTemplate tokenDatabase) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.tokenDatabase = tokenDatabase;
    }

    @Transactional
    public AuthResponse login(LoginRequest request) {
        String email = request.getEmail() != null ? request.getEmail().trim() : "";
        UserEntity user = userRepository.findByEmailIgnoreCase(email)
                .filter(value -> value.getDeletedAt() == null)
                .orElseThrow(() -> new IllegalArgumentException("Invalid email or password"));
        if (mutationGuard != null) mutationGuard.forUser(user.getId());

        boolean matches = passwordEncoder.matches(request.getPassword(), user.getPassword())
                || (!isBcrypt(user.getPassword()) && user.getPassword().equals(request.getPassword()));

        if (!matches) {
            throw new IllegalArgumentException("Invalid email or password");
        }

        // Auto-upgrade plain text passwords to BCrypt
        if (!user.getPassword().startsWith("$2a$") && !user.getPassword().startsWith("$2b$") && !user.getPassword().startsWith("$2y$")) {
            user.setPassword(passwordEncoder.encode(request.getPassword()));
            userRepository.save(user);
        }

        String token = UUID.randomUUID().toString() + UUID.randomUUID().toString();
        registerToken(token, user.getId());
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
        String token = UUID.randomUUID().toString() + UUID.randomUUID().toString();
        registerToken(token, saved.getId());
        return new AuthResponse(token, saved);
    }

    public Integer getUserIdByToken(String token) {
        if (token == null || token.isBlank()) return null;
        if (tokenDatabase != null) {
            return tokenDatabase.query("SELECT b.user_id FROM auth_bearer_tokens b JOIN users u ON u.id=b.user_id AND u.deleted_at IS NULL WHERE token_hash = ? AND expires_at > clock_timestamp()",
                    (rs, row) -> rs.getInt(1), tokenHash(token)).stream().findFirst().orElse(null);
        }
        TokenSession session = tokenSessionMap.get(token);
        if (session == null) return null;
        if (!session.expiresAt().isAfter(java.time.Instant.now())) {
            tokenSessionMap.remove(token, session);
            return null;
        }
        return getUserById(session.userId()).isPresent() ? session.userId() : null;
    }

    public void registerToken(String token, Integer userId) {
        if (token == null || userId == null) return;
        java.time.Instant expiresAt = java.time.Instant.now().plus(TOKEN_LIFETIME);
        if (tokenDatabase != null) {
            tokenDatabase.update("DELETE FROM auth_bearer_tokens WHERE expires_at <= clock_timestamp()");
            tokenDatabase.update("INSERT INTO auth_bearer_tokens (token_hash, user_id, expires_at) VALUES (?, ?, ?) ON CONFLICT (token_hash) DO UPDATE SET user_id = EXCLUDED.user_id, expires_at = EXCLUDED.expires_at",
                    tokenHash(token), userId, java.sql.Timestamp.from(expiresAt));
        } else {
            tokenSessionMap.put(token, new TokenSession(userId, expiresAt));
        }
    }

    public void revokeToken(String token) {
        if (token == null) return;
        revokeTokenHash(tokenHash(token));
        tokenSessionMap.remove(token);
    }

    void revokeTokenHash(String tokenHash) {
        if (tokenDatabase != null) tokenDatabase.update("DELETE FROM auth_bearer_tokens WHERE token_hash = ?", tokenHash);
    }

    private void revokeUserTokens(Integer userId) {
        if (tokenDatabase != null) tokenDatabase.update("DELETE FROM auth_bearer_tokens WHERE user_id = ?", userId);
        tokenSessionMap.entrySet().removeIf(entry -> userId.equals(entry.getValue().userId()));
    }

    static String tokenHash(String token) {
        try {
            return java.util.HexFormat.of().formatHex(java.security.MessageDigest.getInstance("SHA-256")
                    .digest(token.getBytes(java.nio.charset.StandardCharsets.UTF_8)));
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private static boolean isBcrypt(String value) {
        return value.startsWith("$2a$") || value.startsWith("$2b$") || value.startsWith("$2y$");
    }

    public Optional<UserEntity> getUserById(Integer id) {
        return userRepository.findById(id).filter(value -> value.getDeletedAt() == null);
    }

    @Transactional
    public UserEntity updateUser(Integer id, UpdateUserRequest request) {
        if (mutationGuard != null) mutationGuard.forUser(id);
        UserEntity user = userRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("User not found: " + id));

        if (request.getName() != null && !request.getName().trim().isEmpty()) {
            user.setName(request.getName().trim());
        }
        // avatarUrl is no longer an input: arbitrary URL text is never accepted as an avatar source. The avatar is
        // changed only through POST/DELETE /api/auth/me/avatar (uploaded bytes). The field is ignored so clients that
        // echo a stale profile keep working; the response always carries the authoritative avatarUrl.
        if (request.getCurrency() != null && !request.getCurrency().trim().isEmpty()) {
            user.setCurrency(request.getCurrency().trim().toUpperCase());
        }
        if (request.getNotificationsEnabled() != null) {
            user.setNotificationsEnabled(request.getNotificationsEnabled());
        }
        if (request.getBudgetAlertsEnabled() != null) {
            user.setBudgetAlertsEnabled(request.getBudgetAlertsEnabled());
        }

        return userRepository.save(user);
    }

    @Transactional
    public void changePassword(Integer id, ChangePasswordRequest request) {
        if (mutationGuard != null) mutationGuard.forUser(id);
        UserEntity user = userRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("User not found: " + id));

        boolean matches = passwordEncoder.matches(request.getCurrentPassword(), user.getPassword())
                || (!isBcrypt(user.getPassword()) && user.getPassword().equals(request.getCurrentPassword()));
        if (!matches) {
            throw new IllegalArgumentException("Current password is incorrect");
        }
        if (request.getNewPassword() == null || request.getNewPassword().trim().length() < 6) {
            throw new IllegalArgumentException("New password must be at least 6 characters");
        }

        revokeUserTokens(id);
        user.setPassword(passwordEncoder.encode(request.getNewPassword().trim()));
        userRepository.save(user);
    }

    @Transactional
    public void deleteUser(Integer id) {
        if (mutationGuard != null) mutationGuard.forAccountClosure(id);
        UserEntity user = userRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("User not found: " + id));
        if (tokenDatabase != null) {
            // Prevent new FK-backed group records racing the deletion checks.
            tokenDatabase.queryForObject("SELECT id FROM users WHERE id = ? FOR UPDATE", Integer.class, id);
            Boolean ownsEvent = tokenDatabase.queryForObject("""
                    SELECT EXISTS (SELECT 1 FROM group_budgets WHERE owner_id = ? AND archived_at IS NULL)
                        OR EXISTS (SELECT 1 FROM trips WHERE created_by = ? AND archived_at IS NULL)
                    """, Boolean.class, id, id);
            if (Boolean.TRUE.equals(ownsEvent)) {
                throw new IllegalStateException("Transfer ownership or explicitly delete your events before deleting your account.");
            }
            Boolean hasGroupHistory = tokenDatabase.queryForObject("""
                    SELECT EXISTS (SELECT 1 FROM group_debt_balances
                        WHERE (debtor_user_id=? OR creditor_user_id=?) AND remaining_amount<>0)
                    """, Boolean.class, id, id);
            if (Boolean.TRUE.equals(hasGroupHistory)) {
                throw new IllegalStateException("Settle all payable and receivable obligations before closing your account");
            }
        }
        revokeUserTokens(id);
        if (tokenDatabase != null) {
            tokenDatabase.update("UPDATE group_budget_members SET left_at=COALESCE(left_at,clock_timestamp() AT TIME ZONE 'UTC') WHERE user_id=?",id);
            tokenDatabase.update("DELETE FROM push_subscriptions WHERE user_id=?",id);
            var pending = tokenDatabase.queryForList("SELECT id FROM debt_offset_proposals WHERE (proposer_user_id=? OR counterparty_user_id=?) AND status='PENDING'",Integer.class,id,id);
            for (int proposal : pending) {
                tokenDatabase.update("UPDATE debt_offset_proposals SET status='STALE',resolved_at=clock_timestamp() AT TIME ZONE 'UTC' WHERE id=?",proposal);
                tokenDatabase.update("""
                    INSERT INTO notifications(user_id,notification_type,title,message,offset_proposal_id,financial_event_key)
                    SELECT party,'OFFSET_STALE','Bù trừ công nợ','Một bên đã đóng tài khoản nên đề xuất không còn hiệu lực',id,'offset:'||id||':OFFSET_STALE'
                    FROM debt_offset_proposals p CROSS JOIN LATERAL (VALUES(p.proposer_user_id),(p.counterparty_user_id)) AS parties(party)
                    WHERE p.id=?
                    """,proposal);
            }
        }
        user.setDeletedAt(java.time.LocalDateTime.now(java.time.ZoneOffset.UTC));
        userRepository.save(user);
    }

    @Transactional(readOnly = true)
    public Map<String,Object> closureEligibility(int id) {
        Boolean owns=tokenDatabase.queryForObject("SELECT EXISTS(SELECT 1 FROM group_budgets WHERE owner_id=? AND archived_at IS NULL) OR EXISTS(SELECT 1 FROM trips WHERE created_by=? AND archived_at IS NULL)",Boolean.class,id,id);
        Boolean debt=tokenDatabase.queryForObject("SELECT EXISTS(SELECT 1 FROM group_debt_balances WHERE (debtor_user_id=? OR creditor_user_id=?) AND remaining_amount<>0)",Boolean.class,id,id);
        return Map.of("eligible",!Boolean.TRUE.equals(owns)&&!Boolean.TRUE.equals(debt),"ownsActiveGroup",Boolean.TRUE.equals(owns),"hasOutstandingDebt",Boolean.TRUE.equals(debt));
    }

    public AuthResponse.UserDto toUserDto(UserEntity user) {
        return new AuthResponse.UserDto(
                user.getId(),
                user.getName(),
                user.getEmail(),
                user.getAvatarUrl(),
                user.getCurrency(),
                user.isNotificationsEnabled(),
                user.isBudgetAlertsEnabled()
        );
    }
}
