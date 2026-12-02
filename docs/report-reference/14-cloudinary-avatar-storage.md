# 14 — Cloudinary avatar storage architecture

**Scope:** user avatar upload, validation, Cloudinary storage, persistence and client refresh. **Status (2026-12-02):** backend implemented and verified with a throwaway storage test double and without Cloudinary variables; Flutter flow implemented; **real Cloudinary upload: NOT RUN** (no credentials). Sources: `backend/src/main/java/com/budgetbuddy/auth/avatar/`, [HARDENING_SHARED_INTERFACE.md](../HARDENING_SHARED_INTERFACE.md) section 1, [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md) (avatar addendum), evidence `docs/evidence/MVP-HARDENING/avatar/`, `backend/README.md` ("Cloudinary setup").

## 1. Baseline before hardening

`users.avatar_url TEXT NULL` (V7), returned by `GET /api/auth/me`; `PUT /api/auth/me` accepted an arbitrary `avatarUrl` string; the client renders `UserProfile.avatarUrl` in `brand_header`, dashboard and profile with a placeholder; `image_picker` already a dependency (receipt images).

## 2. Implemented design (backend)

| Aspect | Implementation |
|---|---|
| Endpoints | `POST /api/auth/me/avatar` (multipart part `file`) and `DELETE /api/auth/me/avatar` (`AvatarController`); response = the same user object as `GET /api/auth/me`; actor from authentication only; CSRF/Bearer rules as for every write ([10](10-authentication-authorization-csrf.md)) |
| Validation (`AvatarImageValidator`) | size ≤ 5 MiB (`MAX_BYTES`), decoded width and height ≤ 4096 px (`MAX_DIMENSION`); JPEG/PNG/WebP decided from the real bytes, not the file extension or client MIME; malformed/truncated images rejected; no remote URL input |
| Storage abstraction | `AvatarStorage` interface with `CloudinaryAvatarStorage` (Cloudinary Java SDK `cloudinary-http5` 2.3.2) and `UnconfiguredAvatarStorage`; chosen by `AvatarStorageConfiguration` |
| Credentials | `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` mapped to `budgetbuddy.avatar.cloudinary.*`; placeholders in `backend/.env.example`; values never logged; a partial or malformed configuration keeps the feature disabled |
| Unconfigured behaviour | the app starts and works normally; avatar upload answers **503 `AVATAR_STORAGE_NOT_CONFIGURED`**; nothing is fabricated and no fake URL is saved |
| Asset identity | the server generates the Cloudinary public id `budgetbuddy/avatars/user-<userId>-<random>` (never client-supplied), `overwrite=false`, allowed formats jpg/png/webp, 15 s client timeout |
| Delivery URL | HTTPS only; version-stamped URL (cache-busting after replacement) with a 256x256 fill transformation; a non-HTTPS or unexpected upload response is discarded and the uploaded asset deleted |
| Persistence | `users.avatar_url` (URL) and `users.avatar_public_id` (V20: namespace check, partial unique index); legacy rows have a NULL public id and are never used to delete remote assets |
| Replacement order | validate → upload new → persist in one DB transaction (user lock via `FinancialMutationGuard`) → only after commit delete the previous asset, and only if its id is inside this user's namespace (`AvatarStorage.ownedBy`) |
| Failure handling | upload failure → 502 `AVATAR_UPLOAD_FAILED`, current avatar unchanged; remote success then local persistence failure → delete the just-uploaded asset (best effort) and return 500 `AVATAR_PERSISTENCE_FAILED`; cleanup failures are logged by asset id only (orphans are removable by id) |
| Removal | idempotent; clears the DB reference first, deletes the remote asset after commit; account closure purges the asset best effort |
| Error codes | 400 `INVALID_IMAGE`, 413 `IMAGE_TOO_LARGE`, 502 `AVATAR_UPLOAD_FAILED`, 503 `AVATAR_STORAGE_NOT_CONFIGURED`, 500 `AVATAR_PERSISTENCE_FAILED` (`AvatarException`, `AvatarExceptionAdvice`) |

```mermaid
sequenceDiagram
  participant F as Flutter picker + preview
  participant B as AvatarController / AvatarService
  participant C as Cloudinary
  participant DB as PostgreSQL
  F->>B: POST /api/auth/me/avatar (multipart, CSRF or Bearer)
  B->>B: storage configured? validate bytes, size, dimensions
  B->>C: upload (server-generated public id, server credentials)
  C-->>B: version + public id
  B->>DB: one transaction: set avatar_url + avatar_public_id
  alt persistence fails
    B->>C: delete the new asset (best effort)
    B-->>F: 500 AVATAR_PERSISTENCE_FAILED (old avatar intact)
  else committed
    B->>C: delete the previous own asset (best effort)
    B-->>F: 200 updated user (avatarUrl)
  end
```

## 3. Contract details (final)

| Item | Final behaviour |
|---|---|
| Validation (400 `INVALID_IMAGE`) | empty file; magic bytes not JPEG/PNG/WebP; declared Content-Type contradicting the real bytes (only absent, `application/octet-stream` or the matching image type accepted; the file extension is ignored); malformed or truncated image; width or height above 4096 px, checked from the header **before** decoding; animated WebP; request not multipart or part `file` missing |
| Size (413 `IMAGE_TOO_LARGE`) | above 5 MiB (`max-file-size=5MB`, `max-request-size=6MB`; reverse proxies must allow at least 6 MB on this route) |
| Decoding | JPEG/PNG are decoded subsampled so truncated data is rejected; WebP is validated structurally (RIFF/VP8/VP8L/VP8X) and finally checked by Cloudinary (`allowed_formats=jpg,png,webp`) |
| `DELETE` | 200 + user with `avatarUrl: null`; idempotent; works even when Cloudinary is not configured (the remote asset is deleted afterwards, best effort) |
| `PUT /api/auth/me`, `PUT /api/auth/users/{id}` | `avatarUrl` in the body is **ignored** (no 400, so stale clients keep working); the response carries the authoritative value |
| `avatarUrl` value | HTTPS Cloudinary delivery URL of a 256x256 face-aware derivative, version-stamped and containing a new random id on every replacement, so clients never show a stale image; `avatar_public_id` is never returned in any DTO |
| Auth | Bearer, or session cookie with `X-XSRF-TOKEN`; invalid Bearer → 401 without fallback; cookie without a valid token → 403 ([10](10-authentication-authorization-csrf.md)); no `SecurityConfig` change was needed |

## 4. Flutter flow (implemented)

`AvatarSheet` (`features/auth/presentation/widgets/avatar_sheet.dart`): pick with the existing `image_picker`, **preview**, explicit confirm, uploading / success / failure states, remove action. The upload goes through `ApiClient.postMultipart` (CSRF/Bearer rules, no manual content-type override). The profile state is refreshed from the backend's actual response; a failure keeps the previous avatar; HTTP 503 shows "Chưa cấu hình lưu trữ ảnh". `UserAvatar` (`core/widgets/user_avatar.dart`) renders HTTPS URLs only, decoded at display size and keyed by URL (cache-busting after replacement), with the existing initial-letter placeholder when none is set; used in the profile hero and header button. Real upload against Cloudinary and on-device/camera use are **NOT RUN**.

## 5. Verification (2026-12-02)

| Check | Result | Evidence |
|---|---|---|
| Runtime **without** `CLOUDINARY_*` (isolated Docker runtime, V1..V20 applied) | **7/7 PASS**: `503 AVATAR_STORAGE_NOT_CONFIGURED`, no fabricated URL saved, `DELETE` idempotent, application healthy | `avatar/results_http_unconfigured_runtime_7of7.txt` |
| Full HTTP contract with a throwaway storage test double (not part of `src/main`) | **53/53 PASS**: auth, CSRF on multipart, limits, spoofed type/extension, upload failure keeps the avatar, persistence-failure cleanup, replacement cleanup, user isolation, removal, `PUT avatarUrl` ignored, account closure | `avatar/results_http_fake_storage_53of53.txt`, `avatar/avatar_checks.py` |
| Validator corpus | **27/27 PASS**: valid JPEG/PNG/WebP, spoofed types, truncated, oversize bytes, oversize dimensions, decompression-bomb header, animated WebP | `avatar/validator_results.txt`, `ValidatorCheck.java` |
| URL / configuration / namespace guard | PASS offline: HTTPS versioned URL built by the real SDK without a network call, partial/invalid credentials refused, foreign or traversal ids refused | `avatar/url_and_config_checks.txt` |
| Migration V20 on a fresh database | **PASS**: V1..V20 applied (`users.avatar_public_id`, namespace CHECK, partial unique index) | runtime evidence |
| Real Cloudinary upload, replacement and remote deletion | **NOT RUN** (no credentials) | needs the Human Owner |

Tests the testing track should convert from these scripts are listed in [HARDENING_SHARED_INTERFACE.md](../HARDENING_SHARED_INTERFACE.md) section 5.

## 6. Human Owner setup (from `backend/README.md`, "Cloudinary setup")

1. Create a Cloudinary account; in the Console (*Settings → API Keys*) note the cloud name, API key and API secret.
2. Provide `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` as environment variables or through the deployment's secret store (never commit them, never put them in the Flutter app); all three are required together and the cloud name must match `[A-Za-z0-9_-]+`; restart the backend.
3. Allow outbound HTTPS to `api.cloudinary.com` and `res.cloudinary.com`; allow at least 6 MB request bodies on the API route behind any proxy.
4. Smoke test: log in, `POST /api/auth/me/avatar` with a JPEG/PNG/WebP (part `file`, at most 5 MiB and 4096x4096), open the returned `avatarUrl`, and check the asset under `budgetbuddy/avatars/` in the Media Library. Rotate the API secret if it was ever pasted into a chat, ticket or log.

## 7. Status

| Item | Status |
|---|---|
| Backend code, V20 migration, validation, ownership and cleanup rules | Implemented & verified (test double and unconfigured runtime) |
| Behaviour without credentials (503, application usable) | Implemented & verified live (7/7) |
| Flutter pick/preview/confirm/upload/remove and rendering | Implemented; not exercised against a real storage backend |
| Real Cloudinary integration | **NOT RUN** |
| Known limitations | no cropping UI; no signed delivery URLs; orphan assets are possible if remote cleanup fails (logged by asset id); one avatar per user; legacy `avatar_url` values (no public id) are never used to delete remote assets |
