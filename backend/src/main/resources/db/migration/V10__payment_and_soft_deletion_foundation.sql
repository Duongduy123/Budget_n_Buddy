-- Additive foundation only: services enable these capabilities in subsequent steps.
-- Existing balances and settled flags are deliberately not rewritten.
ALTER TABLE users ADD COLUMN deleted_at TIMESTAMP(6) WITHOUT TIME ZONE;
ALTER TABLE transactions ADD COLUMN deleted_at TIMESTAMP(6) WITHOUT TIME ZONE;
ALTER TABLE transactions ADD COLUMN deleted_by_user_id INTEGER REFERENCES users(id);
ALTER TABLE transactions ADD COLUMN deletion_reason TEXT;
ALTER TABLE transactions ADD CONSTRAINT chk_transaction_deletion_metadata CHECK (
    (deleted_at IS NULL AND deleted_by_user_id IS NULL AND deletion_reason IS NULL)
    OR (deleted_at IS NOT NULL AND deleted_by_user_id IS NOT NULL
        AND deletion_reason IS NOT NULL AND length(trim(deletion_reason)) > 0));
ALTER TABLE wallets ADD COLUMN archived_at TIMESTAMP(6) WITHOUT TIME ZONE;
ALTER TABLE trips ADD COLUMN archived_at TIMESTAMP(6) WITHOUT TIME ZONE;
ALTER TABLE group_budgets ADD COLUMN archived_at TIMESTAMP(6) WITHOUT TIME ZONE;

-- This snapshot distinguishes pre-existing manual settlements from new payments.
ALTER TABLE event_expense_splits ADD COLUMN legacy_settled BOOLEAN NOT NULL DEFAULT FALSE;
UPDATE event_expense_splits SET legacy_settled = is_settled;
ALTER TABLE event_expense_splits ADD COLUMN receiving_wallet_id INTEGER REFERENCES wallets(id);
ALTER TABLE event_expense_splits ADD COLUMN settlement_version BIGINT NOT NULL DEFAULT 0;

CREATE TABLE member_payments (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sender_user_id INTEGER NOT NULL REFERENCES users(id),
    recipient_user_id INTEGER NOT NULL REFERENCES users(id),
    from_wallet_id INTEGER NOT NULL REFERENCES wallets(id),
    to_wallet_id INTEGER NOT NULL REFERENCES wallets(id),
    amount BIGINT NOT NULL CHECK (amount > 0),
    payment_type VARCHAR(32) NOT NULL CHECK (payment_type IN ('DIRECT_TRANSFER', 'DEBT_PAYMENT')),
    debt_split_id INTEGER REFERENCES event_expense_splits(id),
    installment_number INTEGER,
    request_key VARCHAR(100) NOT NULL CHECK (length(trim(request_key)) > 0),
    request_fingerprint VARCHAR(64) NOT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL DEFAULT (clock_timestamp() AT TIME ZONE 'UTC'),
    CONSTRAINT uq_member_payment_request UNIQUE (sender_user_id, request_key),
    CONSTRAINT uq_member_payment_installment UNIQUE (debt_split_id, installment_number),
    CONSTRAINT chk_member_payment_distinct CHECK (sender_user_id <> recipient_user_id AND from_wallet_id <> to_wallet_id),
    CONSTRAINT chk_member_payment_debt CHECK (
        (payment_type = 'DIRECT_TRANSFER' AND debt_split_id IS NULL AND installment_number IS NULL)
        OR (payment_type = 'DEBT_PAYMENT' AND debt_split_id IS NOT NULL
            AND installment_number IS NOT NULL AND installment_number BETWEEN 1 AND 3))
);
CREATE INDEX idx_member_payment_recipient ON member_payments(recipient_user_id, id);

CREATE TABLE debt_offset_proposals (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    trip_id INTEGER NOT NULL REFERENCES trips(id),
    proposer_user_id INTEGER NOT NULL REFERENCES users(id),
    counterparty_user_id INTEGER NOT NULL REFERENCES users(id),
    amount BIGINT NOT NULL CHECK (amount > 0),
    status VARCHAR(16) NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'APPLIED', 'REJECTED', 'CANCELLED', 'STALE')),
    request_key VARCHAR(100) NOT NULL CHECK (length(trim(request_key)) > 0),
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL DEFAULT (clock_timestamp() AT TIME ZONE 'UTC'),
    resolved_at TIMESTAMP(6) WITHOUT TIME ZONE,
    CONSTRAINT chk_offset_distinct_users CHECK (proposer_user_id <> counterparty_user_id),
    CONSTRAINT uq_offset_request UNIQUE (proposer_user_id, request_key)
);
CREATE TABLE debt_offset_allocations (
    proposal_id INTEGER NOT NULL REFERENCES debt_offset_proposals(id),
    debt_split_id INTEGER NOT NULL REFERENCES event_expense_splits(id),
    amount BIGINT NOT NULL CHECK (amount > 0),
    expected_version BIGINT NOT NULL,
    PRIMARY KEY (proposal_id, debt_split_id)
);
CREATE INDEX idx_offset_allocation_debt ON debt_offset_allocations(debt_split_id);

-- Reuse the fenced push queue; budget notifications retain their existing key.
ALTER TABLE notifications ALTER COLUMN alert_state_id DROP NOT NULL;
ALTER TABLE notifications ALTER COLUMN breach_episode DROP NOT NULL;
ALTER TABLE notifications ADD COLUMN payment_id INTEGER REFERENCES member_payments(id);
ALTER TABLE notifications ADD COLUMN offset_proposal_id INTEGER REFERENCES debt_offset_proposals(id);
ALTER TABLE notifications ADD COLUMN financial_event_key VARCHAR(160);
ALTER TABLE notifications ADD CONSTRAINT uq_notification_financial_event UNIQUE (user_id, financial_event_key);
ALTER TABLE notifications ADD CONSTRAINT chk_notification_source CHECK (
    (alert_state_id IS NOT NULL AND breach_episode IS NOT NULL
        AND payment_id IS NULL AND offset_proposal_id IS NULL AND financial_event_key IS NULL)
    OR (alert_state_id IS NULL AND breach_episode IS NULL AND financial_event_key IS NOT NULL
        AND ((payment_id IS NOT NULL AND offset_proposal_id IS NULL)
            OR (payment_id IS NULL AND offset_proposal_id IS NOT NULL))));
