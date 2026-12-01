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
