-- ============================================================================
-- Budget&Buddy Branch B — Flyway Migration V6
-- Description: Activity & Expense Templates
-- - Creates activity_templates table for quick expense entry templates
-- ============================================================================

CREATE TABLE activity_templates (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
    suggested_amount BIGINT NULL,
    description VARCHAR(255) NULL,
    emoji VARCHAR(10) NOT NULL DEFAULT '📝',
    is_custom BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_activity_templates_name_nonempty CHECK (TRIM(name) <> ''),
    CONSTRAINT chk_activity_templates_amount_positive CHECK (suggested_amount IS NULL OR suggested_amount >= 0)
);

CREATE INDEX idx_activity_templates_user ON activity_templates (user_id);

CREATE TRIGGER trg_activity_templates_audit
BEFORE INSERT OR UPDATE ON activity_templates
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();
