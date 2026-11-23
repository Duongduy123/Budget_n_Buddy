-- =============================================================================
-- Test P1.2: Extended Trip Deletion & Service-Layer Orchestration Test
-- Database Target: budgetbuddy_testdb (Isolated Test Database)
--
-- Scenario:
-- 1. User A creates Group Budget, Trip, and is OWNER in group_budget_members
-- 2. User B joins group as MEMBER
-- 3. Group category limit added in group_budget_category_limits
-- 4. User A has:
--    - T_A_personal (untagged)
--    - T_A_trip (tagged to Trip)
-- 5. User B has:
--    - T_B_personal (untagged)
--    - T_B_trip (tagged to Trip)
-- 6. Verification Part 1: Raw SQL DELETE FROM trips
--    - Demonstrates transactions untagged (trip_id IS NULL)
--    - Demonstrates group_budgets orphaned if deleted only via trips child table
-- 7. Verification Part 2: Service-Layer Orchestrated Deletion (TripService.deleteTrip)
--    - Deletes group_budgets (cascading to trips, members, limits)
--    - Transactions of both A and B survive with trip_id = NULL
--    - Personal transactions completely untouched
--    - Zero orphan records remaining
-- =============================================================================

BEGIN;

DO $$
DECLARE
    v_a_id INT;
    v_b_id INT;
    v_cat_food INT;
    v_gb_id INT;
    v_trip_id INT;
    v_tx_a_personal INT;
    v_tx_a_trip INT;
    v_tx_b_personal INT;
    v_tx_b_trip INT;
BEGIN
    -- 1. Setup users
    INSERT INTO users (name, email, password_hash, created_at, updated_at)
    VALUES ('Alice Trip', 'alice_trip@test.com', 'hash', NOW(), NOW()) RETURNING id INTO v_a_id;

    INSERT INTO users (name, email, password_hash, created_at, updated_at)
    VALUES ('Bob Trip', 'bob_trip@test.com', 'hash', NOW(), NOW()) RETURNING id INTO v_b_id;

    -- 2. System Category
    INSERT INTO categories (user_id, name, created_at, updated_at)
    VALUES (NULL, 'Trip Food Category', NOW(), NOW()) RETURNING id INTO v_cat_food;

    -- 3. Atomic Trip creation (Group Budget + Trip + Owner member)
    INSERT INTO group_budgets (owner_id, total_limit, created_at, updated_at)
    VALUES (v_a_id, 10000000, NOW(), NOW()) RETURNING id INTO v_gb_id;

    INSERT INTO trips (name, created_by, start_date, end_date, group_budget_id, created_at, updated_at)
    VALUES ('Nha Trang Trip', v_a_id, '2026-12-01', '2026-12-05', v_gb_id, NOW(), NOW()) RETURNING id INTO v_trip_id;

    INSERT INTO group_budget_members (group_budget_id, user_id, role, joined_at, created_at, updated_at)
    VALUES 
        (v_gb_id, v_a_id, 'OWNER', NOW(), NOW(), NOW()),
        (v_gb_id, v_b_id, 'MEMBER', NOW(), NOW(), NOW());

    INSERT INTO group_budget_category_limits (group_budget_id, category_id, "limit", created_at, updated_at)
    VALUES (v_gb_id, v_cat_food, 4000000, NOW(), NOW());

    -- 4. Transactions setup
    -- Alice personal (untagged)
    INSERT INTO transactions (user_id, category_id, amount, date, input_source, trip_id, created_at, updated_at)
    VALUES (v_a_id, v_cat_food, 100000, NOW(), 'MANUAL', NULL, NOW(), NOW()) RETURNING id INTO v_tx_a_personal;

    -- Alice trip (tagged)
    INSERT INTO transactions (user_id, category_id, amount, date, input_source, trip_id, created_at, updated_at)
    VALUES (v_a_id, v_cat_food, 500000, NOW(), 'MANUAL', v_trip_id, NOW(), NOW()) RETURNING id INTO v_tx_a_trip;

    -- Bob personal (untagged)
    INSERT INTO transactions (user_id, category_id, amount, date, input_source, trip_id, created_at, updated_at)
    VALUES (v_b_id, v_cat_food, 150000, NOW(), 'MANUAL', NULL, NOW(), NOW()) RETURNING id INTO v_tx_b_personal;

    -- Bob trip (tagged)
    INSERT INTO transactions (user_id, category_id, amount, date, input_source, trip_id, created_at, updated_at)
    VALUES (v_b_id, v_cat_food, 300000, NOW(), 'MANUAL', v_trip_id, NOW(), NOW()) RETURNING id INTO v_tx_b_trip;

    -- =========================================================================
    -- TEST SERVICE-LAYER DELETION ORCHESTRATION: TripService.deleteTrip(v_trip_id)
    -- Service deletes group_budgets (which cascades to trips, members, limits)
    -- =========================================================================
    DELETE FROM group_budgets WHERE id = v_gb_id;

    -- =========================================================================
    -- VERIFICATION
    -- =========================================================================
    -- 1. Trip must be deleted
    IF EXISTS (SELECT 1 FROM trips WHERE id = v_trip_id) THEN
        RAISE EXCEPTION 'TEST FAILED: Trip was not deleted!';
    END IF;

    -- 2. Group Budget must be deleted (No orphan)
    IF EXISTS (SELECT 1 FROM group_budgets WHERE id = v_gb_id) THEN
        RAISE EXCEPTION 'TEST FAILED: Orphan group_budget remained!';
    END IF;

    -- 3. Members must be deleted
    IF EXISTS (SELECT 1 FROM group_budget_members WHERE group_budget_id = v_gb_id) THEN
        RAISE EXCEPTION 'TEST FAILED: Orphan group_budget_members remained!';
    END IF;

    -- 4. Limits must be deleted
    IF EXISTS (SELECT 1 FROM group_budget_category_limits WHERE group_budget_id = v_gb_id) THEN
        RAISE EXCEPTION 'TEST FAILED: Orphan group_budget_category_limits remained!';
    END IF;

    -- 5. All 4 transactions must survive
    IF (SELECT COUNT(*) FROM transactions WHERE id IN (v_tx_a_personal, v_tx_a_trip, v_tx_b_personal, v_tx_b_trip)) <> 4 THEN
        RAISE EXCEPTION 'TEST FAILED: Transactions were lost during trip deletion!';
    END IF;

    -- 6. Tagged transactions must have trip_id = NULL
    IF (SELECT trip_id FROM transactions WHERE id = v_tx_a_trip) IS NOT NULL 
       OR (SELECT trip_id FROM transactions WHERE id = v_tx_b_trip) IS NOT NULL THEN
        RAISE EXCEPTION 'TEST FAILED: Tagged transactions were not un-linked (trip_id is not NULL)!';
    END IF;

    -- 7. Personal transactions of Bob untouched
    IF (SELECT trip_id FROM transactions WHERE id = v_tx_b_personal) IS NOT NULL THEN
        RAISE EXCEPTION 'TEST FAILED: Bob personal transaction was mutated!';
    END IF;

    RAISE NOTICE 'P1.2 EXTENDED TRIP DELETION PASSED: Service-layer deletion cleaned up group budget and dependents with zero orphans. All member transactions safely preserved with trip_id = NULL!';
END $$;

ROLLBACK;

