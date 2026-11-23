# Budget&Buddy Branch B — Engineering & Architectural Guardrails

## 1. Concurrency & Background Worker Fencing
- **Atomic Lease Ownership:** Background workers (alert evaluation, push delivery) must never commit side effects (e.g. notifications, alert states) if their processing lease expired or was superseded.
- **Lease Coordination:** Fencing must be enforced atomically at the database level using optimistic lease checks (`WHERE processing_lease_until = :claimedLeaseUntil AND processing_lease_until >= clock_timestamp()`).

## 2. Push Notification Error Semantics
- **Decoupled Decision Model:** Delivery retryability for a notification must never automatically imply deleting a device subscription.
  - `UNREGISTERED` (HTTP 410): Prune dead subscription from `push_subscriptions`.
  - `INVALID_ARGUMENT` (HTTP 400), `SENDER_ID_MISMATCH` (HTTP 403), `THIRD_PARTY_AUTH_ERROR` (HTTP 401): Mark notification delivery FAILED (non-retryable), but **PRESERVE** the device subscription.
  - `UNAVAILABLE` (HTTP 503), `INTERNAL` (HTTP 500), `QUOTA_EXCEEDED` (HTTP 429): Retry with bounded exponential backoff; **PRESERVE** the device subscription.

## 3. Third-Party Credentials & Fail-Closed Policy
- **Credential Resolution:** Real transport modes (e.g. FCM) resolve credentials in order:
  1. Configured file path (`budgetbuddy.push.fcm-credentials-path`)
  2. Configured JSON / Base64 (`budgetbuddy.push.fcm-credentials-json`)
  3. Google Application Default Credentials (`GOOGLE_APPLICATION_CREDENTIALS`)
- **Fail-Closed:** In `transport-mode=real`, if credentials are missing or invalid, fail closed immediately with `IllegalStateException`. Never silently fall back to simulation.
- **Simulation Mode:** `transport-mode=simulated` must operate offline without requiring credentials or external network access.

## 4. Environment Configuration (.env) & Secrets Management
- **Single Canonical Hook:** Spring Boot loads `.env` via `DotenvEnvironmentPostProcessor` (registered in `org.springframework.boot.env.EnvironmentPostProcessor.imports` at order `ConfigDataEnvironmentPostProcessor.ORDER + 1`).
- **Property Precedence:**
  1. Command-line arguments
  2. JVM System Properties
  3. OS Environment Variables (`systemEnvironment`)
  4. Local `.env` properties (`dotenvProperties`)
  5. `application.properties` defaults
- **Git & Log Safety:**
  - `.env`, `.env.*`, and `*service-account*.json` must be excluded in `.gitignore`.
  - Always provide `.env.example` templates with safe placeholders.
  - Never log raw registration tokens, keys, or service account credentials. Use database IDs (`sub.getId()`) in log messages and `[REDACTED]` in entity `toString()`.

## 5. Database & Flyway Migrations
- **V1 Immutability:** `V1__initial_schema.sql` is the frozen schema baseline. Never modify V1.
- **V2+ In-Place Migrations:** Schema evolutions must use new Flyway migrations (`V2__...sql`) with clean in-place alterations, preserving sequences, foreign keys, and audit triggers.
