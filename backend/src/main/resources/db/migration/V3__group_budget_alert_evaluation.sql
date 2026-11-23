-- ============================================================================
-- Budget&Buddy Branch B — Flyway Migration V3
-- Description: Group Budget Alert Evaluation Engine (Slice 4F.2)
-- - Creates durable group_alert_evaluation_jobs queue table
-- - Evolves budget_alert_states constraints to support GROUP_CATEGORY scope
-- ============================================================================

-- 1. Create table group_alert_evaluation_jobs
CREATE TABLE group_alert_evaluation_jobs (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    group_budget_id INTEGER NOT NULL REFERENCES group_budgets(id) ON DELETE CASCADE,
    requested_version INTEGER NOT NULL DEFAULT 1,
    processed_version INTEGER NOT NULL DEFAULT 0,
    status VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    attempt_count INTEGER NOT NULL DEFAULT 0,
    available_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    locked_until TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    last_error TEXT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_gaej_requested_version CHECK (requested_version >= 1),
    CONSTRAINT chk_gaej_attempt_count CHECK (attempt_count >= 0),
    CONSTRAINT chk_gaej_processed_version CHECK (processed_version >= 0 AND processed_version <= requested_version),
    CONSTRAINT uq_group_alert_jobs_group UNIQUE (group_budget_id)
);

CREATE INDEX idx_group_alert_jobs_status_available ON group_alert_evaluation_jobs (status, available_at);

CREATE TRIGGER trg_group_alert_jobs_audit
BEFORE INSERT OR UPDATE ON group_alert_evaluation_jobs
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 2. Evolve budget_alert_states constraints to support GROUP_CATEGORY scope
ALTER TABLE budget_alert_states DROP CONSTRAINT chk_alert_scope_type;
ALTER TABLE budget_alert_states ADD CONSTRAINT chk_alert_scope_type
    CHECK (scope_type IN ('BUDGET', 'CATEGORY', 'GROUP', 'GROUP_CATEGORY'));

ALTER TABLE budget_alert_states DROP CONSTRAINT chk_alert_scope_fk_shape;
ALTER TABLE budget_alert_states ADD CONSTRAINT chk_alert_scope_fk_shape CHECK (
    (scope_type = 'BUDGET' AND budget_id IS NOT NULL AND category_id IS NULL AND group_budget_id IS NULL) OR
    (scope_type = 'CATEGORY' AND budget_id IS NOT NULL AND category_id IS NOT NULL AND group_budget_id IS NULL) OR
    (scope_type = 'GROUP' AND budget_id IS NULL AND category_id IS NULL AND group_budget_id IS NOT NULL) OR
    (scope_type = 'GROUP_CATEGORY' AND budget_id IS NULL AND category_id IS NOT NULL AND group_budget_id IS NOT NULL)
);

