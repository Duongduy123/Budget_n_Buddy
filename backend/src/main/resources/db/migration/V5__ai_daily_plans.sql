-- ============================================================================
-- Budget&Buddy Branch B — Flyway Migration V5
-- Description: AI Mascot Buddy & Daily Plans Engine
-- - Creates daily_plans table for AI generated itineraries and budgets
-- - Creates daily_plan_items table for timed activity allocations
-- ============================================================================

-- 1. Create table daily_plans
CREATE TABLE daily_plans (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    plan_date DATE NOT NULL,
    title VARCHAR(255) NOT NULL,
    total_budget BIGINT NOT NULL,
    allocated_amount BIGINT NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_daily_plans_budget_positive CHECK (total_budget >= 0),
    CONSTRAINT chk_daily_plans_allocated_positive CHECK (allocated_amount >= 0),
    CONSTRAINT chk_daily_plans_title_nonempty CHECK (TRIM(title) <> ''),
    CONSTRAINT chk_daily_plans_status CHECK (status IN ('ACTIVE', 'COMPLETED', 'CANCELLED'))
);

CREATE INDEX idx_daily_plans_user_date ON daily_plans (user_id, plan_date);

CREATE TRIGGER trg_daily_plans_audit
BEFORE INSERT OR UPDATE ON daily_plans
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 2. Create table daily_plan_items
CREATE TABLE daily_plan_items (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    plan_id INTEGER NOT NULL REFERENCES daily_plans(id) ON DELETE CASCADE,
    time_slot VARCHAR(32) NOT NULL,
    activity_title VARCHAR(255) NOT NULL,
    category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
    estimated_amount BIGINT NOT NULL,
    venue_name VARCHAR(255) NULL,
    venue_address VARCHAR(255) NULL,
    google_maps_uri TEXT NULL,
    is_completed BOOLEAN NOT NULL DEFAULT FALSE,
    transaction_id INTEGER NULL REFERENCES transactions(id) ON DELETE SET NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_daily_plan_items_amount_positive CHECK (estimated_amount >= 0),
    CONSTRAINT chk_daily_plan_items_title_nonempty CHECK (TRIM(activity_title) <> '')
);

CREATE INDEX idx_daily_plan_items_plan_id ON daily_plan_items (plan_id);

CREATE TRIGGER trg_daily_plan_items_audit
BEFORE INSERT OR UPDATE ON daily_plan_items
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

