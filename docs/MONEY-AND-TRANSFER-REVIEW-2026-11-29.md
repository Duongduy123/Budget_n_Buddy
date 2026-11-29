# Exact money and transfer review ? 2026-11-29

## Changes

Product decision: changing password keeps cookie sessions usable. No forced cookie
logout was added. Existing bearer revocation is unchanged.

Agent write-tool money and activity budget now require positive integral JsonNode
values within signed long. Typed HTTP Long/long DTOs use a global strict deserializer
for integer tokens, rejecting strings, floats and overflow. Map actions retain their
ExactNumbers validation. Frontend monetary response adapters and action submission
reject invalid values; manual money fields no longer strip punctuation/minus signs.
Frontend safe integer maximum is 9007199254740991. Budget shorthand uses exact decimal
arithmetic and rejects nonintegral final VND. Offline regex amount parsing accepts
only digits or correctly grouped thousands, avoiding arbitrary punctuation removal.

## AI own-wallet transfer: incomplete

AgentToolRegistry advertises transfer_wallet; AgentToolExecutor resolves source and
destination by case-insensitive exact name then first substring match. Default
agent-auto-write=false emits TRANSFER_WALLET proposedAction. AiBuddyService carries
this into the chat response, Flutter posts execute-action, but executeAction has no
TRANSFER_WALLET handler and returns success=false/Unknown action. Card labeling also
uses the generic expense text for non-plan actions. This is not an operational
confirmation flow. Normal Wallets swap UI uses /wallets/transfer independently.

When agent-auto-write=true the tool does call WalletService.transfer atomically,
but supplies no idempotency key. Repeated tool calls can repeat a transfer. Enabling
this mode is not a repair for the missing confirmation flow.

Minimal follow-up: keep auto-write disabled; resolve ambiguous wallet names by asking
for clarification; implement a dedicated transfer preview showing both own wallets
and exact amount, then a server-authorized TRANSFER_WALLET action using a mandatory
request key and durable pending journal. Validate actor ownership in WalletService;
reuse existing ordered locks and receipt persistence. Test lost response/retry,
unknown/ambiguous wallet, insufficient balance, account closure and double-click.
No transfer execution behavior was added in this review task.

## Transfers between users: implemented with selection limits

GET /wallet-transfers/recipient resolves email to an active recipient, their active
VND default wallet and routing token. PaymentPage source dropdown selects payer's
wallet; preview freezes recipient, destination and amount. POST /wallet-transfers
uses MemberPaymentService.pay with no debt ID. Debt payment uses POST /debts/{id}/payments.
Under user/event/wallet locks the service validates routing/version/ownership/funds,
then writes debit, credit, immutable receipt and two durable notifications in one
transaction. Debt payments also update settlement state and enforce three installments.
Direct transfer never marks a debt paid. Request replay uses actor/key/fingerprint.
No manual recipient confirmation is required.

Wallets send icon opens PaymentPage with email/amount/source and receipts. Event
finance routes open its debt mode. Creditor selects a receiving wallet per debt via
PUT /debts/{id}/receiving-wallet, using the same own-wallet dropdown. Direct transfers
use receiver's default wallet configured in receiver's Wallets settings. Receiver
cannot select a different wallet for an individual incoming direct transfer; sender
cannot override destination. Thus source selection and receiver configuration exist,
but bilateral per-transfer destination selection is not implemented. Adding it would
require a receiver-owned payment request/instruction with version/expiry, not letting
the sender enumerate or choose arbitrary private recipient wallets.

Own-wallet transfer repository retains uncertain request keys only in memory; member
payment journals are persisted per request. Full browser/device acceptance and live
push are unverified. Relevant contract: FRONTEND-FINANCIAL-ACTION-CONTRACT.md.


## Verification

- 57 backend tests passed, zero failures/errors/skips: AgentMoneyValidationTest,
  StrictLongInputTest, AiActionValidationTest, MilestoneHttpAcceptanceTest,
  MemberPaymentPostgresTest, AiAgentWorkflowTest, ExpenseParserServiceTest and
  ExpenseImageFailureTest. Evidence: backend/money-validation-backend-verified.log.
- Full Flutter: 155 tests passed; frontend/money-validation-flutter-complete.log.
- Full Flutter analyzer: No issues found; frontend/money-validation-analyze-verified.log.
- New assertions cover invalid tool amounts in both proposal and auto-write modes;
  typed HTTP own-wallet transfer rejects fractional/string/overflow input with both
  wallet balances and receipt count unchanged; frontend rejects unsafe integers and
  invalid proposed amounts before POST/journal creation; exact shorthand handling.
- Tests used isolated PostgreSQL 55432, simulated push and no real AI credentials.
  No manual browser/phone/live FCM or Gemini invocation was performed.
