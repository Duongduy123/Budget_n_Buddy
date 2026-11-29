-- Durable request keys prevent repeated application of a retried internal transfer.
CREATE TABLE wallet_transfers (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    request_key VARCHAR(100) NOT NULL,
    from_wallet_id INTEGER NOT NULL,
    to_wallet_id INTEGER NOT NULL,
    amount BIGINT NOT NULL CHECK (amount > 0),
    created_at TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_wallet_transfer_request UNIQUE(user_id, request_key),
    CONSTRAINT chk_wallet_transfer_distinct CHECK (from_wallet_id <> to_wallet_id)
);
-- A review view exposes uncertain historical values without rewriting user records.
CREATE VIEW financial_data_review AS
SELECT 'BUDGET_MONTH'::text AS issue, id AS resource_id, user_id
FROM budgets WHERE EXTRACT(YEAR FROM month) < 2000
UNION ALL
SELECT 'LEGACY_EXPENSE_WITHOUT_WALLET', id, user_id FROM transactions WHERE wallet_id IS NULL
UNION ALL
SELECT 'LEGACY_EVENT_WITHOUT_ALLOCATION', t.id, t.user_id FROM transactions t
WHERE t.trip_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM event_expense_splits s WHERE s.transaction_id = t.id)
UNION ALL
SELECT 'UNVERIFIED_PROVIDER_LINK', id, user_id FROM wallets WHERE is_linked = TRUE;
