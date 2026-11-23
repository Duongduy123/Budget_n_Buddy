-- =============================================================================
-- Migration: V1__initial_schema.sql
-- Description: Initial 13-table schema for Budget&Buddy based on DBML data-schema.txt
-- Target Engine: PostgreSQL 16
-- Reference Date: 2026-11-09
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 0. Reusable DB-authoritative audit trigger function
--    Rules:
--    - INSERT: created_at and updated_at assigned identical current UTC timestamp.
--              Database-authoritative: caller-supplied created_at is strictly ignored and overwritten.
--    - UPDATE: created_at is strictly immutable; updated_at is refreshed to current UTC timestamp.
--    - Timezone: explicitly computed at UTC via (clock_timestamp() AT TIME ZONE 'UTC')
--                with microsecond precision, independent of session timezone.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_audit_timestamps()
RETURNS TRIGGER AS $$
DECLARE
    v_utc_now TIMESTAMP(6) WITHOUT TIME ZONE;
BEGIN
    v_utc_now := (clock_timestamp() AT TIME ZONE 'UTC');
    IF (TG_OP = 'INSERT') THEN
        NEW.created_at := v_utc_now;
        NEW.updated_at := v_utc_now;
    ELSIF (TG_OP = 'UPDATE') THEN
        NEW.created_at := OLD.created_at; -- enforce immutability of created_at
        NEW.updated_at := v_utc_now;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- =============================================================================
-- 1. CORE BUSINESS TABLES (9 Tables)
-- =============================================================================

-- 1.1 USERS
CREATE TABLE users (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_users_email_nonempty CHECK (TRIM(email) <> '')
);

-- Case-insensitive and whitespace-trimmed uniqueness for email
CREATE UNIQUE INDEX idx_users_email_unique ON users (LOWER(TRIM(email)));

CREATE TRIGGER trg_users_audit
BEFORE INSERT OR UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 1.2 CATEGORIES
-- user_id IS NULL -> System-default category (shared across all users)
-- user_id IS NOT NULL -> User-owned custom category
CREATE TABLE categories (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_categories_name_nonempty CHECK (TRIM(name) <> ''),
    CONSTRAINT uq_categories_user_name UNIQUE NULLS NOT DISTINCT (user_id, name)
);

CREATE TRIGGER trg_categories_audit
BEFORE INSERT OR UPDATE ON categories
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 1.3 BUDGETS (Personal Monthly Budget)
CREATE TABLE budgets (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    month DATE NOT NULL,
    total_limit BIGINT NOT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_budgets_month_first_day CHECK (EXTRACT(DAY FROM month) = 1),
    CONSTRAINT chk_budgets_total_limit_positive CHECK (total_limit > 0),
    CONSTRAINT uq_budgets_user_month UNIQUE (user_id, month)
);

CREATE TRIGGER trg_budgets_audit
BEFORE INSERT OR UPDATE ON budgets
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 1.4 BUDGET_CATEGORY_LIMITS (Association Table)
CREATE TABLE budget_category_limits (
    budget_id INTEGER NOT NULL REFERENCES budgets(id) ON DELETE CASCADE,
    category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
    "limit" BIGINT NOT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT pk_budget_category_limits PRIMARY KEY (budget_id, category_id),
    CONSTRAINT chk_bcl_limit_positive CHECK ("limit" > 0)
);

CREATE TRIGGER trg_bcl_audit
BEFORE INSERT OR UPDATE ON budget_category_limits
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 1.5 GROUP_BUDGETS
-- total_limit NULL indicates tracking-only mode (no overspending alerts)
CREATE TABLE group_budgets (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    owner_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    total_limit BIGINT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_group_budgets_limit CHECK (total_limit IS NULL OR total_limit > 0)
);

CREATE TRIGGER trg_group_budgets_audit
BEFORE INSERT OR UPDATE ON group_budgets
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 1.6 TRIPS
CREATE TABLE trips (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    created_by INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    group_budget_id INTEGER NOT NULL UNIQUE REFERENCES group_budgets(id) ON DELETE CASCADE,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_trip_dates CHECK (end_date >= start_date),
    CONSTRAINT chk_trips_name_nonempty CHECK (TRIM(name) <> '')
);

CREATE INDEX idx_trips_creator_dates ON trips (created_by, start_date, end_date);

CREATE TRIGGER trg_trips_audit
BEFORE INSERT OR UPDATE ON trips
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 1.7 TRANSACTIONS
-- trip_id is optional tag; ON DELETE SET NULL preserves user financial history if a trip is deleted
CREATE TABLE transactions (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
    amount BIGINT NOT NULL,
    date TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    note TEXT NULL,
    input_source VARCHAR(32) NOT NULL DEFAULT 'MANUAL',
    trip_id INTEGER NULL REFERENCES trips(id) ON DELETE SET NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_transactions_amount_positive CHECK (amount > 0),
    CONSTRAINT chk_transactions_input_source CHECK (input_source IN ('MANUAL', 'AI'))
);

CREATE INDEX idx_transactions_user_date ON transactions (user_id, date);
CREATE INDEX idx_transactions_trip_id ON transactions (trip_id);

CREATE TRIGGER trg_transactions_audit
BEFORE INSERT OR UPDATE ON transactions
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 1.8 GROUP_BUDGET_MEMBERS (Association Table)
CREATE TABLE group_budget_members (
    group_budget_id INTEGER NOT NULL REFERENCES group_budgets(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role VARCHAR(32) NOT NULL,
    joined_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    left_at TIMESTAMP(6) NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT pk_group_budget_members PRIMARY KEY (group_budget_id, user_id),
    CONSTRAINT chk_gbm_role CHECK (role IN ('OWNER', 'MEMBER'))
);

-- Invariant: At most one OWNER per group budget
CREATE UNIQUE INDEX uq_gbm_single_owner ON group_budget_members (group_budget_id) WHERE (role = 'OWNER');

CREATE TRIGGER trg_gbm_audit
BEFORE INSERT OR UPDATE ON group_budget_members
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 1.9 GROUP_BUDGET_CATEGORY_LIMITS (Association Table)
CREATE TABLE group_budget_category_limits (
    group_budget_id INTEGER NOT NULL REFERENCES group_budgets(id) ON DELETE CASCADE,
    category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
    "limit" BIGINT NOT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT pk_group_budget_category_limits PRIMARY KEY (group_budget_id, category_id),
    CONSTRAINT chk_gbcl_limit_positive CHECK ("limit" > 0)
);

CREATE TRIGGER trg_gbcl_audit
BEFORE INSERT OR UPDATE ON group_budget_category_limits
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- =============================================================================
-- 2. ALERT & NOTIFICATION TABLES (4 Tables)
-- =============================================================================

-- 2.1 BUDGET_ALERT_STATES
CREATE TABLE budget_alert_states (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    scope_type VARCHAR(32) NOT NULL,
    scope_key VARCHAR(128) NOT NULL,
    budget_id INTEGER NULL REFERENCES budgets(id) ON DELETE CASCADE,
    group_budget_id INTEGER NULL REFERENCES group_budgets(id) ON DELETE CASCADE,
    category_id INTEGER NULL REFERENCES categories(id) ON DELETE CASCADE,
    alert_type VARCHAR(64) NOT NULL DEFAULT 'FORECAST_OVERRUN',
    is_breached BOOLEAN NOT NULL DEFAULT FALSE,
    breach_episode INTEGER NOT NULL DEFAULT 0,
    breached_since TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    recovered_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    last_evaluated_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_alert_scope_type CHECK (scope_type IN ('BUDGET', 'CATEGORY', 'GROUP')),
    CONSTRAINT chk_alert_breach_episode CHECK (breach_episode >= 0),
    CONSTRAINT chk_alert_scope_fk_shape CHECK (
        (scope_type = 'BUDGET' AND budget_id IS NOT NULL AND category_id IS NULL AND group_budget_id IS NULL) OR
        (scope_type = 'CATEGORY' AND budget_id IS NOT NULL AND category_id IS NOT NULL AND group_budget_id IS NULL) OR
        (scope_type = 'GROUP' AND budget_id IS NULL AND category_id IS NULL AND group_budget_id IS NOT NULL)
    ),
    CONSTRAINT uq_alert_states_user_scope_type UNIQUE (user_id, scope_key, alert_type)
);

CREATE INDEX idx_alert_states_user_breached ON budget_alert_states (user_id, is_breached);

CREATE TRIGGER trg_budget_alert_states_audit
BEFORE INSERT OR UPDATE ON budget_alert_states
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 2.2 NOTIFICATIONS
CREATE TABLE notifications (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    alert_state_id INTEGER NOT NULL REFERENCES budget_alert_states(id) ON DELETE CASCADE,
    breach_episode INTEGER NOT NULL,
    notification_type VARCHAR(64) NOT NULL,
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    channel VARCHAR(32) NOT NULL DEFAULT 'PUSH',
    status VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    attempt_count INTEGER NOT NULL DEFAULT 0,
    max_attempts INTEGER NOT NULL DEFAULT 5,
    next_attempt_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    processing_lease_until TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    budget_id INTEGER NULL REFERENCES budgets(id) ON DELETE SET NULL,
    group_budget_id INTEGER NULL REFERENCES group_budgets(id) ON DELETE SET NULL,
    category_id INTEGER NULL REFERENCES categories(id) ON DELETE SET NULL,
    source_transaction_id INTEGER NULL REFERENCES transactions(id) ON DELETE SET NULL,
    observed_amount BIGINT NULL,
    threshold_amount BIGINT NULL,
    forecast_amount BIGINT NULL,
    provider_message_id VARCHAR(255) NULL,
    last_error TEXT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    sent_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    read_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    CONSTRAINT chk_notifications_breach_episode CHECK (breach_episode >= 0),
    CONSTRAINT chk_notifications_status CHECK (status IN ('PENDING', 'SENT', 'FAILED')),
    CONSTRAINT chk_notifications_attempts CHECK (attempt_count >= 0 AND max_attempts > 0),
    CONSTRAINT chk_notification_max_attempts_cap CHECK (max_attempts <= 5),
    CONSTRAINT chk_notification_attempt_limit CHECK (attempt_count <= max_attempts),
    CONSTRAINT uq_notifications_state_episode UNIQUE (alert_state_id, breach_episode)
);

CREATE INDEX idx_notifications_status_next ON notifications (status, next_attempt_at);
CREATE INDEX idx_notifications_user_created ON notifications (user_id, created_at);

CREATE TRIGGER trg_notifications_audit
BEFORE INSERT OR UPDATE ON notifications
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 2.3 ALERT_EVALUATION_JOBS
CREATE TABLE alert_evaluation_jobs (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    budget_month DATE NOT NULL,
    requested_version INTEGER NOT NULL DEFAULT 1,
    processed_version INTEGER NOT NULL DEFAULT 0,
    status VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    attempt_count INTEGER NOT NULL DEFAULT 0,
    available_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    locked_until TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    last_error TEXT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_aeb_month_first_day CHECK (EXTRACT(DAY FROM budget_month) = 1),
    CONSTRAINT chk_aeb_requested_version CHECK (requested_version >= 1),
    CONSTRAINT chk_aeb_attempt_count CHECK (attempt_count >= 0),
    CONSTRAINT chk_processed_version CHECK (processed_version >= 0 AND processed_version <= requested_version),
    CONSTRAINT uq_alert_jobs_user_month UNIQUE (user_id, budget_month)
);

CREATE INDEX idx_alert_jobs_status_available ON alert_evaluation_jobs (status, available_at);

CREATE TRIGGER trg_alert_jobs_audit
BEFORE INSERT OR UPDATE ON alert_evaluation_jobs
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- 2.4 PUSH_SUBSCRIPTIONS
CREATE TABLE push_subscriptions (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    endpoint TEXT NOT NULL,
    p256dh TEXT NOT NULL,
    auth_key TEXT NOT NULL,
    user_agent VARCHAR(512) NULL,
    last_success_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT uq_push_subscriptions_endpoint UNIQUE (endpoint)
);

CREATE TRIGGER trg_push_subscriptions_audit
BEFORE INSERT OR UPDATE ON push_subscriptions
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

