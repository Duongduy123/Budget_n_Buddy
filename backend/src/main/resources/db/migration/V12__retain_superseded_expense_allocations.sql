-- Preserve superseded allocations referenced by offset proposal history.
ALTER TABLE event_expense_splits ADD COLUMN retired_at TIMESTAMP(6) WITHOUT TIME ZONE;
ALTER TABLE event_expense_splits DROP CONSTRAINT uq_event_splits_tx_user;
CREATE UNIQUE INDEX uq_event_splits_active_tx_user ON event_expense_splits(transaction_id,user_id) WHERE retired_at IS NULL;
CREATE OR REPLACE VIEW event_debt_balances AS
WITH payments AS (
    SELECT debt_split_id, sum(amount) AS paid_amount, count(*) AS payment_count
    FROM member_payments WHERE debt_split_id IS NOT NULL GROUP BY debt_split_id
), offsets AS (
    SELECT a.debt_split_id, sum(a.amount) AS offset_amount
    FROM debt_offset_allocations a JOIN debt_offset_proposals p ON p.id = a.proposal_id
    WHERE p.status = 'APPLIED' GROUP BY a.debt_split_id
)
SELECT s.id AS debt_id, s.transaction_id, s.trip_id, s.user_id AS debtor_user_id,
    coalesce(t.paid_by_user_id, t.user_id) AS creditor_user_id,
    s.share_amount AS original_amount,
    coalesce(p.paid_amount, 0) AS paid_amount,
    coalesce(o.offset_amount, 0) AS offset_amount,
    CASE WHEN s.legacy_settled THEN s.share_amount ELSE 0 END AS legacy_settled_amount,
    s.share_amount - coalesce(p.paid_amount, 0) - coalesce(o.offset_amount, 0)
        - CASE WHEN s.legacy_settled THEN s.share_amount ELSE 0 END AS remaining_amount,
    coalesce(p.payment_count, 0) AS payment_count,
    s.receiving_wallet_id, s.settlement_version, s.created_at
FROM event_expense_splits s
JOIN transactions t ON t.id = s.transaction_id AND t.trip_id = s.trip_id
LEFT JOIN payments p ON p.debt_split_id = s.id
LEFT JOIN offsets o ON o.debt_split_id = s.id
WHERE t.deleted_at IS NULL AND s.retired_at IS NULL AND s.share_amount > 0
    AND s.user_id <> coalesce(t.paid_by_user_id, t.user_id);
