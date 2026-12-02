# Disposable demo accounts
All identities and money below are fictional. Password for every account: **DemoOnly!2026**. No demo seeding runs automatically.

The **final integrated V20 demo** is run demo-rc-20261202-01, project bbit-demo-rc-20261202-01, UI http://127.0.0.1:5558, same-origin API http://127.0.0.1:5558/api, direct API http://127.0.0.1:51711/api, month December 2026. Source and validation: [release candidate report](../RELEASE_CANDIDATE_REPORT.md). The baseline demo demo-release-20261202-03 remains untouched in its pre-existing stopped state, with historical UI 5557 / direct API 62284 and a different database/volume. Those baseline endpoints are currently offline. Account read-backs are retained under docs/evidence/RELEASE-ENGINEERING/seed-demo-rc-20261202-01-20261202T063300Z/. The table is the clean seed-time verification snapshot. All mutation tests used separate disposable browser-test runtimes. Neither clean demo was used for mutation testing.

| Name | Email | Purpose | Wallets | Personal budget | Gross / receivable / payable | Repayments received / sent |
|---|---|---|---|---|---|---|
| New User | new@demo.example.test | Empty state | None | None | 0 / 0 / 0 | 0 / 0 |
| Personal Planner | personal@demo.example.test | Multiple wallets, custom category, prior month | 1750000 + 500000 | 1000000; category 100000 | 200000 / 0 / 0 | 0 / 0 |
| Budget Explorer | limits@demo.example.test | Monthly/category overrun | 1780000 | 200000; category 100000 | 220000 / 0 / 0 | 0 / 0 |
| Group Owner | owner@demo.example.test | Household owner and Event participant | 1700000 | None | 300000 / 200000 / 30000 | 0 / 0 |
| Payable Member | payable@demo.example.test | Outstanding payable, partial and completed receipts | 1900000 | None | 0 / 0 / 330000 | 0 / 100000 |
| Receivable Member | creditor@demo.example.test | Partial repayment received | 1850000 | None | 200000 / 100000 / 0 | 50000 / 0 |
| Event Organizer | organizer@demo.example.test | Two accessible source groups; independent Event | 1910000 | None | 90000 / 60000 / 0 | 0 / 0 |
| Settled Historian | settled@demo.example.test | Settled and archived group history | 1950000 | None | 100000 / 0 / 0 | 50000 / 0 |

D1-A: payer's recorded expense counts in full; repayment never reduces gross spending or adds ordinary income. No Wallet Movement History or fabricated cash flow is seeded.

## Setup / reset
From the Release worktree, choose a new unique ID and a free frontend port. The running final demo already occupies 5558; choose a different port for any additional runtime and use that same port in the origin/frontend commands below:
```sh
BBIT_STANDALONE_FINANCE=true BBIT_ALLOWED_ORIGINS=http://127.0.0.1:5558 bash scripts/compose-smoke/runtime.sh up demo-UNIQUE
python scripts/demo/seed_demo.py --environment demo --run-id demo-UNIQUE
```
The seeder refuses non-demo IDs, mismatched ownership records/container labels and populated databases. It requires a fresh database; it is deliberately not an upsert. A partial failure leaves evidence/data intact; use a new owned runtime to retry. All financial writes use public APIs, server IDs and existing password hashing. Only the empty-database preflight uses read-only SQL.

Connect Flutter from frontend/:
```sh
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=5558 --dart-define=API_BASE_URL=http://127.0.0.1:<printed-port>/api
```
Keep browser/API hostname identical. Android emulator uses 10.0.2.2 and needs its own compatible debug configuration.

Suggested sequence: New User (empty state), Personal Planner (wallets/categories/budget), Budget Explorer (notifications), Group Owner (manual allocation), Payable Member (debts and receipts), Receivable Member (remaining receivable), Event Organizer (multi-source member picker), Settled Historian (receipt history after archive). Demo household overlaps Demo source group; Demo gathering owns its independent group. Demo settled history uses an explicit equal split and is archived after full repayment, so use own-debt/receipt history.

Stop/reset only the exact owned demo:
```sh
bash scripts/compose-smoke/runtime.sh down demo-UNIQUE
```
This removes that disposable data. Never use mvp-final-01 or any protected budgetbuddy-* resource as a reset target. Do not copy these accounts into production.

Optional Docker frontend after backend setup: python scripts/demo/frontend_runtime.py up demo-UNIQUE --frontend-port 5558. Remove that exact extension with its down command before runtime.sh down; the recorded container ID/project label is verified before removal.

Final integrated demo UI: http://127.0.0.1:5558 (loopback only; healthy frontend/backend and V20 were verified). The baseline UI address is http://127.0.0.1:5557, but its containers were already stopped before this assignment; preserve that state. Keep the final integrated demo running until Owner acceptance. For the existing final Docker UI, use its same-origin /api; the direct backend port is for CLI/native-debug access only.

## Integrated application walkthrough

Log in using the accounts above; the password remains fictional and demo-only. Profile avatar selection shows a local preview; with no Cloudinary secrets configured, upload returns the documented 503 and preserves the current avatar. Real provider success is not fabricated. Web authentication uses the HttpOnly session/CSRF and persists no token in localStorage. Native secure storage requires a real device for verification.

For clean-dataset inspection, view balances, groups, debts, receipts, archived history and budget limits; review a payment then cancel if the original seed must stay unchanged. Owner-confirmed writes naturally change the demo snapshot. To reset, create a new unique demo runtime and seed a fresh database; never overwrite this or the baseline dataset. Owner cleanup, after inspection: remove only the final frontend extension with `python scripts/demo/frontend_runtime.py down demo-rc-20261202-01`, then `bash scripts/compose-smoke/runtime.sh down demo-rc-20261202-01`. Do not target demo-release-20261202-03 or protected resources.
