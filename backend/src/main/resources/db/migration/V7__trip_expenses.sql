-- ============================================================================
-- Budget&Buddy - Flyway Migration V7
-- Description: Group trip expenses, split bill and receipt images
--              (ported from the group_management branch).
-- - trip_expenses: who paid what inside a trip (integer VND, optional receipt image).
-- - trip_expense_splits: which trip members share each expense (composite PK).
-- These tables are independent of transactions.trip_id / group budget tracking.
-- V1..V6 are untouched.
-- ============================================================================

CREATE TABLE trip_expenses (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    trip_id INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    amount BIGINT NOT NULL,
    category VARCHAR(32) NOT NULL DEFAULT 'other',
    payer_user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_by INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    expense_date TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    receipt_image_base64 TEXT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_trip_expenses_title_nonempty CHECK (TRIM(title) <> ''),
    CONSTRAINT chk_trip_expenses_amount_positive CHECK (amount > 0)
);

CREATE INDEX idx_trip_expenses_trip_date ON trip_expenses (trip_id, expense_date);

CREATE TRIGGER trg_trip_expenses_audit
BEFORE INSERT OR UPDATE ON trip_expenses
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

CREATE TABLE trip_expense_splits (
    expense_id INTEGER NOT NULL REFERENCES trip_expenses(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    PRIMARY KEY (expense_id, user_id)
);

CREATE TRIGGER trg_trip_expense_splits_audit
BEFORE INSERT OR UPDATE ON trip_expense_splits
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();
