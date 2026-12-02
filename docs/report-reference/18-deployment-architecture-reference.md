# 18 — Deployment architecture reference

**Scope:** how the system is packaged and deployed, and where the testing/deployment track's documents live. **Nothing here is a deployment claim:** no public deployment, TLS issuance, hosted CI run or registry publication was performed. State: 2026-12-02. The release-engineering track works in the separate worktree `BudgetBuddy_Release` on branch **`feat/release-engineering`** (checkpoint `370c6f5` plus its uncommitted test/infrastructure delta, **without** Product's V20 and hardening code); its files are referenced below by repo-relative path on that branch (read-only, not copied; they may change before integration). All paths below were checked to exist on 2026-12-02 unless marked.

## 1. Packaging and runtime tooling

| Artifact | Purpose | Status |
|---|---|---|
| `backend/Dockerfile` (Product: base; Release branch: modified, Maven wrapper) | multi-stage build (Maven, Java 17), non-root runtime | exists; Release reports a passing wrapper-based Docker build |
| `frontend/Dockerfile` (Release branch) | pinned Flutter 3.47.6 build, Nginx static server | exists on the Release branch; build PASS there |
| `docker-compose.yml` | development stack (postgres + backend :8081, `backend/.env`) | development only, **not** a release deployment |
| `docker-compose.integration.yml`, `scripts/compose-smoke/{run.sh,runtime.sh,smoke.py}` | per-run isolated runtime (unique project, own DB/volume/network, loopback port, simulated AI/push, optional standalone-finance switch) | implemented & verified (used for all live evidence) |
| `docker-compose.production.yml`, `deploy/Caddyfile`, `deploy/production.env.example` (Release branch) | standalone production descriptor: PostgreSQL and backend without host ports, Caddy edge obtaining HTTPS for `PUBLIC_HOST` and proxying the frontend; placeholders only | prepared; **not deployed** |
| `docker-compose.demo.yml`, `scripts/demo/{seed_demo.py,frontend_runtime.py}`, `docs/demo/DEMO_ACCOUNTS.md` (Release branch) | disposable demo environment with an eight-account seed | prepared; seed verified there |
| `scripts/release/{backend_tests.py,export_openapi.py,verify_containers.py,backup.sh}` (Release branch) | owned PostgreSQL test runner, OpenAPI export, container checks, custom-format PostgreSQL backup | prepared |
| `.github/workflows/ci.yml` (jobs `backend`, `frontend`, `integration`) and `delivery.yml` ("Prepare release images", manual, optional GHCR publish after environment approval) (Release branch) | CI and image delivery | validated locally for syntax and equivalent commands; **GitHub Actions run NOT RUN** |
| `backend/.env.example`, `application-release.properties`, `ReleaseConfigurationGuard` (Product) | placeholders for server settings (including Cloudinary, push worker/transport, standalone flag); release profile that fails startup when unsafe | implemented; release guard verified by automated tests |

## 2. Target architecture (single private server; per `docs/deployment/DEPLOYMENT_GUIDE.md` on the Release branch)

```mermaid
flowchart LR
  U[Browser / mobile app] -->|HTTPS 443| E[Caddy edge<br/>certificate for PUBLIC_HOST]
  E -->|/| F[Frontend container<br/>Nginx, Flutter Web build]
  E -->|/api| B[Backend container<br/>profile postgres,release]
  B --> P[(PostgreSQL 16<br/>private network, volume, backups)]
  B -.optional.-> G[Gemini / FCM / Cloudinary]
  subgraph PrivateNet[Private Docker network, no host ports for backend or database]
    F
    B
    P
  end
```

Same-origin serving (static at `/`, API at `/api`) is the recommended topology for sessions and CSRF ([10](10-authentication-authorization-csrf.md)); `SERVER_FORWARD_HEADERS_STRATEGY=framework` is set only in this trusted private-proxy topology. Release order in that guide: select the accepted integrated commit and immutable image tags/digests; back up and rehearse migration/restore on a disposable copy; configure DNS and restricted secrets; start with `docker compose --env-file <restricted file> -f docker-compose.production.yml up -d`; verify health, HTTPS, login/CSRF, outsider denial and a disposable-user financial read-back; keep standalone finance OFF unless the Owner enables it. Those commands are owner-approved procedure text, **not executed**.

## 3. Configuration deployment must supply (names only)

| Group | Variables / settings |
|---|---|
| Database | `POSTGRES_USER`, `POSTGRES_PASSWORD` (unique, non-demo); backups via `scripts/release/backup.sh` |
| Edge and images | `PUBLIC_HOST`, immutable `BACKEND_IMAGE` and `FRONTEND_IMAGE`; frontend built with `API_BASE_URL=https://<host>/api` |
| Security | profile `postgres,release`; `BUDGETBUDDY_ALLOWED_ORIGINS` (explicit HTTPS); Secure cookies; documentation disabled; Flyway only |
| Modes and providers | `BUDGETBUDDY_AI_MODE`, `BUDGETBUDDY_AI_GEMINI_API_KEY`; `BUDGETBUDDY_PUSH_TRANSPORT_MODE` and FCM credentials (fails closed); `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` (from Product; avatar upload answers 503 without them) |
| Capability | `BUDGETBUDDY_GROUPS_STANDALONE_FINANCIAL_ENABLED` (default false; Owner decision) |
| Proxy | request bodies of at least 6 MB on `/api/auth/me/avatar` |

Secrets come from the deployment platform or a restricted environment file, never from Git; the full variable list for this track is `deploy/production.env.example` (Release branch). The Release branch's guide does not yet reflect Product's V20 and avatar variables beyond a mention of `CLOUDINARY_*`; reconciliation is an integration task (shared interface sections 2 and 5).

## 4. Documents of the testing/deployment track (read-only references on `feat/release-engineering`)

| Topic | Path |
|---|---|
| Deployment guide | `docs/deployment/DEPLOYMENT_GUIDE.md` |
| CI/CD guide | `docs/deployment/CI_CD_GUIDE.md` |
| Demo accounts | `docs/demo/DEMO_ACCOUNTS.md` |
| Test catalogue and execution guide | `docs/testing/TEST_CASE_CATALOG.md`, `docs/testing/TEST_EXECUTION_GUIDE.md`, `docs/testing/PRODUCTION_DEFECTS.md` |
| Final report (**exists**) | `docs/MVP_RELEASE_ENGINEERING_REPORT.md` |
| Evidence | `docs/evidence/RELEASE-ENGINEERING/` |

## 5. Status and limitations

| Item | Status |
|---|---|
| Isolated runtime tooling and its ownership/teardown rules | Implemented & verified |
| Docker builds, container routing, compose/workflow validation (Release branch) | PASS there (local checks) |
| Production deployment, TLS/proxy/session-cookie behaviour, hosted CI, GHCR, backup/restore on populated data, public activation | **NOT RUN** |
| Release readiness | **Not established** (the Release report says so); remaining items are listed in its "Remaining work" section and in the final delivery report |
| Integration | Product and Release worktrees are separate and uncommitted; neither contains the other's changes; the Owner accepts the exact integrated source before any release |
