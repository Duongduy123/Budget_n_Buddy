# 09 — API design and OpenAPI reference

**Scope:** REST conventions and the OpenAPI 3 document generated from the running backend (Swagger UI). Verified 2026-12-02 on a fresh isolated runtime (`hardening-01`) built from the Product tree. Sources: [HARDENING_SHARED_INTERFACE.md](../HARDENING_SHARED_INTERFACE.md) section 3, [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md) ("MVP-PRODUCT-HARDENING addendum ... OpenAPI"), `docs/api/*`, `backend/src/main/java/com/budgetbuddy/config/OpenApi*.java`.

## 1. API conventions (verified from source)

| Topic | Fact |
|---|---|
| Style | JSON over HTTP(S), base path `/api`; 20 controller classes ([04](04-backend-module-architecture.md)); the actor always comes from authentication, never from a client-supplied user id |
| Money | whole-VND JSON integers (`int64`, maximum 9007199254740991 documented); fractions, exponents and overflow rejected with 400 |
| Idempotency | client keys on payments, wallet transfers, offset proposals and daily plans (`idempotencyKey`, recovery by `/wallet-transfers/by-request-key/{key}`); none for expense creation ([11](11-expense-wallet-group-debt-workflows.md)) |
| Event vs group | `/trips` and `/events` are Event aliases; `/group-budgets` is the canonical shared-finance API (`kind=STANDALONE|EVENT_LINKED|ALL`); `eventId` and `totalLimit` are nullable |
| Errors | body `{timestamp, status, code?, error, message}`; framework client errors keep their real status (415, 405, 400, 404, 413) instead of the former opaque 500 ([10](10-authentication-authorization-csrf.md)) |
| Human-written contracts | [FRONTEND-BACKEND-CONTRACT.md](../FRONTEND-BACKEND-CONTRACT.md), [FRONTEND-FINANCIAL-ACTION-CONTRACT.md](../FRONTEND-FINANCIAL-ACTION-CONTRACT.md), [domain contract](../group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md) |

## 2. Generated OpenAPI documentation

Stack: `springdoc-openapi-starter-webmvc-ui` 2.6.0 on Spring Boot 3.3.5; OpenAPI 3.0.1 generated from the controllers and DTOs, so there is no hand-maintained specification.

| Item | Value |
|---|---|
| Endpoints (no `/api` prefix) | `GET /v3/api-docs` (JSON), `GET /v3/api-docs.yaml` (YAML), `GET /swagger-ui.html` (302 → `/swagger-ui/index.html`) |
| Content of the checked-in export | `docs/api/openapi.json` and `docs/api/openapi.yaml`: **99 paths, 144 operations, 15 tags**, relative server `/`; includes `/api/auth/me/avatar` (multipart) and `/api/finance/statistics` |
| Security schemes documented | `bearerAuth` (HTTP bearer, CSRF-exempt), `sessionCookie` (cookie `SESSION`), `csrfToken` (header `X-XSRF-TOKEN`); default requirement is bearer **or** cookie + CSRF; login, register, csrf and health are documented as unauthenticated; protected operations list 401 and writes list 403 |
| Documented semantics | request/response schemas and status codes for group, debt/payment, statistics, budget and avatar operations; whole-VND money; nullable fields; payment idempotency and request-key recovery; the Event vs GroupBudget distinction; multipart `file` part with `image/jpeg`, `image/png`, `image/webp` |
| Where descriptions live | `config/OpenApiConfig.java` (info, schemes) and `config/OpenApiDocumentationCustomizer.java` (keyed by `METHOD /path`; an unknown key is never applied, so it cannot describe a non-existent endpoint). Every operation has a summary |
| CSRF and Swagger | CSRF is **not** disabled for Swagger. Try-it-out uses Bearer (Authorize with the `token` from `/api/auth/login`); cookie callers fetch `GET /api/auth/csrf` and supply `X-XSRF-TOKEN` (same-origin browser only) |
| Release profile | springdoc and Swagger UI are disabled and documentation routes are not public (`budgetbuddy.security.docs-public=false`); `ReleaseConfigurationGuard` refuses to start if this is weakened |

```mermaid
flowchart LR
  C[Controllers + DTOs + annotations] --> S[springdoc 2.6.0]
  K[OpenApiConfig + DocumentationCustomizer] --> S
  S --> J["/v3/api-docs (JSON)"]
  S --> Y["/v3/api-docs.yaml"]
  S --> U["/swagger-ui.html -> /swagger-ui/index.html"]
  J --> A["docs/api/openapi.json (exported)"]
  Y --> B["docs/api/openapi.yaml (exported)"]
  A --> V["docs/api/check_openapi.py<br/>structure + drift check"]
```

### Export and CI procedure

```bash
curl -s http://127.0.0.1:<port>/v3/api-docs      -o docs/api/openapi.json
curl -s http://127.0.0.1:<port>/v3/api-docs.yaml -o docs/api/openapi.yaml
python docs/api/check_openapi.py docs/api/openapi.json        # exit 1 on failure
```

For CI, `check_openapi.py <exported.json> --committed docs/api/openapi.json` verifies OpenAPI 3.x, at least 140 operations, a summary on every operation, the three security schemes, required paths, `security: []` on public operations, avatar as `multipart/form-data`, no hard-coded host, and equality with the committed file (forcing a re-export when controllers or DTOs change). The release-engineering track also provides `scripts/release/export_openapi.py` on its branch ([18](18-deployment-architecture-reference.md)).

## 3. Verification (2026-12-02)

| Check | Result |
|---|---|
| `GET /v3/api-docs` and `/v3/api-docs.yaml` | 200 (the YAML route was 401 before a security-matcher fix) |
| `GET /swagger-ui.html` | 302 → `/swagger-ui/index.html` 200 (UI loads) |
| Inventory | 99 paths / 144 operations; `docs/api/check_openapi.py` OK |
| Determinism | export byte-identical after a JVM restart (tag ordering made deterministic) |
| Release profile | docs disabled: **verified by the existing release tests** (they pass); a live `release` runtime needs HTTPS: **NOT RUN** |
| Regression on the same runtime | MVP journeys 63/63 PASS |

## 4. Status and limitations

| Item | Status |
|---|---|
| Generated documentation, security schemes, export procedure, checker | Implemented & verified |
| Request/response examples | descriptions and schemas for the prioritised endpoints only; other operations have summaries and generated schemas, not hand-written examples (deliberately not decorative) |
| Swagger Try-it-out with cookie auth | works only from the same origin with a manually pasted CSRF token; Bearer is the practical path |
| Live release-profile check | NOT RUN (HTTPS required) |
