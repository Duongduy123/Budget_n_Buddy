# P3-INT-01 backend integration runtime handoff

Written for Sonnet A (frontend final integration). No secrets are stored in this file.

| Item | Value |
|---|---|
| Backend commit | `d4f2b2b8b17278c67c02e9d575343f2757f45409` (branch `feat/ai-interface`); image built from it |
| Working tree | tracked files clean; untracked only: `docs/group-budget/{FDI-CONTRACT-CLARIFICATION-T06-B02,FRONTEND-INTEGRATION-RUNTIME,P3-INT-01-RUNTIME-HANDOFF}.md`, `scripts/compose-smoke/runtime.sh` (not committed or pushed) |
| Frontend checkpoint | `a2fa1c6ff1bf6572dbb53b6bfeef7dac86cefff2` (not inspected here) |
| **API_BASE_URL** | `http://127.0.0.1:62073/api` (Android emulator `http://10.0.2.2:62073/api`; physical devices cannot reach it) |
| Project / run id | `bbit-p3-int-01` / `p3-int-01` |
| Image | `sha256:08fe7c4a278df5f3435fe27607d26256716868db69e40b135793d88010cbf976` |
| Ownership | created by `scripts/compose-smoke/runtime.sh up p3-int-01` (backend agent); record `backend/target/bbit-runs/p3-int-01/runtime.txt` (ignored). Dedicated PostgreSQL 16 container, volume `bbit-p3-int-01_bbit_pgdata`, network `bbit-p3-int-01_default`; DB port not published; backend bound to loopback only |
| Replaced | the stopped, owned `fe-sec-01` runtime was removed with `runtime.sh down fe-sec-01`. Unrelated `bb-*` containers, the development volume `budget_n_buddy_postgres_data` and other volumes were not touched |

## Configuration
- Profile `postgres` only (local HTTP); no `release` profile (needs HTTPS/TLS).
- **CORS origins:** `http://localhost:*` and `http://127.0.0.1:*` (credentials allowed; preflight verified with `Origin: http://localhost:5555`, headers `content-type, x-xsrf-token`). Native Flutter clients do not use CORS. A Flutter web app on another host needs a different origin: restart with `BBIT_ALLOWED_ORIGINS=<origin> bash scripts/compose-smoke/runtime.sh up <new-id>`.
- **Auth:** cookie `SESSION` + CSRF. Call `GET /auth/csrf`, send the token in `X-XSRF-TOKEN` on every unsafe request, including `POST /auth/login` and `/auth/register`; keep cookie and token together and refetch the token after login/register. Register/login responses return `{token,user}`; a validated bearer (`Authorization: Bearer`) is exempt from CSRF on protected routes. Missing token gives 403; unauthenticated protected routes give 401. See `docs/FRONTEND-BACKEND-CONTRACT.md`.
- **AI:** `BUDGETBUDDY_AI_MODE=simulated` (no external model; canned/simulated responses). **Auto-write is OFF**: `budgetbuddy.ai.agent-auto-write` is not set in the runtime and defaults to `false` (`AgentToolExecutor.java:66`); AI actions stay proposals needing explicit execute. I did not exercise an AI chat call.
- **Push/notifications:** `BUDGETBUDDY_PUSH_TRANSPORT_MODE=simulated`; subscriptions and in-app notifications work, no real device push is sent.
- Standalone group finance: default OFF (capability flag); I did not probe it.

## Verification (this run, 2026-12-01)
Backend healthy: `GET /api/health` 200; Flyway 18 migrations applied (V1-V18); register and login 200 (new session); `GET /auth/me` 200; unauthenticated `/wallets` 401; authenticated `GET` 200 on `/wallets`, `/wallets/summary`, `/transactions?userId=1`, `/budgets`, `/categories`, `/group-budgets`, `/trips`, `/events`, `/notifications`, `/push-subscriptions`, `/templates`, `/wallet-transfers`. Not exercised: writes on wallet/transaction/budget/Event/membership/debt/payment, and no backend regression suite was rerun.

## Disposable accounts
Two accounts were registered through the API. Their emails/passwords are random and are in the **untracked** file `backend/target/bbit-runs/p3-int-01/accounts.txt` (one `email password` per line, ignored by git; destroyed with the runtime). Or register your own: `POST /auth/register {"name","email","password"}` with CSRF as above, using `@example.test` emails. All data is disposable; no real financial data.

## Known limitations and quirks (not blockers)
- `GET /api/transactions` requires a `userId` query parameter (any integer; the server uses the authenticated user). Omitting it returns a generic 500 instead of 400.
- Unknown paths such as `/api/ai/buddy/status` return 500 instead of 404 (generic handler). Real AI routes: `/api/ai/buddy/chat`, `/recommend-activities`, `/execute-action`, `/plans`.
- Transaction create/update responses may have null or stale `createdAt/updatedAt`; wallet-transfer key semantics: see `FDI-CONTRACT-CLARIFICATION-T06-B02.md`.
- No browser, TLS or cross-site cookie verification; local HTTP means cookies are not Secure.
- The Docker containers can stop when Docker Desktop restarts (the previous runtime exited 143 twice). Recover with `down` then `up` using a new id; data is lost.

## Commands
```bash
cd D:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy
bash scripts/compose-smoke/runtime.sh status p3-int-01   # record, containers, health
bash scripts/compose-smoke/runtime.sh down p3-int-01     # removes only this project's containers, volume, network, image, lock
```
`down` refuses unless the ownership record exists and verifies nothing of the project remains.
