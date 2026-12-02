# Deployment guide
Baseline: one server with Docker Engine + Compose supporting !reset/!override for test overlays, a public DNS name, ports 80/443 open, SSH restricted, and persistent backup storage. Production runs the standalone docker-compose.production.yml descriptor; it does not inherit developer containers, ports, passwords or .env files. No public deployment was performed.

## Images and configuration
Build backend from backend/Dockerfile (Maven 3.9.6, Java 17, non-root Java runtime). Build frontend from frontend/Dockerfile (exact Flutter revision checked against tag 3.47.6, Nginx static server). Supply an explicit public HTTPS API URL ending /api. Public Flutter variables contain no backend credentials. Nginx routes Flutter paths and proxies /api; entry bundles revalidate rather than serving an old application indefinitely.

The Caddy edge obtains HTTPS for PUBLIC_HOST and proxies the frontend. Backend and PostgreSQL have no host ports. Set SERVER_FORWARD_HEADERS_STRATEGY=framework only in this private trusted proxy topology. Verify forwarded HTTPS/session-cookie behavior in a real browser before acceptance. No release-security guarantee follows merely from a Compose render.

Copy deploy/production.env.example to a restricted file outside Git; replace every placeholder. Required: immutable backend/frontend image references, public host, unique database user/password, declared AI and push modes, and a restricted FCM credentials path. For simulated push mount an empty file; real FCM requires valid credentials and must fail closed on missing/invalid credentials. Real AI requires its API key. Cloudinary cloud name/key/secret are server-only; the integrated V20 application implements the frozen avatar contract. Blank provider variables produce explicit 503 without disabling other features; all three variables remain server-only.

## Deployment
1. Select the accepted integrated commit and immutable image digests/tags. Confirm tests, API contract and migrations match.
2. Back up an existing database and rehearse migration/restore against a disposable copy. Fresh production must never reuse demo/test databases.
3. Configure DNS and restricted environment/secret files. Use postgres,release, Flyway on, ddl-auto none, H2/docs off, explicit HTTPS origin and Secure cookies.
4. On the server:
```sh
docker compose --env-file /srv/budgetbuddy/production.env -f docker-compose.production.yml pull
docker compose --env-file /srv/budgetbuddy/production.env -f docker-compose.production.yml up -d
```
These commands are examples requiring explicit Owner deployment authorization; this assignment executed neither.
5. Observe PostgreSQL and backend health; Flyway validates/applies in backend startup. Do not run mixed old/new writers. Inspect redacted effective config and logs.
6. Verify HTTPS/static navigation, /api/health, login/session/CSRF, outsider denial, representative expense/payment and receipt read-backs on explicitly disposable acceptance users. Confirm public OpenAPI/Swagger are disabled.
7. Standalone finance remains OFF unless owner explicitly enables BUDGETBUDDY_GROUPS_STANDALONE_FINANCIAL_ENABLED. Real push/AI/avatar verification needs the authorized providers and test data. Mobile builds require the same public HTTPS API URL.

## Operations / rollback
Use scripts/release/backup.sh with absolute BB_BACKUP_DIR and restricted BB_PRODUCTION_ENV for custom-format PostgreSQL dumps. The helper uses a unique partial file, validates the archive before publishing, never overwrites an earlier dump, and returns nonzero while retaining failed partial output. Linux creates dumps with mode 0600; Windows permission semantics were not verified. Keep backups encrypted/restricted off-server and test restoration regularly. Restore into a fresh disposable database first with pg_restore --exit-on-error; compare migration history, debt equations, wallet totals and receipts before selecting a recovery target. Never restore over production without explicit maintenance authorization.

Pin images by commit identity/digest. If application-only rollback is schema-compatible, select the prior accepted images; otherwise stop writes and use a reviewed forward fix or coordinated database restore. Restoring old data can discard newer payments: identify and reconcile the recovery window explicitly. Never delete Flyway history or edit historical migrations.

Monitor /api/health, restarts, error rate, disk/backup age, worker backlog/lease failures and database growth. Avoid logging request tokens, credentials or SQL financial parameters. Docker logs and production environment renders are not safe artifacts until redacted. Use stop_grace_period for shutdown; retain the database volume. No down -v in the production procedure.

A local rehearsal (`scripts/release/rehearse_restore.py`) has restored the fictional eight-account demo to a fresh network-isolated PG16, compared 16 financial/schema tables and removed only its destination; the demo stayed unchanged. This verifies the dump/restore path on local Docker, not production-host permissions, encrypted off-server storage, a populated production migration, application startup after restore or recovery-window reconciliation. Do not substitute it for rehearsal against the selected deployment database.

## Release-candidate verification and mobile distribution

The integrated [candidate report](../RELEASE_CANDIDATE_REPORT.md) identifies the exact source, images, local validation and limitations. A local production-like stack verified HTTPS with an explicitly trusted temporary certificate and certificate validation enabled: Secure/HttpOnly/SameSite cookies, CSRF rejection/success, 5 MiB multipart plus overhead, oversize 413, private DB/backend, disabled backend docs and owned cleanup. This is not public DNS/certificate, real-provider or production-host acceptance.

Distributable Android builds must use `python scripts/release/android_release.py --api-url https://<public-host>/api --kind appbundle` after installing the pinned Flutter/Android toolchain and providing a restricted git-ignored frontend/android/key.properties whose storeFile is an absolute release keystore. All signing fields are mandatory; known debug keys and missing/private/plain-HTTP URLs are refused. The underlying Gradle sanity fallback must never be used for distribution. Ordinary CI app-debug.apk is explicitly non-distributable. No native release build or device run succeeded locally because the SDK is absent. iOS needs macOS/Xcode/pods and signing; real Keystore/Keychain behavior still requires device validation.

Keep the clean integrated demo on 5558 and baseline demo on 5557 separate from production. Neither its database nor its disposable credentials can become a release database or identity source. The populated V19-to-V20 sample preservation test is not a substitute for backup/restore/migration rehearsal against the selected production data.
