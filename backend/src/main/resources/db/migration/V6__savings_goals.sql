-- ============================================================================
-- Budget&Buddy - Flyway Migration V6
-- Description: Savings goals ("hu tiet kiem") ported from the group_management branch.
-- - Adds savings_goals (per-user, integer VND amounts, DB-authoritative audit timestamps).
-- V1..V5 are untouched (frozen baseline, see AGENTS.md section 5).
-- ============================================================================

CREATE TABLE savings_goals (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    target_amount BIGINT NOT NULL,
    current_amount BIGINT NOT NULL DEFAULT 0,
    target_date DATE NULL,
    category VARCHAR(64) NOT NULL DEFAULT 'General',
    icon VARCHAR(64) NOT NULL DEFAULT 'savings',
    color VARCHAR(16) NOT NULL DEFAULT '#10B981',
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_savings_goals_name_nonempty CHECK (TRIM(name) <> ''),
    CONSTRAINT chk_savings_goals_target_positive CHECK (target_amount > 0),
    CONSTRAINT chk_savings_goals_current_nonneg CHECK (current_amount >= 0)
);

CREATE INDEX idx_savings_goals_user_id ON savings_goals (user_id);

CREATE TRIGGER trg_savings_goals_audit
BEFORE INSERT OR UPDATE ON savings_goals
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();
