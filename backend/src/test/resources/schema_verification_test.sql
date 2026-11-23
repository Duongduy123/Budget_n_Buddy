-- =============================================================================
-- Budget&Buddy Branch B — PostgreSQL 16 Schema Verification Test Suite
-- Target File: backend/src/test/resources/schema_verification_test.sql
-- Description: Integration tests for V1 schema, FK deletion semantics,
--              triggers, and business constraints.
-- =============================================================================

BEGIN;

-- -----------------------------------------------------------------------------
-- TC1 & TC2: Audit Timestamps and Attempted Manual Overwrite
-- -----------------------------------------------------------------------------
-- Caller attempts to supply artificial past timestamps ('2000-01-01')
INSERT INTO users (name, email, password_hash, created_at, updated_at)
VALUES ('Alice Owner', 'alice@test.com', 'hash_alice', '2000-01-01 00:00:00', '2000-01-01 00:00:00');

-- Verification: DB trigger must have overwritten with current UTC time (year >= 2026)
DO $$
DECLARE
    v_created TIMESTAMP(6);
    v_updated TIMESTAMP(6);
BEGIN
    SELECT created_at, updated_at INTO v_created, v_updated FROM users WHERE email = 'alice@test.com';
    IF v_created = '2000-01-01 00:00:00'::timestamp THEN
        RAISE EXCEPTION 'TC2 FAILED: Caller-supplied created_at was not overwritten by trigger!';
    END IF;
    IF v_created <> v_updated THEN
        RAISE EXCEPTION 'TC1 FAILED: INSERT created_at and updated_at are not identical!';
    END IF;
END $$;

-- UPDATE: caller attempts to change created_at
UPDATE users 
SET name = 'Alice Modified', created_at = '1999-01-01 00:00:00' 
WHERE email = 'alice@test.com';

DO $$
DECLARE
    v_created TIMESTAMP(6);
    v_updated TIMESTAMP(6);
BEGIN
    SELECT created_at, updated_at INTO v_created, v_updated FROM users WHERE email = 'alice@test.com';
    IF v_created = '1999-01-01 00:00:00'::timestamp THEN
        RAISE EXCEPTION 'TC2 UPDATE FAILED: created_at immutability violated!';
    END IF;
    IF v_updated <= v_created THEN
        RAISE EXCEPTION 'TC1 UPDATE FAILED: updated_at was not refreshed!';
    END IF;
END $$;

-- -----------------------------------------------------------------------------
-- TC3: Reserved Keyword "limit" Quoting in association tables
-- -----------------------------------------------------------------------------
INSERT INTO users (name, email, password_hash, created_at, updated_at)
VALUES ('Bob Member', 'bob@test.com', 'hash_bob', NOW(), NOW());

INSERT INTO categories (user_id, name, created_at, updated_at)
VALUES (NULL, 'Food', NOW(), NOW()); -- System default

INSERT INTO budgets (user_id, month, total_limit, created_at, updated_at)
VALUES ((SELECT id FROM users WHERE email = 'alice@test.com'), '2026-12-01', 5000000, NOW(), NOW());

INSERT INTO budget_category_limits (budget_id, category_id, "limit", created_at, updated_at)
VALUES (
    (SELECT id FROM budgets WHERE user_id = (SELECT id FROM users WHERE email = 'alice@test.com')),
    (SELECT id FROM categories WHERE name = 'Food' AND user_id IS NULL),
    1500000,
    NOW(),
    NOW()
);

-- -----------------------------------------------------------------------------
-- TC4: Categories Uniqueness with System Defaults (NULLS NOT DISTINCT)
-- -----------------------------------------------------------------------------
DO $$
BEGIN
    -- Attempt duplicate system-default category
    INSERT INTO categories (user_id, name, created_at, updated_at)
    VALUES (NULL, 'Food', NOW(), NOW());
    RAISE EXCEPTION 'TC4 FAILED: Duplicate system-default category was allowed!';
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'TC4 PASSED: Duplicate NULL user_id category blocked as expected.';
END $$;

-- -----------------------------------------------------------------------------
-- TC5: Case-insensitive & Trimmed Email Uniqueness
-- -----------------------------------------------------------------------------
DO $$
BEGIN
    INSERT INTO users (name, email, password_hash, created_at, updated_at)
    VALUES ('Alice Duplicate', ' ALICE@TEST.COM ', 'hash_dup', NOW(), NOW());
    RAISE EXCEPTION 'TC5 FAILED: Duplicate email after trim/lowercase was allowed!';
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'TC5 PASSED: Case/trim duplicate email blocked as expected.';
END $$;

-- -----------------------------------------------------------------------------
-- TC6: Composite PK Uniqueness
-- -----------------------------------------------------------------------------
DO $$
DECLARE
    v_bid INT;
    v_cid INT;
BEGIN
    SELECT id INTO v_bid FROM budgets LIMIT 1;
    SELECT id INTO v_cid FROM categories LIMIT 1;
    INSERT INTO budget_category_limits (budget_id, category_id, "limit", created_at, updated_at)
    VALUES (v_bid, v_cid, 2000000, NOW(), NOW());
    RAISE EXCEPTION 'TC6 FAILED: Duplicate composite PK allowed!';
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'TC6 PASSED: Composite PK uniqueness enforced.';
END $$;

-- -----------------------------------------------------------------------------
-- TC7: Trip Deletion, Untagging & Cross-User Transaction Preservation
-- -----------------------------------------------------------------------------
-- Alice creates group budget and trip
INSERT INTO group_budgets (owner_id, total_limit, created_at, updated_at)
VALUES ((SELECT id FROM users WHERE email = 'alice@test.com'), 10000000, NOW(), NOW());

INSERT INTO trips (name, created_by, start_date, end_date, group_budget_id, created_at, updated_at)
VALUES (
    'Da Lat Trip',
    (SELECT id FROM users WHERE email = 'alice@test.com'),
    '2026-12-10',
    '2026-12-15',
    (SELECT id FROM group_budgets WHERE owner_id = (SELECT id FROM users WHERE email = 'alice@test.com')),
    NOW(),
    NOW()
);

-- Add Alice as OWNER and Bob as MEMBER in group_budget_members
INSERT INTO group_budget_members (group_budget_id, user_id, role, joined_at, created_at, updated_at)
VALUES 
    ((SELECT id FROM group_budgets LIMIT 1), (SELECT id FROM users WHERE email = 'alice@test.com'), 'OWNER', NOW(), NOW(), NOW()),
    ((SELECT id FROM group_budgets LIMIT 1), (SELECT id FROM users WHERE email = 'bob@test.com'), 'MEMBER', NOW(), NOW(), NOW());

-- Transactions tagged to Trip: Alice's transaction and Bob's transaction
INSERT INTO transactions (user_id, category_id, amount, date, input_source, trip_id, created_at, updated_at)
VALUES 
    ((SELECT id FROM users WHERE email = 'alice@test.com'), (SELECT id FROM categories WHERE name = 'Food'), 250000, NOW(), 'MANUAL', (SELECT id FROM trips LIMIT 1), NOW(), NOW()),
    ((SELECT id FROM users WHERE email = 'bob@test.com'), (SELECT id FROM categories WHERE name = 'Food'), 180000, NOW(), 'MANUAL', (SELECT id FROM trips LIMIT 1), NOW(), NOW());

-- Alice deletes the Trip
DELETE FROM trips WHERE name = 'Da Lat Trip';

-- Verify: Transactions of both Alice and Bob still exist, trip_id is NULL
DO $$
DECLARE
    v_alice_tx_trip INT;
    v_bob_tx_trip INT;
    v_bob_count INT;
BEGIN
    SELECT trip_id INTO v_alice_tx_trip FROM transactions WHERE user_id = (SELECT id FROM users WHERE email = 'alice@test.com');
    SELECT trip_id INTO v_bob_tx_trip FROM transactions WHERE user_id = (SELECT id FROM users WHERE email = 'bob@test.com');
    SELECT COUNT(*) INTO v_bob_count FROM transactions WHERE user_id = (SELECT id FROM users WHERE email = 'bob@test.com');

    IF v_bob_count <> 1 THEN
        RAISE EXCEPTION 'TC7 FAILED: Bob transaction was deleted!';
    END IF;
    IF v_alice_tx_trip IS NOT NULL OR v_bob_tx_trip IS NOT NULL THEN
        RAISE EXCEPTION 'TC7 FAILED: trip_id was not set to NULL on trip deletion!';
    END IF;
    RAISE NOTICE 'TC7 PASSED: Trip deletion untagged transactions without data loss.';
END $$;

-- -----------------------------------------------------------------------------
-- TC9: One-OWNER Invariant per Group Budget
-- -----------------------------------------------------------------------------
DO $$
DECLARE
    v_gbid INT;
    v_bob_id INT;
BEGIN
    SELECT id INTO v_gbid FROM group_budgets LIMIT 1;
    SELECT id INTO v_bob_id FROM users WHERE email = 'bob@test.com';
    -- Bob is already MEMBER; attempt to insert another OWNER
    INSERT INTO group_budget_members (group_budget_id, user_id, role, joined_at, created_at, updated_at)
    VALUES (v_gbid, v_bob_id, 'OWNER', NOW(), NOW(), NOW());
    RAISE EXCEPTION 'TC9 FAILED: Second OWNER was allowed!';
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'TC9 PASSED: Multiple owners blocked by partial unique index.';
END $$;

-- -----------------------------------------------------------------------------
-- TC8: Correct Account Deletion & Cross-User Preservation
-- -----------------------------------------------------------------------------
-- Re-create a trip and group budget owned by Alice, with Bob as member
INSERT INTO group_budgets (owner_id, total_limit, created_at, updated_at)
VALUES ((SELECT id FROM users WHERE email = 'alice@test.com'), 8000000, NOW(), NOW());

INSERT INTO trips (name, created_by, start_date, end_date, group_budget_id, created_at, updated_at)
VALUES (
    'Vung Tau Trip',
    (SELECT id FROM users WHERE email = 'alice@test.com'),
    '2026-12-20',
    '2026-12-22',
    (SELECT id FROM group_budgets ORDER BY id DESC LIMIT 1),
    NOW(),
    NOW()
);

INSERT INTO group_budget_members (group_budget_id, user_id, role, joined_at, created_at, updated_at)
VALUES 
    ((SELECT id FROM group_budgets ORDER BY id DESC LIMIT 1), (SELECT id FROM users WHERE email = 'alice@test.com'), 'OWNER', NOW(), NOW(), NOW()),
    ((SELECT id FROM group_budgets ORDER BY id DESC LIMIT 1), (SELECT id FROM users WHERE email = 'bob@test.com'), 'MEMBER', NOW(), NOW(), NOW());

-- Tag Bob's existing transaction to the new trip
UPDATE transactions 
SET trip_id = (SELECT id FROM trips WHERE name = 'Vung Tau Trip')
WHERE user_id = (SELECT id FROM users WHERE email = 'bob@test.com');

-- DELETE Alice's account!
DELETE FROM users WHERE email = 'alice@test.com';

-- Verification after Alice account deletion:
DO $$
DECLARE
    v_bob_user INT;
    v_bob_tx_count INT;
    v_bob_tx_trip INT;
    v_default_cat_count INT;
    v_alice_cat_count INT;
BEGIN
    -- 1. Bob's user account must exist
    SELECT id INTO v_bob_user FROM users WHERE email = 'bob@test.com';
    IF v_bob_user IS NULL THEN
        RAISE EXCEPTION 'TC8 FAILED: Bob user account was deleted!';
    END IF;

    -- 2. Bob's transactions must exist with trip_id = NULL
    SELECT COUNT(*), MAX(trip_id) INTO v_bob_tx_count, v_bob_tx_trip 
    FROM transactions WHERE user_id = v_bob_user;

    IF v_bob_tx_count <> 1 THEN
        RAISE EXCEPTION 'TC8 FAILED: Bob transaction was lost when Alice account deleted!';
    END IF;
    IF v_bob_tx_trip IS NOT NULL THEN
        RAISE EXCEPTION 'TC8 FAILED: Bob transaction trip_id was not set to NULL!';
    END IF;

    -- 3. System default category must survive
    SELECT COUNT(*) INTO v_default_cat_count FROM categories WHERE user_id IS NULL;
    IF v_default_cat_count <> 1 THEN
        RAISE EXCEPTION 'TC8 FAILED: System default category was deleted!';
    END IF;

    -- 4. Alice's data must be gone
    IF EXISTS (SELECT 1 FROM budgets WHERE user_id NOT IN (SELECT id FROM users)) THEN
        RAISE EXCEPTION 'TC8 FAILED: Orphan budgets exist!';
    END IF;
    IF EXISTS (SELECT 1 FROM group_budgets WHERE owner_id NOT IN (SELECT id FROM users)) THEN
        RAISE EXCEPTION 'TC8 FAILED: Orphan group budgets exist!';
    END IF;
    IF EXISTS (SELECT 1 FROM trips WHERE created_by NOT IN (SELECT id FROM users)) THEN
        RAISE EXCEPTION 'TC8 FAILED: Orphan trips exist!';
    END IF;

    RAISE NOTICE 'TC8 PASSED: Account deletion deleted Alice graph, preserved Bob data and default categories.';
END $$;

-- -----------------------------------------------------------------------------
-- TC10: Notification Attempts Cap & Breach Episode Uniqueness
-- -----------------------------------------------------------------------------
-- Create test alert state for Bob
INSERT INTO budgets (user_id, month, total_limit, created_at, updated_at)
VALUES ((SELECT id FROM users WHERE email = 'bob@test.com'), '2026-12-01', 3000000, NOW(), NOW());

INSERT INTO budget_alert_states (user_id, scope_type, scope_key, budget_id, is_breached, breach_episode, created_at, updated_at)
VALUES (
    (SELECT id FROM users WHERE email = 'bob@test.com'),
    'BUDGET',
    'budget:' || (SELECT id FROM budgets WHERE user_id = (SELECT id FROM users WHERE email = 'bob@test.com')),
    (SELECT id FROM budgets WHERE user_id = (SELECT id FROM users WHERE email = 'bob@test.com')),
    TRUE,
    1,
    NOW(),
    NOW()
);

-- Valid notification
INSERT INTO notifications (user_id, alert_state_id, breach_episode, notification_type, title, message, max_attempts, created_at, updated_at)
VALUES (
    (SELECT id FROM users WHERE email = 'bob@test.com'),
    (SELECT id FROM budget_alert_states LIMIT 1),
    1,
    'OVERRUN',
    'Budget Alert',
    'Spending exceeded threshold',
    5,
    NOW(),
    NOW()
);

-- Check max_attempts > 5 blocked
DO $$
BEGIN
    INSERT INTO notifications (user_id, alert_state_id, breach_episode, notification_type, title, message, max_attempts, created_at, updated_at)
    VALUES (
        (SELECT id FROM users WHERE email = 'bob@test.com'),
        (SELECT id FROM budget_alert_states LIMIT 1),
        2,
        'OVERRUN',
        'Budget Alert',
        'Spending exceeded threshold',
        6, -- Exceeds 5
        NOW(),
        NOW()
    );
    RAISE EXCEPTION 'TC10 FAILED: max_attempts > 5 was allowed!';
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'TC10 PASSED: max_attempts cap <= 5 enforced.';
END $$;

-- Check duplicate (alert_state_id, breach_episode) blocked
DO $$
BEGIN
    INSERT INTO notifications (user_id, alert_state_id, breach_episode, notification_type, title, message, max_attempts, created_at, updated_at)
    VALUES (
        (SELECT id FROM users WHERE email = 'bob@test.com'),
        (SELECT id FROM budget_alert_states LIMIT 1),
        1, -- Duplicate episode 1
        'OVERRUN',
        'Budget Alert',
        'Duplicate notification',
        5,
        NOW(),
        NOW()
    );
    RAISE EXCEPTION 'TC10 FAILED: Duplicate notification for episode was allowed!';
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'TC10 PASSED: Notification breach episode uniqueness enforced.';
END $$;

-- -----------------------------------------------------------------------------
-- TC11: Alert Evaluation Job Version Invariant
-- -----------------------------------------------------------------------------
DO $$
BEGIN
    INSERT INTO alert_evaluation_jobs (user_id, budget_month, requested_version, processed_version, created_at, updated_at)
    VALUES (
        (SELECT id FROM users WHERE email = 'bob@test.com'),
        '2026-12-01',
        1,
        2, -- Invalid: processed_version > requested_version
        NOW(),
        NOW()
    );
    RAISE EXCEPTION 'TC11 FAILED: processed_version > requested_version was allowed!';
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'TC11 PASSED: processed_version <= requested_version enforced.';
END $$;

ROLLBACK; -- Always rollback in test script to leave DB clean

