# Budget&Buddy Branch B — Group Budget Alert Business Rules

**Document Version:** 1.0  
**Status:** APPROVED  
**Scope:** Group Budget Overrun Alert Evaluation, Recipient-Specific State Tracking, and Durable Asynchronous Job Queue (Slice 4F.2)

---

## 1. Executive Summary

This document specifies the deterministic business rules and architectural invariants governing **Group Budget Alert Evaluation** in Budget&Buddy Branch B.

Personal budget alert evaluation (Slice 4C/4D/4F.1) evaluates personal monthly budgets on a per-user, per-month basis. In contrast, Group Budgets are associated with collaborative Trips, where multiple members contribute transactions against shared total limits and category limits.

Group Budget Alert Evaluation introduces an asynchronous, durable evaluation pipeline with:
- Dedicated durable job queue: `group_alert_evaluation_jobs`
- Atomic lease fencing and version tracking
- Recipient-specific state machines in `budget_alert_states`
- Atomic notification fanout to all active trip members

---

## 2. Approved Business Rules

### BR-G01 — Scope & Limit Evaluation
- **Total Limit Evaluation:** When a Group Budget defines a positive `total_limit` (`total_limit > 0`), the engine evaluates whether total spending attached to the associated trip exceeds or reaches the limit:
  $$\text{totalSpent} \ge \text{totalLimit}$$
  If `total_limit` is `NULL`, the Group Budget operates in tracking-only mode; total overspending alerts are disabled, and any previously active total limit breach automatically recovers.
- **Category Limit Evaluation:** For each active limit in `group_budget_category_limits`, the engine evaluates whether trip transactions in that category exceed or reach the limit:
  $$\text{catSpent} \ge \text{catLimit}$$
  If a category limit is removed or deleted, any active breach for that category under the group budget automatically recovers.

### BR-G02 — Active Member Notification Fanout
- When a Group Budget limit (total or category) breaches, notifications are generated for **all active members** of the Group Budget (`group_budget_members.left_at IS NULL`).
- Each active member receives their own notification instance in `notifications` addressed to their `user_id`.

### BR-G03 — Recipient-Specific Alert States
- Alert states in `budget_alert_states` are strictly recipient-specific (`user_id`).
- Each active member maintains their own alert state record identified by:
  - Total Group Budget Scope: `(user_id, scope_key = 'group:' || group_budget_id, alert_type = 'OVERRUN')`
  - Category Limit Scope: `(user_id, scope_key = 'group:' || group_budget_id || ':cat:' || category_id, alert_type = 'OVERRUN')`
- Scopes are strongly typed:
  - Total limit: `scope_type = 'GROUP'` (`group_budget_id IS NOT NULL, category_id IS NULL, budget_id IS NULL`)
  - Category limit: `scope_type = 'GROUP_CATEGORY'` (`group_budget_id IS NOT NULL, category_id IS NOT NULL, budget_id IS NULL`)

### BR-G04 — One Notification Per Member Per Breach Episode
- When a group budget scope transitions from safe/recovered to breached:
  - That member's `breach_episode` is monotonically incremented (`breach_episode = breach_episode + 1`).
  - Exactly one `NotificationEntity` is persisted for `(alert_state_id, breach_episode)` with `status = 'PENDING'`.
- Repeated evaluations while the scope remains breached (`is_breached = true`):
  - Do **NOT** increment `breach_episode`.
  - Update `last_evaluated_at = evaluationTime`.
  - Must **NOT** emit duplicate notifications.

### BR-G05 — Automatic State Recovery Below Limits
- When spending falls below the configured threshold (e.g., transaction deleted, detached, reduced in amount, or budget limit increased):
  - `is_breached` transitions to `false`.
  - `recovered_at` is set to `evaluationTime`.
  - `breach_episode` is preserved (not incremented).
  - No recovery notification is emitted.
- If spending subsequently exceeds the threshold again, a new breach episode begins (`breach_episode = breach_episode + 1`), triggering a new notification.

### BR-G06 — Left-Member Notification Exclusion
- Members who have left the group (`group_budget_members.left_at IS NOT NULL`) must **NOT** receive new breach notifications.
- The evaluation engine queries active members fresh at evaluation time (`left_at IS NULL`).
- Any historical alert state for a left member may recover cleanly if spending drops, but will never trigger new notifications.

### BR-G07 — Asynchronous Durable Evaluation Jobs
- Group budget evaluation does not execute inline within client transaction requests.
- Mutations affecting group budget spending or limits enqueue an asynchronous evaluation job into `group_alert_evaluation_jobs`.
- Enqueued events include:
  1. Transaction attached to a trip or created with a `trip_id`.
  2. Transaction detached from a trip.
  3. Transaction belonging to a trip updated (amount, category, date).
  4. Transaction belonging to a trip deleted.
  5. Group budget total limit modified.
  6. Group budget category limit added, modified, or removed.

### BR-G08 — Independent Lease Ownership & Version Tracking
- Group evaluation jobs maintain independent lease ownership and version tracking in `group_alert_evaluation_jobs`, separate from personal `alert_evaluation_jobs`.
- Fields supported:
  - `group_budget_id`: Unique key per job.
  - `requested_version`: Incremented on each financial mutation.
  - `processed_version`: Version evaluated and acknowledged by the worker.
  - `status`: Lifecycle status (`PENDING`, `PROCESSING`, `FAILED`).
  - `available_at`: UTC timestamp when the job is eligible for worker claim.
  - `locked_until`: UTC timestamp of the active worker processing lease.
  - `attempt_count`: Number of attempts made on the current version.
  - `last_error`: Diagnostic message if evaluation fails.

### BR-G09 — Job Coalescing by Group Budget
- Enqueue operations use atomic PostgreSQL UPSERT (`ON CONFLICT (group_budget_id) DO UPDATE`):
  - If a job is already `PENDING` or `PROCESSING`, `requested_version` increments.
  - Multiple rapid transactions on the same trip coalesce into a single job execution that evaluates the latest state.

### BR-G10 — Atomic Lease Fencing & Side-Effect Commit
- Evaluation side effects (updating `budget_alert_states` and inserting `notifications`) and job completion acknowledgment (`group_alert_evaluation_jobs.acknowledgeSuccess`) must commit within the **same atomic database transaction**.
- Acknowledgment enforces optimistic database lease fencing:
  ```sql
  WHERE id = :jobId
    AND locked_until = :claimedLockedUntil
    AND locked_until >= (clock_timestamp() AT TIME ZONE 'UTC')
  ```
- If the worker lease expired or was superseded, the acknowledgment update matches 0 rows, triggering an immediate exception and full transactional rollback, ensuring zero phantom notifications or corrupt states are committed.

---

## 3. Scope Hierarchy & Keys

| Scope Type | Scope Key Format | Database Columns | Description |
| :--- | :--- | :--- | :--- |
| `GROUP` | `group:{groupBudgetId}` | `group_budget_id`, `category_id=NULL`, `budget_id=NULL` | Total Group Budget Spending |
| `GROUP_CATEGORY` | `group:{groupBudgetId}:cat:{categoryId}` | `group_budget_id`, `category_id`, `budget_id=NULL` | Group Budget Category Limit |

---

## 4. Notification Types

| Alert Scope | Breach Notification Type | Default Title | Default Message |
| :--- | :--- | :--- | :--- |
| `GROUP` | `GROUP_OVERRUN` | `Cảnh báo vượt tổng ngân sách nhóm` | `Chi tiêu nhóm đã đạt %,d VND, vượt hạn mức %,d VND.` |
| `GROUP_CATEGORY` | `GROUP_CATEGORY_OVERRUN` | `Cảnh báo vượt ngân sách danh mục nhóm` | `Chi tiêu danh mục đã đạt %,d VND, vượt hạn mức %,d VND.` |

