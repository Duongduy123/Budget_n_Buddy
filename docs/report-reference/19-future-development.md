# 19 — Future Development

Features approved by the Human Owner as **deferred**. None was investigated, designed or implemented in the MVP or in the hardening assignment; entries record scope boundaries so the report can state them accurately. Canonical sources: [MVP_FINAL_EXTENSION_PLAN.md](../MVP_FINAL_EXTENSION_PLAN.md) section 7, [GROUP_BUDGET_DOMAIN_CONTRACT.md](../group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md) section 7, [PROJECT_STATUS.md](../PROJECT_STATUS.md).

| Feature | What is deferred | Why it matters / current MVP behaviour |
|---|---|---|
| **Comprehensive Wallet Movement History (D2-A)** | a `wallet_movements` table and recorder, historical cash inflow/outflow statistics, cash-history migration or backfill, instrumentation of wallet mutation services, historical balance reconstruction, a client-side movement ledger | MVP uses existing authoritative data only: current wallet balances, recorded expenses, debt receipts. Recorded expenses are **not** presented as wallet cash flow; wallet-less expenses are not proven debits |
| **Shared GroupFund** | a pooled fund owned by a group | not present; groups track spending and debts only |
| **Group wallets** | a wallet that belongs to a group rather than a user | all money stays in personal wallets |
| **Member contributions** | members paying into a fund | no contribution entity; repayments settle debts only |
| **Fund allocation and transfer between Events** | moving fund money across Events | each Event has its own independent GroupBudget; no shared scope |
| **Advanced forecasting** | Event forecasts, standalone-group forecasts, richer prediction | only personal linear run-rate forecast and lifetime group thresholds exist |
| **Monthly standalone budgets** | monthly/recurring group limits | groups have a lifetime limit or are tracking-only |
| **Allocated-share Personal Budget accounting (D1 alternative)** | budget utilization on each user's allocated share instead of gross recorded expense | would need one shared aggregate for budgets, alerts, forecasts, dashboard and participant refresh, plus an owner decision |
| **Attach/detach existing groups to Events** | linking or unlinking a group and an Event after creation | forbidden by GB-06/GB-07 |
| **Other previously deferred items** | extended offset UI, persistent receipt-image storage, synchronized savings goals (savings are device-local), income-entry subsystem, bank link/sync, real push/AI provider rollout evaluation, iOS push entitlement setup, encrypted native token storage, restored-data rehearsal (GB-05B) and scale/lock benchmarking (GB-05C) | listed as limitations in the final delivery report |

## Report guidance

State these as *future work* with the reason they were excluded (scope and risk control), not as defects. Do not describe any of them as partially implemented. Preserve decisions **D1-A** (gross recorded expenses) and **D2-A** (wallet movement history deferred) as approved.
