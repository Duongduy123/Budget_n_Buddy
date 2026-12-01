# Frontend integration runtime (FE-SEC-01)

> **SUPERSEDED (P3-INT-01-BE):** this runtime was torn down; see `P3-INT-01-RUNTIME-HANDOFF.md`. Correction: its CORS origin was the Compose default `https://app.integration.example`, not localhost as stated below.

Owned, isolated backend for the bounded Sonnet A integration session. Sonnet A does **not** need to check out or modify the backend branch: use only the base URL below.

| Item | Value |
|---|---|
| Backend commit | `d4f2b2b8b17278c67c02e9d575343f2757f45409` (`feat(security): enforce release configuration and safe compose integration`; working tree clean when the image was built) |
| Image | `sha256:e2938b4bf3b891d4fac4b06166f8730a858c82453286d4c3c417bd6bc94e3095` (tag `bbit-fe-sec-01-backend:latest`), built by `backend/Dockerfile` |
| Backend container | `bbit-fe-sec-01-backend`, id `80f02f4623c7…`, health: healthy |
| Compose project / run id | `bbit-fe-sec-01` / `fe-sec-01` (unique; dedicated PostgreSQL 16 container, volume `bbit-fe-sec-01_bbit_pgdata`, network `bbit-fe-sec-01_default`) |
| **Base URL** | `http://127.0.0.1:62546/api` (loopback only; Android emulator: `http://10.0.2.2:62546/api`; physical devices cannot reach it) |
| Flutter | `--dart-define=API_BASE_URL=http://127.0.0.1:62546/api` |
| Profiles | `postgres` only (local HTTP). **CSRF enabled**; cookies not Secure (plain HTTP); CORS allows `http://localhost:*`/`127.0.0.1:*`; the `release` profile is deliberately not used (needs HTTPS origins/TLS) |
| Standalone finance | OFF (default capability); AI and push simulated; no development data or volume; no database port published |
| Database | disposable, empty apart from Flyway V1–V18 and system seed data; test-only credentials, random per run, never printed |
| Resource owner | the invocation of `scripts/compose-smoke/runtime.sh up fe-sec-01` by the backend agent; ownership record `backend/target/bbit-runs/fe-sec-01/runtime.txt` |


**Recovered 2026-12-01:** the original runtime had stopped (backend exit 143, PostgreSQL exit 0). It was recreated, not resumed: `runtime.sh down fe-sec-01` (owner record present) and `up fe-sec-01`, rebuilt from d4f2b2b. Old data was disposable and is gone; port and image id changed. Re-verified: health 200, Flyway 18, register without CSRF 403, csrf 200, profile/AI/push as above, only the backend port published on loopback.
Verified after startup: `/api/health` 200; Flyway 18 migrations applied; `POST /api/auth/register` without a CSRF token → 403; `/api/auth/csrf` → 200; profile/AI/push environment as above; a duplicate `up` with the same id was refused (exit 4) without touching the running stack. Not verified live here: browser or Flutter behavior (that is the purpose of the session), TLS, cross-site cookies.

## Authentication notes for the client (see the FE/BE contract)

Cookie-authenticated unsafe requests (including `POST /auth/login` and `/auth/register`) need `X-XSRF-TOKEN` from `GET /auth/csrf` bound to the same `SESSION` cookie; non-web clients must keep the cookie and token together. A validated bearer is exempt on protected routes. Login/register rotate the session ID; token invalidation is not guaranteed, so refetch the token after authentication changes. Do not replay financial requests with a new idempotency key.

## Procedure (authorized for this runtime only)

```bash
bash scripts/compose-smoke/runtime.sh status fe-sec-01     # ownership record, containers, health
bash scripts/compose-smoke/runtime.sh down fe-sec-01       # TEARDOWN: removes only this project's containers, volume, network, image and lock
```
`down` refuses (exit 5) unless the ownership record exists, never uses `--remove-orphans`, and verifies that nothing of the project remains (a failure is reported and the lock is kept). To start a different runtime use `runtime.sh up <new-run-id>`; an existing id or pre-existing resources are refused without deleting anything. The full smoke runner (`run.sh`) tears its own stack down and must not be used to keep a runtime alive. Data in this runtime is disposable and is destroyed by `down`.

`runtime.sh` is new and uncommitted (the accepted checkpoint contains `run.sh`); it reuses the accepted ownership policy rather than a new orchestration framework. It was exercised once (start, status, refused duplicate) and not through the fake-docker failure-injection suite.
