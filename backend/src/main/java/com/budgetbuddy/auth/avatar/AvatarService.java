package com.budgetbuddy.auth.avatar;

import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.auth.dto.AuthResponse;
import com.budgetbuddy.payment.FinancialMutationGuard;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;

/**
 * Current-user avatar workflow. Order of effects (the existing avatar is never lost to a failure):
 * validate bytes -> upload the NEW asset -> in ONE short transaction lock the user row and persist new url/public id
 * -> only after commit delete the OLD asset, and only when its public id is in this user's own namespace.
 * If the local persist fails after the remote upload, the just-uploaded asset is deleted (best effort).
 * The remote call never runs inside the database transaction.
 */
@Service
public class AvatarService {
    private static final Logger log = LoggerFactory.getLogger(AvatarService.class);

    private final AvatarStorage storage;
    private final UserRepository users;
    private final AuthService authService;
    private final FinancialMutationGuard guard;
    private final TransactionTemplate tx;

    public AvatarService(AvatarStorage storage, UserRepository users, AuthService authService,
                         FinancialMutationGuard guard, PlatformTransactionManager transactionManager) {
        this.storage = storage;
        this.users = users;
        this.authService = authService;
        this.guard = guard;
        this.tx = new TransactionTemplate(transactionManager);
    }

    public AuthResponse.UserDto replace(int userId, MultipartFile file) {
        if (!storage.isConfigured()) throw AvatarException.notConfigured();
        if (file == null || file.isEmpty()) throw AvatarException.invalid("Image is empty");
        if (file.getSize() > AvatarImageValidator.MAX_BYTES) throw AvatarException.tooLarge();
        byte[] bytes;
        try (var in = file.getInputStream()) {
            bytes = in.readNBytes(AvatarImageValidator.MAX_BYTES + 1);
        } catch (IOException e) {
            throw AvatarException.invalid("The upload could not be read");
        }
        AvatarImageValidator.validate(bytes, file.getContentType());

        AvatarStorage.StoredAvatar stored = storage.upload(userId, bytes);
        if (!AvatarStorage.ownedBy(userId, stored.publicId()) || stored.url() == null || !stored.url().startsWith("https://")) {
            cleanup(userId, stored.publicId(), "unexpected storage result");
            throw AvatarException.uploadFailed();
        }
        String previous;
        UserEntity saved;
        try {
            Object[] result = tx.execute(status -> {
                guard.forUser(userId);
                UserEntity user = users.findById(userId).filter(u -> u.getDeletedAt() == null)
                        .orElseThrow(() -> new java.util.NoSuchElementException("User not found"));
                String old = user.getAvatarPublicId();
                user.setAvatarUrl(stored.url());
                user.setAvatarPublicId(stored.publicId());
                return new Object[]{old, users.saveAndFlush(user)};
            });
            previous = (String) result[0];
            saved = (UserEntity) result[1];
        } catch (RuntimeException e) {
            cleanup(userId, stored.publicId(), "local persistence failed");
            if (e instanceof java.util.NoSuchElementException) throw e;
            log.warn("Avatar persistence failed for user {} ({})", userId, e.getClass().getSimpleName());
            throw AvatarException.persistenceFailed();
        }
        if (previous != null && !previous.equals(stored.publicId())) cleanup(userId, previous, "replaced avatar");
        return authService.toUserDto(saved);
    }

    /** Removes the avatar. Idempotent: no avatar -> unchanged 200. Remote deletion happens only after the commit. */
    public AuthResponse.UserDto remove(int userId) {
        String previous;
        UserEntity saved;
        Object[] result = tx.execute(status -> {
            guard.forUser(userId);
            UserEntity user = users.findById(userId).filter(u -> u.getDeletedAt() == null)
                    .orElseThrow(() -> new java.util.NoSuchElementException("User not found"));
            String old = user.getAvatarPublicId();
            if (user.getAvatarUrl() == null && old == null) return new Object[]{null, user};
            user.setAvatarUrl(null);
            user.setAvatarPublicId(null);
            return new Object[]{old, users.saveAndFlush(user)};
        });
        previous = (String) result[0];
        saved = (UserEntity) result[1];
        if (previous != null) cleanup(userId, previous, "removed avatar");
        return authService.toUserDto(saved);
    }

    /**
     * After account closure: delete the asset the closed account owned and clear the reference (best effort,
     * never throws; the account closure has already committed).
     */
    public void purgeAfterClosure(int userId) {
        try {
            String publicId = users.findById(userId).map(UserEntity::getAvatarPublicId).orElse(null);
            if (publicId == null) return;
            tx.executeWithoutResult(status -> users.findById(userId).ifPresent(u -> {
                u.setAvatarPublicId(null);
                u.setAvatarUrl(null);
                users.saveAndFlush(u);
            }));
            cleanup(userId, publicId, "account closed");
        } catch (RuntimeException e) {
            log.warn("Avatar purge after closure failed for user {} ({})", userId, e.getClass().getSimpleName());
        }
    }

    private void cleanup(int userId, String publicId, String reason) {
        if (publicId == null) return;
        if (!AvatarStorage.ownedBy(userId, publicId)) {
            log.warn("Refusing to delete avatar asset outside user {} namespace ({})", userId, reason);
            return;
        }
        try {
            storage.delete(publicId);
        } catch (RuntimeException e) {
            // Orphaned asset: the id is not secret-bearing; operators can remove it by id.
            log.warn("Avatar asset cleanup failed for user {} ({}): asset {} may remain", userId, reason, publicId);
        }
    }
}
