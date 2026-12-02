# 03 — Overall system architecture

Derived from source and configuration at the Product tree (checkpoint `370c6f5` plus uncommitted hardening work, 2026-12-02). Hardening details (security, notifications, OpenAPI, avatar, performance, mobile, deployment) are in documents [09](09-api-design-and-openapi.md)–[18](18-deployment-architecture-reference.md).

## 1. Context diagram

```mermaid
flowchart LR
  subgraph Clients
    W[Flutter Web]
    M[Flutter Android / iOS source]
  end
  subgraph Backend["Spring Boot 3.3.5 (port 8081, /api)"]
    SEC[Security filter chain<br/>CORS, CSRF, request authentication]
    API[REST controllers]
    SVC[Domain services<br/>transaction, event/group, payment, budget, wallet, ai]
    WRK[Background workers<br/>alert jobs, push delivery, daily re-evaluation]
    FW[Flyway V1..V20]
  end
  DB[(PostgreSQL 16<br/>domain tables + SPRING_SESSION + job queues)]
  AI[(Gemini API<br/>optional, simulated by default in tests)]
  FCM[(Firebase Cloud Messaging<br/>simulated by default)]
  CLD[(Cloudinary<br/>avatar storage, see 14)]
  W -->|HTTPS JSON, cookie+CSRF or Bearer| SEC
  M -->|HTTPS JSON, Bearer or cookie| SEC
  SEC --> API --> SVC --> DB
  WRK --> DB
  WRK --> FCM
  SVC --> AI
  SVC -.-> CLD
  FW --> DB
```

Status: Web and API path **implemented & verified** (live, isolated runtime, MVP-final). Gemini, FCM and Cloudinary links are **not verified with real credentials** (simulated or NOT RUN, see [13](13-ai-integration.md), [12](12-notification-and-worker-architecture.md), [14](14-cloudinary-avatar-storage.md)).

## 2. Runtime view

| Concern | Fact (source) |
|---|---|
| API base path | `/api`; port `8081` (`application.properties`); health at `GET /api/health` |
| Persistence | PostgreSQL via Flyway; `postgres` profile sets `ddl-auto=none`, Flyway on (`application-postgres.properties`); the base properties default to the `postgres` profile |
| Sessions | Spring Session JDBC (tables `SPRING_SESSION*`, V4), timeout 15 minutes; Bearer tokens stored as SHA-256 hashes in `auth_bearer_tokens` (V8) |
| Workers | Scheduled pollers in the same JVM: personal alert evaluation, group alert evaluation, push delivery, daily budget re-evaluation (01:00 Asia/Ho_Chi_Minh). Each claims jobs through database leases |
| Capability flag | `budgetbuddy.groups.standalone-financial-enabled` (default `false`) gates new standalone-group financial writes |
| Modes | `budgetbuddy.ai.mode` and `budgetbuddy.push.transport-mode` (`simulated`/real); real mode without credentials fails closed |
| Time | Business timezone Asia/Ho_Chi_Minh; stored audit timestamps are UTC `TIMESTAMP` without offset |
| Money | Whole VND as `BIGINT`/JSON integer; non-exact numbers rejected at the HTTP boundary |

## 3. Request flow (typical financial write)

```mermaid
sequenceDiagram
  participant UI as Flutter controller
  participant API as ApiClient (CSRF/Bearer, exact JSON)
  participant C as Controller
  participant S as Service (one DB transaction)
  participant DB as PostgreSQL
  UI->>API: submit (idempotency key where defined)
  API->>C: HTTPS request
  C->>S: validated DTO, actor from authentication
  S->>DB: lock scope in fixed order, change rows, enqueue alert jobs
  S-->>C: result (committed or rolled back as a whole)
  C-->>API: 2xx / 4xx / 409
  API-->>UI: typed result; unknown outcome is never auto-replayed
```

## 4. Deployment shapes

| Shape | Status |
|---|---|
| Developer base Compose (`docker-compose.yml`: postgres:16-alpine + backend) | Development configuration, not a release deployment |
| Isolated integration runtime (`scripts/compose-smoke/runtime.sh`, `docker-compose.integration.yml`) | **Implemented & verified**; profile `postgres`, simulated AI/push, loopback port |
| Release profile (`postgres,release`, HTTPS, Secure cookies, docs disabled) | Guard implemented; **actual HTTPS/TLS deployment not verified** (see [18](18-deployment-architecture-reference.md)) |

## 5. Trust and data-flow boundaries

Authentication and authorization happen in the filter chain and services (actor is always derived from the authenticated principal, never from a client-supplied user id). Third-party credentials (Gemini, FCM, Cloudinary) exist only on the server. Details and CSRF rules: [10](10-authentication-authorization-csrf.md).
