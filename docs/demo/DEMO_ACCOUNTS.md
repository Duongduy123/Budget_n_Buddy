# Disposable demo accounts
All identities and money below are fictional. Password for every account: **DemoOnly!2026**. No demo seeding runs automatically.

The verified demo is run demo-release-20261202-03, project bbit-demo-release-20261202-03, API http://127.0.0.1:62284/api, month December 2026. Account read-backs are retained under docs/evidence/RELEASE-ENGINEERING/seed-demo-release-20261202-03-20261202T033620Z/. The table is the clean seed-time verification snapshot. Browser mutation tests used the separate retired -01 validation instance.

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
From the Release worktree, choose a new unique ID:
```sh
BBIT_STANDALONE_FINANCE=true BBIT_ALLOWED_ORIGINS=http://127.0.0.1:5557 bash scripts/compose-smoke/runtime.sh up demo-UNIQUE
python scripts/demo/seed_demo.py --environment demo --run-id demo-UNIQUE
```
The seeder refuses non-demo IDs, mismatched ownership records/container labels and populated databases. It requires a fresh database; it is deliberately not an upsert. A partial failure leaves evidence/data intact; use a new owned runtime to retry. All financial writes use public APIs, server IDs and existing password hashing. Only the empty-database preflight uses read-only SQL.

Connect Flutter from frontend/:
```sh
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=5557 --dart-define=API_BASE_URL=http://127.0.0.1:<printed-port>/api
```
Keep browser/API hostname identical. Android emulator uses 10.0.2.2 and needs its own compatible debug configuration.

Suggested sequence: New User (empty state), Personal Planner (wallets/categories/budget), Budget Explorer (notifications), Group Owner (manual allocation), Payable Member (debts and receipts), Receivable Member (remaining receivable), Event Organizer (multi-source member picker), Settled Historian (receipt history after archive). Demo household overlaps Demo source group; Demo gathering owns its independent group. Demo settled history uses an explicit equal split and is archived after full repayment, so use own-debt/receipt history.

Stop/reset only the exact owned demo:
```sh
bash scripts/compose-smoke/runtime.sh down demo-UNIQUE
```
This removes that disposable data. Never use mvp-final-01 or any protected budgetbuddy-* resource as a reset target. Do not copy these accounts into production.

Optional Docker frontend after backend setup: python scripts/demo/frontend_runtime.py up demo-UNIQUE --frontend-port 5557. Remove that exact extension with its down command before runtime.sh down; the recorded container ID/project label is verified before removal.

Clean demo UI: http://127.0.0.1:5557 (loopback only; startup evidence records availability).
