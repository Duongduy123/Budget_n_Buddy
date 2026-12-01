# Budget&Buddy frontend

This directory is the only active Flutter application in the monorepo. Read [frontend guidance](AGENTS.md), [current project status](../docs/PROJECT_STATUS.md), and [the context index](../docs/CONTEXT_INDEX.md). Canonical APIs are in `../docs/`; local `docs/backend-reference/` files are historical snapshots.

Run Flutter commands here, not at the repository root or in `frontend-v2/`:

```powershell
# From the monorepo root
Set-Location frontend
flutter pub get
# Set this to the exact API URL from a fresh assigned runtime handoff:
$assignedApiUrl = 'REPLACE_WITH_ASSIGNED_API_URL'
flutter run -d chrome --dart-define=API_BASE_URL=$assignedApiUrl
```

Replace the placeholder before running and use the assigned browser origin. Keep browser/API hostname consistent for session cookies. The backend owner provides and controls the isolated runtime; [old handoffs](docs/P3-INT-01-RUNTIME-HANDOFF.md) record historical identities only. Do not run `test_e2e_smoke.ps1` as a setup check: it performs financial mutations and predates current auth/lifecycle semantics.

Use [design guidance](docs/design/README.md) and preserve the corrections in [P3-INT-01](docs/P3-INT-01-INTEGRATION-REPORT.md). Standalone groups, member import, Personal Finance statistics and the practical UI/performance work were implemented in the MVP-FINAL-DELIVERY assignment; see [the final delivery report](../docs/MVP_FINAL_DELIVERY_REPORT.md) for fresh analyze/test/live-integration results and limitations.
