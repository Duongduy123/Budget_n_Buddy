# FDI backend contract clarification: timestamps (T06) and own-wallet transfer recovery (B02)

Audience: Sonnet A (Flutter), for T04/T05. Read-only source inspection at backend commit `d4f2b2b`. **Nothing here was exercised against the running runtime** (that would have mutated its database); every statement is "source" evidence unless marked otherwise. Paths are under `backend/src/main/java/com/budgetbuddy/`.

## A. T06 — `createdAt` / `updatedAt`

### A1. Where the values come from
- Columns are `TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL` on `transactions` and `budgets` (V1). A trigger (`set_audit_timestamps`, V1) sets both on INSERT and only `updatedAt` on UPDATE, using `clock_timestamp() AT TIME ZONE 'UTC'`. **Stored values are UTC wall-clock.**
- The JPA fields are `@Column(insertable=false, updatable=false)` with no `@Generated` (`transaction/TransactionEntity.java:81-85`, `budget/BudgetEntity.java:46-50`). Hibernate therefore does **not** read the trigger-set values back after a save. The repository's own test refreshes the entity first to see them (`BudgetAndTransactionPersistenceIntegrationTest.java:259-261`, "em.refresh(tx)").

### A2. Serialization format and timezone
- Type is `java.time.LocalDateTime`, serialized by Spring Boot's default Jackson (no `spring.jackson.*` override, no `@JsonFormat` on these fields): an ISO-8601 string **without offset or `Z`**, e.g. `"2026-12-01T03:09:17.468132"`.
- Fraction digits are variable (0 to 6; the JDK formatter drops trailing zeros and omits the fraction when it is zero). Parse leniently; do not use a fixed-length pattern.
- Semantics: audit timestamps are **UTC** even though the string carries no zone. Treat as UTC when parsing, convert to local only for display. (Source and JDK behavior; format not captured from a live response.)
- Caution: the transaction `date` field is a client-supplied local date-time stored as given, with no zone conversion. Do not assume `date` and `createdAt` share a zone.

### A3. Per endpoint
| Response | Shape | `createdAt` / `updatedAt` |
|---|---|---|
| `GET /api/transactions` (list), `GET /api/transactions/{id}` (detail) | `TransactionEntity` serialized directly (`TransactionController.java:27-54`; the `TransactionDto` class is not used here) | Loaded from the database: present and non-null in practice. |
| `POST /api/transactions` (201) | the entity returned by `save()` (`TransactionService.java:208`, `TransactionController.java:56-63`) | **Expected `null`** for both (never refreshed after the IDENTITY insert). If the request body contains these fields, Jackson binds them into the entity and the response **echoes the client's value** (they are not persisted). Do not send them. |
| `PUT /api/transactions/{id}` (200) | the entity returned by `save()` (`TransactionService.java:329`) | Present only if the entity was loaded from the database in this request, and then `updatedAt` is the **pre-update** value (the trigger runs at flush, with no refresh afterwards). Not reliable. |
| Group-scoped transaction endpoints (`/api/groups/**`, trip transactions) | `TransactionDto.fromEntity(...)` (`transaction/dto/TransactionDto.java:47-67`) | Same entity values, so the same null/stale risk on mutations; list/detail are populated. |
| `/api/budgets`, `/api/budgets/month`, POST/PUT `/api/budgets` | `BudgetDto` record: `id, userId, year, month, totalLimit, categoryLimits` (`budget/BudgetDto.java:7-8`) | **The personal budget has no `createdAt`/`updatedAt` field at all** in any response. Nested `categoryLimits` are serialized `BudgetCategoryLimitEntity` objects and may carry their own `createdAt`/`updatedAt` (`BudgetCategoryLimitEntity.java:30-33`); do not rely on them. |
| Group budget (`GET/PUT .../group-budget` via `TripController.java:199-217`) | `GroupBudgetDto`: `LocalDateTime createdAt, updatedAt` (`event/dto/GroupBudgetDto.java:12-13`) | Same type and format; mutation-response population not examined. |

### A4. Rules for Flutter (T06)
1. Model `createdAt` and `updatedAt` as **nullable** `DateTime?` on transactions, and as **absent** on personal budgets. Absence/null is a legitimate backend state, not a parse failure.
2. Parse as UTC (`DateTime.parse(s + 'Z')` when the string has no offset), tolerating 0-6 fraction digits.
3. Never use them for ordering, conflict detection or optimistic concurrency; they are display/audit data only. No `ETag`, `If-Match` or version field exists for transactions or personal budgets.
4. After a transaction create/update, if the timestamps are needed, refetch `GET /api/transactions/{id}`. Otherwise ignore the mutation response's timestamps.

Sanitized examples (shape only; ids and amounts are illustrative):
```json
// GET /api/transactions/42  (populated)
{"id":42,"userId":7,"categoryId":3,"amount":45000,"date":"2026-12-01T09:30:00",
 "note":"coffee","inputSource":"MANUAL","walletId":5,
 "createdAt":"2026-12-01T03:09:17.468132","updatedAt":"2026-12-01T03:09:17.468132", "...":"..."}
// POST /api/transactions  201  (expected)
{"id":43,"userId":7,"amount":45000,"date":"2026-12-01T09:30:00","createdAt":null,"updatedAt":null, "...":"..."}
// GET /api/budgets/month?...  (no timestamp fields)
{"id":9,"userId":7,"year":2026,"month":12,"totalLimit":5000000,"categoryLimits":[ ... ]}
```
**Not verified:** the exact null/stale behavior of POST/PUT responses and the exact fraction digits were derived from source and the refresh-in-test evidence. A one-shot check on a disposable user in the runtime would confirm them; it was out of scope here (no database mutation).

## B. B02 — `POST /api/wallets/transfer`

Source: `wallet/WalletController.java:120-129`, `wallet/WalletService.java:176-219`, `wallet/WalletTransferEntity.java`, `wallet/dto/WalletTransferRequest.java`, migration V9.

### B1. Implemented guarantees
| Topic | Behavior |
|---|---|
| Key location / format | JSON **body** field `idempotencyKey` (not a header). Optional string; must be non-blank and at most 100 characters (else 400 `Invalid transfer request key`). No other format rule. |
| Key optional | **Absent key means no duplicate protection at all**; a retry applies the transfer twice. The client must always send one. |
| Scope | `(authenticated userId, idempotencyKey)`, unique in the database (`uq_wallet_transfer_request`, V9). Keys are not shared across users. |
| Payload identity | `fromWalletId`, `toWalletId`, `amount` only. |
| Same key, same payload | Not re-applied. Returns **200** with the two wallets' **current** balances (`[source, destination]` `WalletDto` list), not a snapshot of the original response. |
| Same key, different payload | **409** with `message: "Transfer request key was already used for another transfer"` (`IllegalStateException` mapped by `GlobalExceptionHandler`; no machine-readable `code`). Swapping from/to counts as different. |
| Concurrent duplicates | Both requests lock the two wallets in ascending-id order (pessimistic write lock), so they serialize. The second sees the committed key and replays without moving money. The unique constraint is a backstop (a violation would surface as 409 `RESOURCE_CONFLICT`). |
| Atomicity | The key row and the balance change commit or roll back together in one transaction. A rejected transfer (for example insufficient balance, 400) leaves **no** key, so the same key can be retried after fixing the cause. |
| Retention | The key row is kept indefinitely. No expiry or cleanup job was found; rows are removed only when the user is deleted (`ON DELETE CASCADE`). |
| Money input | Whole VND only; fractional or string amounts are rejected with 400 (strict deserializer). |
| Auth | Cookie sessions need the `X-XSRF-TOKEN` header as for any unsafe request; a validated bearer is exempt. |

Check order matters for error handling: required fields and wallet ownership/currency are validated **before** the key lookup, so a replay whose wallet was deleted afterward returns 404, not the original success.

### B2. Unsupported (do not build on these)
- No lookup of a transfer by key or id for **own-wallet** transfers. `/api/wallet-transfers/**` is the separate member-payment receipt flow; the contract says not to use it here (`FRONTEND-BACKEND-CONTRACT.md:167-170`).
- No transfer history/list endpoint, no transaction row, and no receipt are created for an own-wallet transfer. The only persisted trace is the `wallet_transfers` key row, which is not exposed by any endpoint.
- Balance comparison is **not** a safe reconciliation: other activity can change balances, and you cannot tell whether your transfer was applied.
- No `Idempotency-Key` header, no "replayed" indicator in the response (replay is indistinguishable from first success), no key expiry semantics.

### B3. Recovery after timeout or lost response
The only supported recovery is **resend the identical request with the same key** (same wallets and amount):
1. Generate the key once per user intent (for example a UUID, 36 characters) **before** the first send and persist it with the pending operation so an app restart can reuse it.
2. On timeout, connection loss, or a 5xx where the outcome is unknown: retry with the same key and body. A 200 means the transfer is applied exactly once (display the returned balances).
3. If the retry gets 409 `...already used for another transfer`, the body changed; this is a client bug. Do not generate a new key to "fix" it.
4. On a 400 (validation, insufficient balance) nothing was applied; the same key may be reused after the user corrects the input, or a new key for a new intent.
5. Do not mint a new key for a retry of an uncertain attempt; that is the double-transfer failure.
6. Never reuse a key for a different transfer, even later (retention is indefinite).
7. After a replayed 200, refresh `GET /api/wallets` for authoritative balances; the returned balances reflect the moment of the replay.

Not verified against the runtime: HTTP-level replay was not re-run for this note. The repository's `MilestoneHttpAcceptanceTest` covers own-wallet transfer input validation (invalid money 400, no `wallet_transfers` row); I did not re-examine replay coverage.
