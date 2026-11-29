CREATE OR REPLACE VIEW financial_data_review AS
SELECT 'BUDGET_MONTH'::text AS issue, id AS resource_id, user_id
FROM budgets WHERE EXTRACT(YEAR FROM month) < 2000
UNION ALL
SELECT 'LEGACY_EXPENSE_WITHOUT_WALLET', id, user_id FROM transactions WHERE wallet_id IS NULL AND deleted_at IS NULL
UNION ALL
SELECT 'LEGACY_EVENT_WITHOUT_ALLOCATION', t.id, t.user_id FROM transactions t
WHERE t.deleted_at IS NULL AND t.trip_id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM event_expense_splits s WHERE s.transaction_id=t.id AND s.retired_at IS NULL)
UNION ALL
SELECT 'UNVERIFIED_PROVIDER_LINK', id, user_id FROM wallets WHERE is_linked=TRUE AND archived_at IS NULL;
