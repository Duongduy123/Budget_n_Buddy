# Budget&Buddy backend

Java 17, Spring Boot 3.3.5, Maven and PostgreSQL/Flyway. Read [backend guidance](AGENTS.md), [project status](../docs/PROJECT_STATUS.md) and [canonical API contracts](../docs/FRONTEND-BACKEND-CONTRACT.md).

Run from this directory after configuring an authorized database/environment using `.env.example` as the safe template:

```powershell
# From the monorepo root
Set-Location backend
mvn spring-boot:run
```

`run.ps1` and `run.bat` also assume `backend/` as the working directory. Startup can apply migrations and start workers; do not run it merely to inspect documentation. Default API port is 8081. PostgreSQL is the active profile; the former H2 and automatically seeded demo-account instructions do not describe the normal runtime. `DataInitializer` is restricted to the `demo` profile.

Owned disposable frontend runtimes use [the canonical runtime guidance](../docs/group-budget/FRONTEND-INTEGRATION-RUNTIME.md) and root `scripts/compose-smoke/runtime.sh`. A new invocation requires its own assignment and identity. Release uses effective `postgres,release` configuration, explicit HTTPS origins and secure deployment prerequisites; development Compose is not a release configuration.

Standalone finance exists behind a default-OFF capability. Remaining work, accounting decisions and runtime handoff are in [package A of the final extension plan](../docs/MVP_FINAL_EXTENSION_PLAN.md). This documentation update did not start a runtime or execute tests/migrations.

## Cloudinary setup (avatar upload)

Avatar upload (`POST`/`DELETE /api/auth/me/avatar`) stores images in [Cloudinary](https://cloudinary.com). **Credentials are server-side only** and are not required to run the application: without them the app starts normally, everything else works and avatar upload answers `503 AVATAR_STORAGE_NOT_CONFIGURED` (nothing is faked or saved).

1. Create a free Cloudinary account. In the Console open *Settings -> API Keys* and note the **Cloud name**, **API Key** and **API Secret**.
2. Provide the three values as environment variables (local `.env` copied from `.env.example`, or the deployment's secret store; never commit them, never put them in the Flutter app):

   ```
   CLOUDINARY_CLOUD_NAME=<cloud name>
   CLOUDINARY_API_KEY=<api key>
   CLOUDINARY_API_SECRET=<api secret>
   ```

   All three are required together; a partial or invalid set (cloud name must match `[A-Za-z0-9_-]+`) keeps upload disabled and logs a warning without printing values. Restart the backend after changing them.
3. Allow outbound HTTPS from the backend to `api.cloudinary.com` / `res.cloudinary.com`. If a reverse proxy sits in front of the API, allow request bodies of at least 6 MB (e.g. nginx `client_max_body_size 6m`).
4. Smoke test with a real account: log in, `POST /api/auth/me/avatar` with a JPEG/PNG/WebP (`multipart/form-data`, part `file`, <= 5 MiB, <= 4096x4096) and open the returned `avatarUrl`. In the Cloudinary Media Library the asset appears under `budgetbuddy/avatars/user-<id>-<random>`. **This real-credential check has NOT been run by the development team** (no credentials were available); until the Human Owner runs it, treat the live Cloudinary integration as unverified.
5. Rotate the API secret in the Console if it was ever pasted into a chat, ticket or log.

Behaviour summary: the image is validated from its real bytes (JPEG/PNG/WebP, <= 5 MiB, <= 4096 px per side; extension and client MIME are not trusted), uploaded under a server-generated id in the dedicated `budgetbuddy/avatars/` namespace, then persisted (`users.avatar_url` HTTPS URL + `users.avatar_public_id`, Flyway V20). The previous asset is deleted only after the new one is committed, and only if it belongs to the same user. See [the API contract](../docs/FRONTEND-BACKEND-CONTRACT.md) and [HARDENING_SHARED_INTERFACE](../docs/HARDENING_SHARED_INTERFACE.md).
