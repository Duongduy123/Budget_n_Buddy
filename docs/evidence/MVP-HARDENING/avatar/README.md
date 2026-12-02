# Avatar verification evidence (MVP-PRODUCT-HARDENING, Phase 4)

| File | What it proves | Boundary |
|---|---|---|
| `ValidatorCheck.java` / `validator_results.txt` | 27/27 corpus checks of `AvatarImageValidator` (valid JPEG/PNG/WebP, spoofed type, truncated, oversize bytes, oversize dimensions, decompression-bomb header, animated WebP) | Offline, real validator code |
| `UrlCheck.java` / `url_and_config_checks.txt` | Delivery URL is HTTPS + versioned, config refuses partial/invalid credentials, namespace guard refuses foreign/traversal ids | Offline; URL built by the real Cloudinary SDK without a network call |
| `avatar_checks.py` + `results_http_fake_storage_53of53.txt` | 53/53 HTTP checks (auth, CSRF on multipart, limits, spoofing, failure keeps avatar, persistence-failure cleanup, replacement cleanup, isolation, removal, PUT avatarUrl ignored, account closure) against the real app + real PostgreSQL | Storage is a THROWAWAY TEST DOUBLE (scratch, not in the repo): proves server behaviour, **not** a real Cloudinary upload |
| `results_http_unconfigured_runtime_7of7.txt` | 7/7 against the isolated Docker runtime with no `CLOUDINARY_*` (503, no fabricated URL, DELETE idempotent, app healthy, V1..V20 applied) | Real runtime image |

Real Cloudinary upload: **NOT RUN** (no credentials).
