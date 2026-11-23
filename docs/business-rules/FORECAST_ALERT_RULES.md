# Budget&Buddy Branch B — Business Rules: Forecast Budget Alerts

**Document ID:** BR-DOC-FORECAST-01  
**Slice:** 4F.1 — Deterministic Forecast Budget Alerts  
**Status:** APPROVED BY USER (Remediated)  
**Domain:** Financial Evaluation & Proactive Notification Engine  

---

## 1. Context & Purpose

Phase 4 of Budget&Buddy implements deterministic financial alert evaluation and push notification delivery.
While actual threshold evaluation (`OVERRUN`) notifies users once their monthly budget or category limit has been breached (`observedSpent >= limitAmount`), **Forecast Alerts** provide proactive early warnings (`FORECAST_OVERRUN`) when a user's current spending trajectory is projected to breach their limits before the end of the calendar month.

---

## 2. Approved Business Rules

### BR-F01 — Forecast Algorithm & Exact Decision Precision
- **Extrapolation Formula:** Forecast projection uses deterministic **Linear Run-Rate** extrapolation:
  $$\text{exactForecast} = \frac{\text{observedSpent}}{\text{elapsedDays}} \times \text{totalDaysInMonth}$$
- **Exact Mathematical Threshold Comparison:**
  Threshold breach decisions must be evaluated on the **exact unrounded mathematical projection** before converting to whole VND.
  Equivalently expressed to eliminate division truncation and floating-point errors:
  $$\text{observedSpent} \times \text{totalDaysInMonth} \ge \text{limitAmount} \times \text{elapsedDays}$$
- **Monetary Precision for Display & Persistence:**
  The displayed and stored `forecastAmount` in `notifications` and alert snapshots remains an integer whole-VND value (`Long` / `BIGINT`), rounded to the nearest whole VND using `RoundingMode.HALF_UP`.
- **Decision Invariant:**
  Rounding to whole VND for display/storage must **never** cause a false-positive (e.g. projection of 999,999.6 rounding to 1,000,000 triggering a breach on a 1,000,000 limit) or a false-negative breach decision.

### BR-F02 — Evaluation Period & Month Boundary Lifecycle
- Linear Run-Rate forecasting applies **strictly to the current business calendar month**.
- Forecast calculations return `null` (ineligible) for:
  - Past calendar months (where spending is finalized and factual).
  - Future calendar months (where spending has not yet begun).
- **Automatic Month-Boundary Recovery:**
  Any `FORECAST_OVERRUN` alert state from a prior calendar month must automatically transition to recovered (`is_breached = false`, `recovered_at` populated) once the evaluated month ends, even if no new transactions occur in that prior month.

### BR-F03 — Business Timezone
- The canonical business timezone for calendar calculations, elapsed day determination, and month-length resolution is **`Asia/Ho_Chi_Minh`** (UTC+7).
- Business date calculations must never implicitly depend on the host operating system or JVM default timezone.
- The evaluation timestamp must be explicit and fully controllable in unit and integration tests.

### BR-F04 — Minimum Elapsed Days
- Forecast alerts become eligible starting on the **fifth (5th) calendar day** of the current month (`elapsedDays >= 5`).
- Before Day 5 (`elapsedDays < 5`):
  - Do not emit `FORECAST_OVERRUN`.
  - Stale or previously active forecast states evaluated prior to Day 5 must transition to safe/recovered.
  - *Rationale:* Eliminates false positives caused by regular early-month recurring payments (e.g. rent or utility bills paid on Day 1–3).

### BR-F05 — Supported Budget Scopes
- Forecast evaluation applies uniformly to:
  1. **Total Monthly Budget (`BUDGET`):** Scope key `budget:{id}`.
  2. **Monthly Category Budget Limits (`CATEGORY`):** Scope key `budget:{budgetId}:cat:{categoryId}`.
- Reuses the existing PostgreSQL `budget_alert_states` schema and state machine.

### BR-F06 — Forecast Alert Condition
A forecast overrun breach is recognized if and only if all of the following conditions are simultaneously met:
1. `observedSpent < limitAmount` (actual spending has not yet breached the limit).
2. $\text{observedSpent} \times \text{totalDaysInMonth} \ge \text{limitAmount} \times \text{elapsedDays}$ (exact mathematical projection meets or exceeds the limit).
3. The evaluation date satisfies all eligibility criteria (current business month, $\text{elapsedDays} \ge 5$).

### BR-F07 — Actual Overrun Precedence
- Actual overspending (`OVERRUN`) **strictly takes precedence** over speculative run-rate warnings (`FORECAST_OVERRUN`) for the same budget scope.
- When `observedSpent >= limitAmount`:
  - An actual `OVERRUN` breach is emitted and processed.
  - No new `FORECAST_OVERRUN` warning is emitted for that scope.
  - Any previously active `FORECAST_OVERRUN` breach state for that scope is immediately marked recovered (`is_breached = false`, `recovered_at = now`).

### BR-F08 — Forecast Recovery
An active `FORECAST_OVERRUN` state automatically recovers when any of the following occurs:
1. Spending slows down such that the updated exact forecast drops below the limit.
2. An actual `OVERRUN` materializes, superseding the forecast warning.
3. The evaluated month is no longer the active calendar month (month-boundary recovery sweep).
4. The corresponding budget or category limit is increased, removed, or deleted.
- Preserves existing breach episode and push notification deduplication semantics (recovery does not increment the episode number or send spam notifications).

### BR-F09 — Deterministic Evaluation
- All forecast calculations are pure, deterministic functions of:
  - Total observed spent (`long`, whole VND).
  - Configured limit amount (`long`, whole VND).
  - Budget month (`LocalDate`).
  - Evaluation timestamp (`LocalDateTime` in `Asia/Ho_Chi_Minh`).
- No AI models, machine learning heuristics, or stochastic estimation are utilized in Slice 4F.1.

---

## 3. Future Architectural Direction — Phase 5 (AI-Driven Insights)

In future development phases (Phase 5), Budget&Buddy plans to augment deterministic financial evaluation with AI-assisted contextual insights:
- Personalized savings suggestions and milestone tracking.
- Context-aware financial recommendations based on spending velocity.
- Nutrition, dining, or lifestyle spending pattern analysis.
- Personalized advisory based on user historical preferences.

### Core Architectural Guardrails for Future AI Integration
1. **Separation of Concerns:** Deterministic financial rules (ledger calculations, balance tracking, database constraints, actual overrun alerts) must remain strictly decoupled from AI inference.
2. **Strategy Extensibility:** The `AlertEvaluationPolicy` interface provides a clean plug-in boundary for supplementary analytical policies without altering core ledger logic.
3. **Transparency:** AI-generated suggestions must be explicitly flagged and distinguishable from authoritative financial calculations in data contracts and UI displays.
4. **Authority & Security:** Financial mutations and ledger writes must always be governed by explicit backend business services; AI inference must never directly write to financial tables or bypass authorization boundaries.
5. **No Premature Complexity:** Slice 4F.1 maintains zero external AI dependencies or speculative prompt scaffolding.
