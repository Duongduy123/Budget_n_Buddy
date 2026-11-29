package com.budgetbuddy.wallet;

import com.budgetbuddy.wallet.dto.CreateWalletRequest;
import com.budgetbuddy.wallet.dto.UpdateWalletRequest;
import com.budgetbuddy.wallet.dto.WalletDto;
import com.budgetbuddy.wallet.dto.WalletTransferRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.Set;

@Service
public class WalletService {

    @jakarta.persistence.PersistenceContext
    private jakarta.persistence.EntityManager entityManager;

    private java.util.Optional<WalletEntity> lockedWallet(Integer id, Integer userId) {
        var value = walletRepository.findLockedByIdAndUserId(id, userId);
        value.ifPresent(entity -> { if (entityManager != null) entityManager.refresh(entity); });
        return value;
    }

    private com.budgetbuddy.payment.FinancialMutationGuard mutationGuard;
    @org.springframework.beans.factory.annotation.Autowired
    public void setMutationGuard(com.budgetbuddy.payment.FinancialMutationGuard guard) { mutationGuard = guard; }

    private static final Set<String> ALLOWED_TYPES = Set.of("CASH", "BANK", "E_WALLET", "CREDIT_CARD");

    private final WalletRepository walletRepository;
    private WalletTransferRepository transferRepository;

    @org.springframework.beans.factory.annotation.Autowired
    public void setTransferRepository(WalletTransferRepository transferRepository) {
        this.transferRepository = transferRepository;
    }

    public WalletService(WalletRepository walletRepository) {
        this.walletRepository = walletRepository;
    }

    @Transactional(readOnly = true)
    public List<WalletDto> listWallets(Integer userId) {
        return walletRepository.findByUserIdOrderByIsDefaultDescIdAsc(userId).stream()
                .map(WalletDto::fromEntity)
                .toList();
    }

    @Transactional(readOnly = true)
    public WalletDto getWallet(Integer userId, Integer walletId) {
        WalletEntity wallet = walletRepository.findByIdAndUserId(walletId, userId)
                .orElseThrow(() -> new NoSuchElementException("Wallet not found: " + walletId));
        return WalletDto.fromEntity(wallet);
    }

    @Transactional(readOnly = true)
    public long getTotalBalance(Integer userId) {
        return walletRepository.findByUserIdOrderByIsDefaultDescIdAsc(userId).stream()
                .filter(w -> "VND".equals(w.getCurrency()))
                .mapToLong(w -> w.getBalance() != null ? w.getBalance() : 0L)
                .sum();
    }

    @Transactional
    public WalletDto createWallet(Integer userId, CreateWalletRequest request) {
        if (mutationGuard != null) mutationGuard.forUser(userId);
        String name = request.getName() != null ? request.getName().trim() : "";
        if (name.isEmpty()) {
            throw new IllegalArgumentException("Wallet name cannot be blank");
        }
        if (request.getBalance() != null && request.getBalance() < 0) {
            throw new IllegalArgumentException("Opening balance cannot be negative");
        }
        if (request.isLinked()) throw new IllegalArgumentException("External wallet connection is not available");
        if (request.getCurrency() != null && !request.getCurrency().isBlank()
                && !"VND".equalsIgnoreCase(request.getCurrency().trim())) {
            throw new IllegalArgumentException("New internal wallets currently support VND only");
        }
        String type = normalizeType(request.getWalletType());
        boolean makeDefault = request.isDefaultWallet() || walletRepository.countByUserId(userId) == 0;
        if (makeDefault) {
            clearDefaultFlag(userId);
        }

        WalletEntity entity = new WalletEntity(
                userId,
                name,
                type,
                request.getProvider() != null ? request.getProvider().trim().toUpperCase() : "MANUAL",
                request.getBalance() != null ? request.getBalance() : 0L,
                request.getCurrency() != null && !request.getCurrency().isBlank() ? request.getCurrency().trim().toUpperCase() : "VND",
                false,
                sanitizeMaskedAccount(request.getMaskedAccount()),
                makeDefault
        );
        return WalletDto.fromEntity(walletRepository.save(entity));
    }

    @Transactional
    public WalletDto updateWallet(Integer userId, Integer walletId, UpdateWalletRequest request) {
        if (mutationGuard != null) mutationGuard.forUser(userId);
        WalletEntity wallet = lockedWallet(walletId, userId)
                .orElseThrow(() -> new NoSuchElementException("Wallet not found: " + walletId));

        if (request.getName() != null && !request.getName().trim().isEmpty()) {
            wallet.setName(request.getName().trim());
        }
        if (request.getWalletType() != null && !request.getWalletType().isBlank()) {
            wallet.setWalletType(normalizeType(request.getWalletType()));
        }
        if (request.getProvider() != null) {
            wallet.setProvider(request.getProvider().trim().toUpperCase());
        }
        if (request.getBalance() != null) {
            throw new IllegalArgumentException("Balance cannot be changed through wallet metadata updates");
        }
        if (request.getCurrency() != null && !request.getCurrency().isBlank()) {
            if (!wallet.getCurrency().equals(request.getCurrency().trim().toUpperCase())) {
                throw new IllegalArgumentException("Wallet currency cannot be changed after creation");
            }
        }
        if (Boolean.TRUE.equals(request.getLinked())) {
            throw new IllegalArgumentException("External wallet connection is not available");
        }
        wallet.setLinked(false);
        if (request.getMaskedAccount() != null) {
            wallet.setMaskedAccount(sanitizeMaskedAccount(request.getMaskedAccount()));
        }
        if (Boolean.TRUE.equals(request.getDefaultWallet())) {
            clearDefaultFlag(userId);
            wallet.setDefault(true);
        } else if (Boolean.FALSE.equals(request.getDefaultWallet())) {
            wallet.setDefault(false);
        }

        return WalletDto.fromEntity(walletRepository.save(wallet));
    }

    @Transactional
    public WalletDto syncLinkedWallet(Integer userId, Integer walletId) {
        if (mutationGuard != null) mutationGuard.forUser(userId);
        WalletEntity wallet = lockedWallet(walletId, userId)
                .orElseThrow(() -> new NoSuchElementException("Wallet not found: " + walletId));
        throw new IllegalStateException("External wallet synchronization is not configured");
    }

    @Transactional
    public void deleteWallet(Integer userId, Integer walletId) {
        if (mutationGuard != null) mutationGuard.forUser(userId);
        WalletEntity wallet = lockedWallet(walletId, userId)
                .orElseThrow(() -> new NoSuchElementException("Wallet not found: " + walletId));
        boolean wasDefault = wallet.isDefault();
        if (entityManager != null && ((Number)entityManager.createNativeQuery("SELECT count(*) FROM transactions WHERE wallet_id=:id AND deleted_at IS NULL")
                .setParameter("id",walletId).getSingleResult()).longValue()>0) {
            throw new IllegalStateException("Wallet has active expenses; keep it available for expense corrections");
        }
        if (entityManager != null && ((Number)entityManager.createNativeQuery("SELECT count(*) FROM event_debt_balances WHERE receiving_wallet_id=:id AND remaining_amount>0")
                .setParameter("id", walletId).getSingleResult()).longValue()>0) {
            throw new IllegalStateException("Select another receiving wallet for outstanding debts before archiving");
        }
        if (wallet.getBalance() != 0) throw new IllegalStateException("Move the remaining balance before archiving this wallet");
        wallet.setDefault(false);
        wallet.archive();
        walletRepository.saveAndFlush(wallet);
        if (wasDefault) {
            walletRepository.findByUserIdOrderByIsDefaultDescIdAsc(userId).stream().findFirst().ifPresent(next -> {
                next.setDefault(true);
                walletRepository.save(next);
            });
        }
    }

    @Transactional
    public List<WalletDto> transfer(Integer userId, WalletTransferRequest request) {
        if (mutationGuard != null) mutationGuard.forUser(userId);
        if (request.getFromWalletId() == null || request.getToWalletId() == null
                || request.getAmount() == null || request.getAmount() <= 0) {
            throw new IllegalArgumentException("Wallet IDs and a positive amount are required");
        }
        if (request.getFromWalletId().equals(request.getToWalletId())) {
            throw new IllegalArgumentException("Source and destination wallets must differ");
        }
        var ids = java.util.stream.Stream.of(request.getFromWalletId(), request.getToWalletId()).sorted().toList();
        var locked = new java.util.HashMap<Integer, WalletEntity>();
        for (Integer id : ids) {
            locked.put(id, lockedWallet(id, userId)
                    .orElseThrow(() -> new NoSuchElementException("Wallet not found")));
        }
        WalletEntity source = locked.get(request.getFromWalletId());
        WalletEntity dest = locked.get(request.getToWalletId());
        if (!source.getCurrency().equals(dest.getCurrency())) {
            throw new IllegalArgumentException("Wallet currencies must match");
        }
        String key = request.getIdempotencyKey();
        if (key != null) {
            if (key.isBlank() || key.length() > 100) throw new IllegalArgumentException("Invalid transfer request key");
            if (transferRepository == null) throw new IllegalStateException("Transfer persistence is required");
            var previous = transferRepository.findByUserIdAndRequestKey(userId, key);
            if (previous.isPresent()) {
                if (!previous.get().matches(source.getId(), dest.getId(), request.getAmount())) {
                    throw new IllegalStateException("Transfer request key was already used for another transfer");
                }
                return List.of(WalletDto.fromEntity(source), WalletDto.fromEntity(dest));
            }
            transferRepository.saveAndFlush(new WalletTransferEntity(userId, key, source.getId(), dest.getId(), request.getAmount()));
        }
        long amount = request.getAmount();
        if (source.getBalance() < amount) {
            throw new IllegalArgumentException("Insufficient wallet balance");
        }
        source.setBalance(Math.subtractExact(source.getBalance(), amount));
        dest.setBalance(Math.addExact(dest.getBalance(), amount));
        walletRepository.save(source);
        walletRepository.save(dest);
        return List.of(WalletDto.fromEntity(source), WalletDto.fromEntity(dest));
    }

    @Transactional
    public void adjustBalanceForTransaction(Integer userId, Integer walletId, long delta) {
        if (mutationGuard != null) mutationGuard.forUser(userId);
        if (walletId == null || delta == 0L) {
            return;
        }
        WalletEntity wallet = lockedWallet(walletId, userId)
                .orElseThrow(() -> new IllegalArgumentException("Wallet not found or does not belong to user: " + walletId));
        long balance = Math.addExact(wallet.getBalance(), delta);
        if (balance < 0) throw new IllegalArgumentException("Insufficient wallet balance");
        wallet.setBalance(balance);
        walletRepository.save(wallet);
    }

    private void clearDefaultFlag(Integer userId) {
        walletRepository.findByUserIdOrderByIsDefaultDescIdAsc(userId).forEach(w -> {
            if (w.isDefault()) {
                w.setDefault(false);
                walletRepository.save(w);
            }
        });
    }

    private String normalizeType(String raw) {
        String type = (raw != null && !raw.isBlank()) ? raw.trim().toUpperCase() : "CASH";
        if (!ALLOWED_TYPES.contains(type)) {
            throw new IllegalArgumentException("Invalid wallet type: " + raw + ". Allowed: " + ALLOWED_TYPES);
        }
        return type;
    }

    private String sanitizeMaskedAccount(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String trimmed = raw.trim();
        if (trimmed.length() <= 4) {
            return "**** " + trimmed;
        }
        return "**** " + trimmed.substring(trimmed.length() - 4);
    }
}

