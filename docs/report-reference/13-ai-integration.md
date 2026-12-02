# 13 — AI integration architecture and actual capabilities

Source: `backend/src/main/java/com/budgetbuddy/ai/*`, `transaction/ExpenseParserService`, configuration `budgetbuddy.ai.*` in `application.properties`; Flutter: `features/ai_buddy`, `core/services/api_ai_parser_service.dart`. Related existing documents: [AI-ACTION-PARSER-FIXES-2026-11-29.md](../AI-ACTION-PARSER-FIXES-2026-11-29.md), [DAILY-PLAN-FRONTEND-CONTRACT.md](../DAILY-PLAN-FRONTEND-CONTRACT.md).

## 1. Provider and modes

| Setting | Default | Meaning |
|---|---|---|
| `budgetbuddy.ai.mode` | `real` (env `BUDGETBUDDY_AI_MODE`) | `simulated` uses deterministic local logic with no external call |
| `budgetbuddy.ai.gemini-api-key` | empty (env `BUDGETBUDDY_AI_GEMINI_API_KEY`) | Google Generative Language API key, server-side only |
| `budgetbuddy.ai.model` / `expense-parser-model` | `gemini-3.5-flash` / `gemini-3.6-flash` (as configured in source) | chat and expense-parse models; fallbacks are tried in order |
| `budgetbuddy.ai.image-max-bytes` / `image-max-pixels` | 4 MiB / 24,000,000 | receipt-image bounds |

Behaviour: chat and recommendations call Gemini only when a key is set and the mode is not `simulated`; otherwise they return deterministic fallback text from local data. Receipt-image parsing in a non-simulated mode without a key fails with 503 `AI_UNAVAILABLE` (it never invents a result); `simulated` returns an explicit simulated parse. The integration runtime and tests use `simulated`.

## 2. Supported capabilities (actual endpoints)

| Capability | Endpoint | Notes |
|---|---|---|
| Free chat with financial context | `POST /api/ai/buddy/chat` | function-calling loop (AUTO) with read tools; conversation history sent by the client |
| Activity recommendations | `POST /api/ai/buddy/recommend-activities` | filters `activity_catalog` by budget, group size, setting; optional Gemini explanation; place links via `PlaceSearchService` (static catalogue links unless a Places key is configured) |
| Confirmed action execution | `POST /api/ai/buddy/execute-action` | `CREATE_TRANSACTION`, `CREATE_EVENT_BUDGET`, `SAVE_PLAN`; unknown action returns `success:false` |
| Daily plans | `GET /api/ai/buddy/plans`, `/plans/day`, `/plans/by-request-key/{key}` | versioned plans with create/append/replace and request-key idempotency (`daily_plan_requests`) |
| Natural-language expense parsing | `POST /api/expenses/parse` | text → parsed expenses (Vietnamese amounts such as `200k`, `2 triệu` in simulated mode) |
| Receipt image parsing | `POST /api/expenses/parse-image` | JPEG/PNG only, MIME must match content, size/pixel bounds |
| Voice entry | client-side `speech_to_text` then the text parser | no server speech service |

Tool registry (`AgentToolRegistry`): read tools `get_wallets`, `get_spending_summary`, `get_monthly_budget`, `get_event_budgets`, `search_activities`; action tools `create_transaction`, `create_event_budget`, `transfer_wallet` that return a **proposed action**, not a write. *Doc-vs-source note:* `execute-action` implements `CREATE_TRANSACTION`, `CREATE_EVENT_BUDGET` and `SAVE_PLAN` only; a `TRANSFER_WALLET` proposal has no server handler (an `execute-action` call would answer `success:false`, "Unknown action"), so a wallet transfer must go through the normal wallet-transfer API; how the client presents that proposal was not verified here.

## 3. Confirm-before-write

```mermaid
sequenceDiagram
  participant U as User
  participant F as Flutter Buddy / review page
  participant B as AiBuddyService + AgentToolExecutor
  participant W as Existing writers (TransactionService, TripService)
  U->>F: "Chi 200k ăn trưa"
  F->>B: POST /ai/buddy/chat or /expenses/parse
  B-->>F: reply + proposedAction / parsed candidates (nothing persisted)
  F->>U: review screen with editable fields
  U->>F: confirm
  F->>B: POST /ai/buddy/execute-action (or the normal expense form submit)
  B->>W: same validated writers, actor from authentication, input_source = AI
  W-->>F: result; client refreshes authoritative data
```

AI never has a separate money path: `execute-action` calls `TransactionService.createTransaction` (whole-VND validation, wallet rules, alerts), and the tools receive the authenticated user id from the server, not from the model. Persistence of AI-created expenses is marked `input_source = 'AI'` (V1 check constraint allows `MANUAL` or `AI`).

## 4. Status

| Item | Status |
|---|---|
| Simulated mode: chat fallback, recommendations, parsing, Vietnamese amount parsing (`2 triệu` → 2,000,000; fractions/overflow → 0) | Implemented & verified (automated tests, MVP-final) |
| Confirm-before-write wiring (tools return `proposedAction`; writes through `execute-action`) | Implemented; verified by code inspection and earlier milestone tests, not re-run live in the hardening track |
| **Real Gemini** chat, recommendations, receipt OCR | **Not verified** (no key available; output quality, latency and cost unmeasured) |
| Real Places search | Not configured; static catalogue links only |
| Known limitations | no streaming; the Flutter legacy AI expense sheet is unreachable; model identifiers come from configuration and were not validated against the provider; AI output is advisory, never an authority for financial values |
| Future Development | richer agent tools for groups/debts, real provider evaluation, prompt-injection regression suite |
