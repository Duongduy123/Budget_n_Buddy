# GroupBudget Domain Contract

**Project:** Budget&Buddy  
**Version:** 1.1  
**Status:** APPROVED — business scope approved by Product Owner  
**Applies to:** Frontend, backend, database, API and tests

## 1. Canonical terminology

| Term | Definition |
|---|---|
| Event | General business concept for an organized activity, e.g. a trip, birthday or gathering. |
| Trip | A specific kind of Event (a journey). `Trip` is also the existing technical entity representing Events. |
| GroupBudget | Canonical shared financial domain for membership, expenses, limits, allocation, debt and settlement. May exist independently or be linked to an Event. |
| EventBudget | A GroupBudget assigned to one specific Event. A contextual business term, not a separate persisted entity, table or financial domain. |
| Standalone GroupBudget | A GroupBudget with no associated Event. |

**Every Trip is an Event, but not every Event is a Trip.**

**Every EventBudget is a GroupBudget, but not every GroupBudget is an EventBudget.**

These are conceptual classifications, not Java inheritance requirements. Retain the existing `Trip` entity and `trips` table unless a separate migration is explicitly approved. Do not create `events` or `event_budgets` tables merely to reflect terminology.

## 2. Conceptual domain model

```mermaid
erDiagram
    TRIP o|--|| GROUP_BUDGET : references
    GROUP_BUDGET o|--o{ TRANSACTION : scopes
    GROUP_BUDGET ||--|{ GROUP_BUDGET_MEMBER : has
    GROUP_BUDGET ||--o{ GROUP_BUDGET_CATEGORY_LIMIT : has
```

- Each Event has exactly one GroupBudget; each GroupBudget has zero or one Event.
- Retain the existing FK direction: `trips.group_budget_id` references `group_budgets.id`, with NOT NULL and UNIQUE constraints. GB-00 must verify actual enforcement.
- A GroupBudget is the common financial scope. Each transaction has at most one GroupBudget; personal transactions may have none.
- Diagram is conceptual; physical transaction association and migration are subject to technical design approval.

## 3. Approved business rules

| ID | Rule |
|---|---|
| GB-01 | GroupBudget is the canonical shared financial domain. |
| GB-02 | A GroupBudget may exist independently of an Event. |
| GB-03 | Every Event must have exactly one GroupBudget. |
| GB-04 | A GroupBudget may belong to at most one Event. |
| GB-05 | Creating an Event creates its own associated GroupBudget. |
| GB-06 | Attaching an existing standalone GroupBudget to an Event is outside initial scope. |
| GB-07 | Detaching an Event from its GroupBudget is outside initial scope. |
| GB-08 | Archiving an Event also archives its associated GroupBudget. |
| GB-09 | Archiving a group or its Event is prohibited while outstanding financial obligations remain. |
| GB-10 | Archival preserves financial history. |
| GB-11 | Each transaction belongs to at most one GroupBudget. |
| GB-12 | GroupBudget has a required name and a tag. |
| GB-13 | Tags use a validated fixed code set including OTHER. |
| GB-14 | Standalone GroupBudget supports tracking-only and lifetime budget modes. |
| GB-15 | Monthly budgets and standalone forecasting are outside initial scope. |
| GB-16 | At Event creation, GroupBudget name is initialized from Event name. |
| GB-17 | After creation, the names are independent; no synchronization is required. |
| GB-18 | Event UI always displays the name of the Event representation (currently Trip.name). |

### Lifecycle interpretation

Event creation and associated group creation must be atomic. Standalone groups require no synthetic Trip or event dates. Archive is not hard deletion; it preserves financial records and prevents new expenses and unauthorized mutations. Event end date does not automatically archive it. An event-linked group must not be archived independently in a way that leaves its Event active. Archive validation must use actual outstanding obligations, not merely aggregate net balance. Existing historical access and authorization rules must be preserved; exact API mechanics are for GB-00.

### Budget interpretation

Tracking-only means no configured overall spending limit, not a zero-value limit. Lifetime budget means a configured limit across the group's lifetime, with no monthly reset. Preserve existing Event and personal budget evaluation and alert functionality. Do not introduce new date-based Event evaluation. Advanced Event Evaluation, Event Forecast and Standalone Forecast are deferred to Future Development. Initial implementation adds only necessary group-scoped aggregation and alert compatibility; standalone tracking-only and lifetime policies remain unchanged.

## 4. Naming convention

| Context | Name |
|---|---|
| General business concept | Event |
| Journey | Trip |
| Existing backend entity / table | `Trip` / `trips` |
| Financial entity / table | `GroupBudget` / `group_budgets` |
| Event-linked financial scope | EventBudget (contextual term) |
| Independent financial scope | Standalone GroupBudget |
| Standalone group UI | Nhóm chi tiêu |
| Event management UI | Ngân sách sự kiện |

## 5. Representative scenarios

| Name | Event? | GroupBudget? | EventBudget? | Illustrative tag |
|---|---|---|---|---|
| Gia đình siêu quậy | No | Yes | No | FAMILY |
| Nhóm học tập BK | No | Yes | No | FRIENDS |
| Du lịch Phú Quốc | Yes | Yes | Yes | TRAVEL |
| Sinh nhật cuối năm | Yes | Yes | Yes | CELEBRATION |
| Tiệc liên hoan lớp | Yes | Yes | Yes | OTHER |

Approved tag codes are FAMILY, FRIENDS, WORK, TRAVEL, CELEBRATION and OTHER. Historical unknown tags use OTHER; do not infer tags from names. When an Event is renamed, its GroupBudget name need not change; all associations use IDs rather than names.

## 6. Implementation constraints

- Preserve existing integer IDs end-to-end and existing monetary types.
- Preserve existing Event functionality, API compatibility, membership/ownership semantics and financial history.
- Reuse shared financial services rather than duplicating EventBudget and GroupBudget logic.
- Prevent duplicate financial aggregation and wallet balance mutations.
- Preserve authorization, transaction boundaries, locking and idempotency guarantees.
- Do not alter historical Flyway migrations.
- Do not invent historical tags; propose an explicit fallback.

## 7. Scope boundaries and change control

Not approved for initial scope: attaching/detaching existing groups, monthly/recurring budgets, standalone forecasting, speculative entity inheritance, unrelated system-wide renaming.

The approved business rules are authoritative for FE and BE. Technical design and implementation plans must conform. If source code conflicts with the contract, report the conflict and propose a minimal resolution. Any business-rule change requires explicit Product Owner approval. GB-00 technical design is approved subject to the recorded D-01 through D-06 decisions. GB-01 implementation only is authorized; later phases require separate approval. GB-03R may investigate transaction Trip-column removal but may not execute it.
