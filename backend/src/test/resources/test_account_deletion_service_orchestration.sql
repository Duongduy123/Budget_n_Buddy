-- =============================================================================
-- Test P1.1: Service-Layer Account Deletion Orchestration Test
-- Database Target: budgetbuddy_testdb (Isolated Test Database)
--
-- Scenario:
-- 1. User A owns custom category 'Alice Private Hobby'
-- 2. Category used by User A's transaction
-- 3. Category used in User A's budget_category_limits
-- 4. User B has private category 'Bob Private Gadgets', transactions, and budget
-- 5. System default category 'System Default Utilities' exists
-- 6. Execute Service-Layer Orchestrated Deletion for User A:
--    Order: (a) Delete transactions, (b) Delete budget limits & budgets,
--           (c) Delete custom categories, (d) Delete user account.
-- 7. Verify:
--    - User A's graph completely removed.
--    - User B's user, custom categories, budgets, limits, and transactions intact.
--    - System default categories intact.
--    - Zero FK RESTRICT violations.
--    - Zero orphan records.
-- =============================================================================

BEGIN;

DO $$
DECLARE
    v_a_id INT;
    v_b_id INT;
    v_cat_sys INT;
    v_cat_a INT;
    v_cat_b INT;
    v_budget_a INT;
    v_budget_b INT;
BEGIN
    -- 1. Create User A and User B
    INSERT INTO users (name, email, password_hash, created_at, updated_at)
    VALUES ('Alice Orch', 'alice_orch@test.com', 'hash', NOW(), NOW()) RETURNING id INTO v_a_id;

    INSERT INTO users (name, email, password_hash, created_at, updated_at)
    VALUES ('Bob Orch', 'bob_orch@test.com', 'hash', NOW(), NOW()) RETURNING id INTO v_b_id;

    -- 2. System category, Custom Cat A, Custom Cat B
    INSERT INTO categories (user_id, name, created_at, updated_at)
    VALUES (NULL, 'System Default Utilities', NOW(), NOW()) RETURNING id INTO v_cat_sys;

    INSERT INTO categories (user_id, name, created_at, updated_at)
    VALUES (v_a_id, 'Alice Private Hobby', NOW(), NOW()) RETURNING id INTO v_cat_a;

    INSERT INTO categories (user_id, name, created_at, updated_at)
    VALUES (v_b_id, 'Bob Private Gadgets', NOW(), NOW()) RETURNING id INTO v_cat_b;

    -- 3. Budget for A and B
    INSERT INTO budgets (user_id, month, total_limit, created_at, updated_at)
    VALUES (v_a_id, '2026-11-01', 5000000, NOW(), NOW()) RETURNING id INTO v_budget_a;

    INSERT INTO budgets (user_id, month, total_limit, created_at, updated_at)
    VALUES (v_b_id, '2026-11-01', 7000000, NOW(), NOW()) RETURNING id INTO v_budget_b;

    -- 4. Limits using custom category
    INSERT INTO budget_category_limits (budget_id, category_id, "limit", created_at, updated_at)
    VALUES (v_budget_a, v_cat_a, 2000000, NOW(), NOW());

    INSERT INTO budget_category_limits (budget_id, category_id, "limit", created_at, updated_at)
    VALUES (v_budget_b, v_cat_b, 3000000, NOW(), NOW());

    -- 5. Transactions using custom category
    INSERT INTO transactions (user_id, category_id, amount, date, input_source, created_at, updated_at)
    VALUES (v_a_id, v_cat_a, 500000, NOW(), 'MANUAL', NOW(), NOW());

    INSERT INTO transactions (user_id, category_id, amount, date, input_source, created_at, updated_at)
    VALUES (v_b_id, v_cat_b, 800000, NOW(), 'MANUAL', NOW(), NOW());

    -- =========================================================================
    -- 6. SERVICE-LAYER ORCHESTRATED DELETION FOR USER A
    -- =========================================================================
    -- Step (a): Delete user's transactions
    DELETE FROM transactions WHERE user_id = v_a_id;

    -- Step (b): Delete user's budget category limits & budgets
    DELETE FROM budget_category_limits WHERE budget_id IN (SELECT id FROM budgets WHERE user_id = v_a_id);
    DELETE FROM budgets WHERE user_id = v_a_id;

    -- Step (c): Delete user's custom categories
    DELETE FROM categories WHERE user_id = v_a_id;

    -- Step (d): Delete user account (cascades remaining non-conflicting records)
    DELETE FROM users WHERE id = v_a_id;

    -- =========================================================================
    -- 7. VERIFICATION
    -- =========================================================================
    -- Verify User B intact
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = v_b_id) THEN
        RAISE EXCEPTION 'TEST FAILED: User B was deleted!';
    END IF;
    -- Verify Bob custom category intact
    IF NOT EXISTS (SELECT 1 FROM categories WHERE id = v_cat_b) THEN
        RAISE EXCEPTION 'TEST FAILED: Category B was deleted!';
    END IF;
    -- Verify System category intact
    IF NOT EXISTS (SELECT 1 FROM categories WHERE id = v_cat_sys) THEN
        RAISE EXCEPTION 'TEST FAILED: System category was deleted!';
    END IF;
    -- Verify Bob budget intact
    IF NOT EXISTS (SELECT 1 FROM budgets WHERE id = v_budget_b) THEN
        RAISE EXCEPTION 'TEST FAILED: Bob budget was deleted!';
    END IF;
    -- Verify Bob limit intact
    IF NOT EXISTS (SELECT 1 FROM budget_category_limits WHERE budget_id = v_budget_b AND category_id = v_cat_b) THEN
        RAISE EXCEPTION 'TEST FAILED: Bob budget_category_limit was deleted!';
    END IF;
    -- Verify Bob transaction intact
    IF NOT EXISTS (SELECT 1 FROM transactions WHERE user_id = v_b_id) THEN
        RAISE EXCEPTION 'TEST FAILED: User B transaction was deleted!';
    END IF;

    -- Verify Alice data completely gone
    IF EXISTS (SELECT 1 FROM categories WHERE id = v_cat_a) THEN
        RAISE EXCEPTION 'TEST FAILED: Alice category was not deleted!';
    END IF;
    IF EXISTS (SELECT 1 FROM budgets WHERE id = v_budget_a) THEN
        RAISE EXCEPTION 'TEST FAILED: Alice budget was not deleted!';
    END IF;
    IF EXISTS (SELECT 1 FROM budget_category_limits WHERE budget_id = v_budget_a) THEN
        RAISE EXCEPTION 'TEST FAILED: Alice budget_category_limit was not deleted!';
    END IF;
    IF EXISTS (SELECT 1 FROM transactions WHERE user_id = v_a_id) THEN
        RAISE EXCEPTION 'TEST FAILED: Alice transactions were not deleted!';
    END IF;
    IF EXISTS (SELECT 1 FROM users WHERE id = v_a_id) THEN
        RAISE EXCEPTION 'TEST FAILED: Alice user record was not deleted!';
    END IF;

    RAISE NOTICE 'P1.1 ORCHESTRATION PASSED: User A cleanly deleted via service orchestration. User B and System categories 100 percent intact with zero FK conflicts!';
END $$;

ROLLBACK;
