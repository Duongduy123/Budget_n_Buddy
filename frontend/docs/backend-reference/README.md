# Backend reference snapshots

> Monorepo classification (2026-12-02): these files are retained historical snapshots from the source identities below. Current API/domain authority is [the monorepo docs index](../../../docs/CONTEXT_INDEX.md), with backend source in `../../../backend/`. Do not edit the copied reports/contracts to track current behavior. The original provenance and historical runtime identities below are preserved; neither those ports nor the older branch name asserts current availability. New integration requires a fresh handoff from Sonnet B.

Read-only copies for frontend work. **The backend repository is authoritative**; these are not independent API specifications. Do not edit them here; refresh from the backend commit instead.

- Backend repository: `Budget_n_Buddy`, branch `feat/ai-interface`
- Accepted backend checkpoint: `d4f2b2b8b17278c67c02e9d575343f2757f45409`
- Provenance check (2026-12-01): normalised content hash of each committed file equals `git show d4f2b2b:<path>`

| Snapshot | Original backend path | Status |
|---|---|---|
| FRONTEND-BACKEND-CONTRACT.md | `docs/FRONTEND-BACKEND-CONTRACT.md` | Authoritative, committed at `d4f2b2b` |
| FRONTEND-BACKEND-CONTRACT-REVIEW.md | `docs/FRONTEND-BACKEND-CONTRACT-REVIEW.md` | Authoritative, committed |
| FRONTEND-FINANCIAL-ACTION-CONTRACT.md | `docs/FRONTEND-FINANCIAL-ACTION-CONTRACT.md` | Authoritative, committed |
| GB-05S-REVIEW-REPORT.md | `docs/group-budget/GB-05S-REVIEW-REPORT.md` | Review report, committed |
| GB-05S-IMPLEMENTATION-REPORT.md | `docs/group-budget/GB-05S-IMPLEMENTATION-REPORT.md` | Optional reference, committed |
| FRONTEND-INTEGRATION-RUNTIME.md | `docs/group-budget/FRONTEND-INTEGRATION-RUNTIME.md` | **Temporary operational handoff, uncommitted** (not part of `d4f2b2b`) |

## Runtime identity (historical; no current-status assertion)

The runtime is a **temporary, owner-controlled** resource. Its current identity and availability are defined only by the latest dated `FRONTEND-INTEGRATION-RUNTIME.md` from the backend agent (the resource owner, via its `runtime.sh` invocation). This README does not assert that any runtime is running.

| Runtime | Status | Details |
|---|---|---|
| First handoff | **Historical, superseded** (stopped; recreated by its owner) | `http://127.0.0.1:53784/api`, image `sha256:747a1cf6…4007` |
| Second handoff, last verified live integration | **Last verified on 2026-12-01 (UTC 03:10–03:14); current availability NOT verified here** | `http://127.0.0.1:62546/api` (Android emulator `http://10.0.2.2:62546/api`), image `sha256:e2938b4bf3b891d4fac4b06166f8730a858c82453286d4c3c417bd6bc94e3095`, backend `d4f2b2b8b17278c67c02e9d575343f2757f45409`, project `bbit-fe-sec-01`, run id `fe-sec-01` |

Common to both: profile `postgres`, CSRF enabled, loopback only. The frontend session must not start, restart, stop or tear down the runtime. Before using it, re-read the latest handoff and confirm health and identity with the owner.

*Correction (FE-SEC-03, R-02):* an earlier version of this section described the 53784 runtime as the current one and as "NOT currently running".
