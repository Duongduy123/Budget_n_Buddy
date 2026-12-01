# Monorepo migration verification and context consolidation

2026-12-02 (Asia/Saigon). Documentation/path review only. Import was already performed by the owner and was **not repeated**.

## 1. Current Git verification

| Check | Observed result |
|---|---|
| Repository / branch | `D:/HCMUT/K261/dath-cnpm/ass/Budget_n_Buddy`, `integration/monorepo` |
| HEAD | `92b9a444a627f24a7c93cddbe9931485ceae8c90` — subtree import commit |
| Committed frontend tree | `git rev-parse 'HEAD:frontend'` = `5dc8c9a26de010878cba3feeaddb22f5730cc360` |
| Original frontend tree | `git rev-parse 'cb30cf3^{tree}'` = the same tree ID |
| Backend ancestry | `git merge-base --is-ancestor 12a209b HEAD` exited 0 |
| Frontend ancestry | `git merge-base --is-ancestor cb30cf3 HEAD` exited 0; full original ancestry retained, consistent with non-squashed import |
| Retirement checkpoint | `cdc21fa` appears immediately before import on the main history |
| Initial working tree | Three modified generated Windows files, below; not currently clean |

Initial modifications preserved byte-for-byte:

| Path under `frontend/windows/flutter/` | SHA-256 at entry |
|---|---|
| `generated_plugin_registrant.cc` | `e6f3e420c09cd0687117d137cb039aff4e2311103faabbc58317fb2e0b2874cb` |
| `generated_plugin_registrant.h` | `dbc11635d7b1ba1887adf40df5b83d634e9c3ab0bee34510c71528bb4d73602a` |
| `generated_plugins.cmake` | `96651e22f875c7056c938a64b94463b283f6ed58954e9282f4d308299ebfe800` |

The owner reported a clean tree immediately after import and an external backup of legacy local files. These are historical human attestations; the backup location/content was not inspected. Tree equality above is committed-tree equality, not a claim that the current working directory has no generated or ignored differences. Git emitted a permission warning for the user's global ignore file; repository ignore checks and the explicit directory inventory were still available.

## 2. Canonical locations and retained artifacts

| Location | Classification / treatment |
|---|---|
| `backend/` | Active backend; unchanged application source |
| `frontend/` | Sole active frontend; imported source/evidence retained |
| `docs/` | Canonical domain/API contracts and new current context/status/plan |
| `frontend/docs/` | Frontend design, implementation and independent-review history; old source identities/paths remain intact |
| `frontend/docs/backend-reference/` | Historical copies at recorded backend checkpoints; README now directs current work to root `docs/`; copied reports/contracts unchanged |
| `frontend-v2/budget_buddy_ui/` | Ignored retired local tree containing `.dart_tool`, `assets`, `build`, `lib`, pubspec files and README. Unknown user files retained; no deletion or reimport |
| `budget_buddy_flutter_ui.zip` | Ignored legacy local archive; retained, contents not treated as source authority |
| `frontend/plans/` | Earlier prototype plan/history; PROGRESS and NEXT_SESSION now route new work to canonical context |
| Root older handoffs/reviews, `report&diagrams/`, `review-evidence/` | Historical/domain supporting material retained; do not normalize old paths or duplicate reports |
| `.agentsroom/` | Local project/cache/mail/memory state; tracked `.gitignore`, remaining state ignored. Existing cached agent roles are historical tool state; canonical ownership is in AGENTS |
| `.claude/` | Ignored local MCP/hook settings with user-machine paths; no active legacy-frontend relocation reference found; left unchanged |
| `.vscode/` | Ignored Java editor settings, no frontend path adaptation needed; unchanged |

No original repository or unknown local file was removed. External original frontend repository and backup were not modified.

## 3. Context consolidation and path adaptations

Created `backend/AGENTS.md`, `frontend/AGENTS.md`, `docs/PROJECT_CONTEXT.md`, `docs/PROJECT_STATUS.md`, `docs/CONTEXT_INDEX.md`, this report and `docs/MVP_FINAL_EXTENSION_PLAN.md`. Extended root AGENTS without changing its five engineering guardrails. Ownership is Sonnet A frontend, Sonnet B backend/contracts/runtime, Astra cross-stack planning and optional bounded Sol verification.

Replaced stale mock-only root README and H2/demo backend README with short monorepo entry points, and expanded frontend README with its correct working directory. Added current-context pointers to the original GroupBudget design/plan, backend-reference index and old frontend progress/handoff. Recorded the approved extension in the canonical GroupBudget domain addendum and linked the pending API delta from the FE/BE contract. Original independent reviews, implementation reports and runtime handoffs were not rewritten.

| Active path/configuration inspected | Result / minimal action |
|---|---|
| Root Compose build context / env file | `./backend`, `backend/Dockerfile`, `./backend/.env` remain correct; no relocation edit |
| Dockerfile Maven/JAR paths | Relative to backend build context, unaffected by frontend import |
| `scripts/compose-smoke/run.sh`, `runtime.sh` | Derive root via script-relative `../..`; backend source/state paths remain valid. No edit/execution |
| `backend/run.ps1`, `run.bat` | Invoke Maven relative to caller cwd; README now explicitly requires `backend/`. No script behavior change |
| `frontend/pubspec.yaml`, `lib/`, `web/`, platform scaffolding | Project-relative layout preserved by equal imported tree; Flutter README uses `frontend/` |
| `frontend/lib/core/constants/api_constants.dart` | Build-time `API_BASE_URL` already supported; do not hard-code a historical runtime port |
| Ignored Flutter SDK/generated environment files | May contain original-machine absolute paths; regenerate through local Flutter tooling during an authorized build, not by editing caches here |
| `frontend/test_e2e_smoke.ps1`, `backend/test-api.ps1` | Retained older mutation scripts, not relocation tests. Frontend script's old bearer bootstrap/Trip cleanup assumptions are not the current integration protocol |
| `.agentsroom/`, `.claude/`, `.vscode/` | No stale active frontend directory reference requiring a tracked configuration edit found; preserve local state |

No application/build/runtime configuration needed a relocation change. Documentation is the adaptation: correct entry points, working directories, authority and historical classification. Old historical paths in evidence remain deliberate.

## 4. Validation and scope

Performed Git branch/tree/ancestry/status checks, repository ignore/legacy directory inventory, targeted source/contract/config reads, and local Markdown link/whitespace checks: **18 changed/new Markdown files, 169 local links, zero missing targets**. `git diff --check` passed after removing one newly introduced trailing-space marker. Protected tracked source, migrations, tests, reports/evidence and runtime scripts were hashed before/after: **892 files**, aggregate SHA-256 `917af263526c28a304af0d0b4082b0714d7f2dd5a3602e8e5d911a2074c56acc`, unchanged. The three pre-existing generated-file hashes above were also preserved.

Maven/Flutter builds and tests, database operations, Docker operations (including config rendering), browser/live integration, full regression and deployment: **NOT RUN**. No import, feature implementation, financial/security change, live financial mutation, commit, push or release activation. Retained milestone/P3-INT-01 results are historical evidence only. Final extension implementation remains assigned by the [two-package plan](MVP_FINAL_EXTENSION_PLAN.md), with Personal Budget basis and cash-history coverage explicitly unresolved.
