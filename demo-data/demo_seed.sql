-- =============================================================================
-- Budget&Buddy — dữ liệu demo cơ bản (idempotent: chạy lại nhiều lần không nhân đôi)
-- Chạy SAU khi backend đã khởi động ít nhất một lần (Flyway đã tạo bảng).
-- Tài khoản (mật khẩu chỉ dùng cho demo):
--   demo@budgetbuddy.vn / demo123     (chủ chuyến đi)
--   test@budgetbuddy.vn / test123
--   lan@budgetbuddy.vn  / demo123
--   minh@budgetbuddy.vn / demo123
-- Ngày tháng tính theo thời điểm chạy script, nên dữ liệu luôn "mới".
-- =============================================================================
DO $seed$
DECLARE
    v_demo INT; v_test INT; v_lan INT; v_minh INT;
    v_food INT; v_move INT; v_shop INT; v_groc INT; v_fun INT; v_util INT; v_health INT;
    v_gb INT; v_trip INT; v_exp INT;
    v_now TIMESTAMP := (now() AT TIME ZONE 'UTC');
    v_month DATE := date_trunc('month', current_date)::date;
    v_b INT;
BEGIN
    IF EXISTS (SELECT 1 FROM users WHERE LOWER(email) = 'lan@budgetbuddy.vn') THEN
        RAISE NOTICE 'Dữ liệu demo đã tồn tại — bỏ qua.';
        RETURN;
    END IF;

    -- 1. Danh mục hệ thống (chỉ thêm nếu thiếu; DataInitializer cũng tạo cùng tên)
    INSERT INTO categories (user_id, name, is_active, created_at, updated_at)
    SELECT NULL, n, TRUE, v_now, v_now
    FROM unnest(ARRAY['Ăn uống','Di chuyển','Mua sắm','Thực phẩm','Giải trí','Tiện ích','Giáo dục','Sức khỏe','Nhà ở','Khác']) AS n
    WHERE NOT EXISTS (SELECT 1 FROM categories c WHERE c.user_id IS NULL AND c.name = n);

    SELECT id INTO v_food   FROM categories WHERE user_id IS NULL AND name = 'Ăn uống';
    SELECT id INTO v_move   FROM categories WHERE user_id IS NULL AND name = 'Di chuyển';
    SELECT id INTO v_shop   FROM categories WHERE user_id IS NULL AND name = 'Mua sắm';
    SELECT id INTO v_groc   FROM categories WHERE user_id IS NULL AND name = 'Thực phẩm';
    SELECT id INTO v_fun    FROM categories WHERE user_id IS NULL AND name = 'Giải trí';
    SELECT id INTO v_util   FROM categories WHERE user_id IS NULL AND name = 'Tiện ích';
    SELECT id INTO v_health FROM categories WHERE user_id IS NULL AND name = 'Sức khỏe';

    -- 2. Người dùng (mật khẩu đã băm BCrypt, tương thích BCryptPasswordEncoder của backend)
    INSERT INTO users (name, email, password_hash, created_at, updated_at)
    SELECT 'Nguyễn Văn A', 'demo@budgetbuddy.vn', '$2a$10$cAKDQGr6P999f83GWRWnjOHCnInMvbG67NpWlHyDLFdNRpDCFbvu6', v_now, v_now
    WHERE NOT EXISTS (SELECT 1 FROM users WHERE LOWER(email) = 'demo@budgetbuddy.vn');
    INSERT INTO users (name, email, password_hash, created_at, updated_at)
    SELECT 'Trần Thị B', 'test@budgetbuddy.vn', '$2a$10$XzH.8yjOLIDcfNRk/z0Y1exs9poaF6UGWcfQvYCt.zrv.NZb3tnie', v_now, v_now
    WHERE NOT EXISTS (SELECT 1 FROM users WHERE LOWER(email) = 'test@budgetbuddy.vn');
    INSERT INTO users (name, email, password_hash, created_at, updated_at)
    VALUES ('Lê Thị Lan',   'lan@budgetbuddy.vn',  '$2a$10$cAKDQGr6P999f83GWRWnjOHCnInMvbG67NpWlHyDLFdNRpDCFbvu6', v_now, v_now),
           ('Phạm Quang Minh','minh@budgetbuddy.vn','$2a$10$cAKDQGr6P999f83GWRWnjOHCnInMvbG67NpWlHyDLFdNRpDCFbvu6', v_now, v_now);

    SELECT id INTO v_demo FROM users WHERE LOWER(email) = 'demo@budgetbuddy.vn';
    SELECT id INTO v_test FROM users WHERE LOWER(email) = 'test@budgetbuddy.vn';
    SELECT id INTO v_lan  FROM users WHERE LOWER(email) = 'lan@budgetbuddy.vn';
    SELECT id INTO v_minh FROM users WHERE LOWER(email) = 'minh@budgetbuddy.vn';

    -- 3. Ngân sách tháng này (demo + test)
    FOREACH v_b IN ARRAY ARRAY[v_demo, v_test] LOOP
        INSERT INTO budgets (user_id, month, total_limit, created_at, updated_at)
        VALUES (v_b, v_month, 8000000, v_now, v_now)
        ON CONFLICT (user_id, month) DO NOTHING;
        INSERT INTO budget_category_limits (budget_id, category_id, "limit", created_at, updated_at)
        SELECT b.id, x.cid, x.lim, v_now, v_now
        FROM budgets b,
             (VALUES (v_food, 2500000::bigint), (v_move, 1000000::bigint), (v_shop, 1500000::bigint)) AS x(cid, lim)
        WHERE b.user_id = v_b AND b.month = v_month
        ON CONFLICT (budget_id, category_id) DO NOTHING;
    END LOOP;

    -- 4. Giao dịch cá nhân (demo) — 20 ngày gần đây
    INSERT INTO transactions (user_id, category_id, amount, date, note, input_source, trip_id, created_at, updated_at)
    SELECT v_demo, t.cid, t.amt, v_now - (t.d || ' days')::interval, t.note, t.src, NULL, v_now, v_now
    FROM (VALUES
        (v_food,   45000, 1,  'Cà phê sáng',          'MANUAL'),
        (v_food,   60000, 1,  'Ăn trưa văn phòng',    'MANUAL'),
        (v_move,   85000, 2,  'Xăng xe',              'MANUAL'),
        (v_food,  120000, 2,  'Ăn tối gia đình',      'MANUAL'),
        (v_shop,  350000, 3,  'Mua quần áo',          'MANUAL'),
        (v_groc,  280000, 4,  'Siêu thị',             'MANUAL'),
        (v_fun,   150000, 5,  'Xem phim',             'MANUAL'),
        (v_util,  320000, 6,  'Hóa đơn điện',         'MANUAL'),
        (v_food,   55000, 7,  'Trà sữa',              'AI'),
        (v_move,   40000, 8,  'Grab đi làm',          'AI'),
        (v_health,210000, 10, 'Thuốc cảm',            'MANUAL'),
        (v_food,   95000, 12, 'Bún bò',               'MANUAL'),
        (v_shop,  480000, 14, 'Giày thể thao',        'MANUAL'),
        (v_groc,  310000, 16, 'Chợ cuối tuần',        'MANUAL'),
        (v_fun,   200000, 18, 'Cafe sách với bạn',    'MANUAL')
    ) AS t(cid, amt, d, note, src);

    -- 5. Giao dịch cho tài khoản test
    INSERT INTO transactions (user_id, category_id, amount, date, note, input_source, trip_id, created_at, updated_at)
    SELECT v_test, t.cid, t.amt, v_now - (t.d || ' days')::interval, t.note, 'MANUAL', NULL, v_now, v_now
    FROM (VALUES
        (v_food, 70000, 1, 'Ăn trưa'),
        (v_move, 50000, 3, 'Grab'),
        (v_shop, 250000, 6, 'Mỹ phẩm')
    ) AS t(cid, amt, d, note);

    -- 6. Mục tiêu tiết kiệm (demo)
    INSERT INTO savings_goals (user_id, name, target_amount, current_amount, target_date, category, icon, color, created_at, updated_at)
    VALUES
      (v_demo, 'Du lịch Nhật Bản',  30000000, 12500000, current_date + 240, 'Travel',    'flight',   '#3B82F6', v_now, v_now),
      (v_demo, 'Laptop mới',        25000000,  8000000, current_date + 150, 'Technology','laptop',   '#8B5CF6', v_now, v_now),
      (v_demo, 'Quỹ khẩn cấp',      50000000, 21000000, NULL,               'Emergency', 'shield',   '#10B981', v_now, v_now),
      (v_lan,  'Mua xe máy',        35000000,  5000000, current_date + 300, 'General',   'savings',  '#F59E0B', v_now, v_now);

    -- 7. Chuyến đi nhóm: Đà Lạt (đang diễn ra), chủ chuyến = demo
    INSERT INTO group_budgets (owner_id, total_limit, created_at, updated_at)
    VALUES (v_demo, 12000000, v_now, v_now) RETURNING id INTO v_gb;

    INSERT INTO trips (name, created_by, start_date, end_date, group_budget_id, created_at, updated_at)
    VALUES ('Đà Lạt 3N2Đ', v_demo, current_date - 1, current_date + 2, v_gb, v_now, v_now) RETURNING id INTO v_trip;

    INSERT INTO group_budget_members (group_budget_id, user_id, role, joined_at, left_at, created_at, updated_at)
    VALUES (v_gb, v_demo, 'OWNER',  v_now, NULL, v_now, v_now),
           (v_gb, v_test, 'MEMBER', v_now, NULL, v_now, v_now),
           (v_gb, v_lan,  'MEMBER', v_now, NULL, v_now, v_now),
           (v_gb, v_minh, 'MEMBER', v_now, NULL, v_now, v_now);

    INSERT INTO group_budget_category_limits (group_budget_id, category_id, "limit", created_at, updated_at)
    VALUES (v_gb, v_food, 4000000, v_now, v_now),
           (v_gb, v_move, 3000000, v_now, v_now);

    -- giao dịch gắn chuyến (để ngân sách nhóm có số liệu)
    INSERT INTO transactions (user_id, category_id, amount, date, note, input_source, trip_id, created_at, updated_at)
    VALUES (v_demo, v_move, 1200000, v_now - interval '1 day',  'Xe khách Sài Gòn - Đà Lạt', 'MANUAL', v_trip, v_now, v_now),
           (v_test, v_food,  650000, v_now - interval '20 hours','Ăn tối nhà hàng',          'MANUAL', v_trip, v_now, v_now),
           (v_lan,  v_fun,   400000, v_now - interval '10 hours','Vé tham quan',             'MANUAL', v_trip, v_now, v_now);

    -- 8. Chi tiêu chia tiền của chuyến (người trả / người chia)
    -- 8.1 Khách sạn: demo trả, cả 4 người chia
    INSERT INTO trip_expenses (trip_id, title, amount, category, payer_user_id, created_by, expense_date, created_at, updated_at)
    VALUES (v_trip, 'Khách sạn 2 đêm', 3200000, 'hotel', v_demo, v_demo, v_now - interval '1 day', v_now, v_now) RETURNING id INTO v_exp;
    INSERT INTO trip_expense_splits (expense_id, user_id, created_at, updated_at)
    SELECT v_exp, u, v_now, v_now FROM unnest(ARRAY[v_demo, v_test, v_lan, v_minh]) AS u;

    -- 8.2 Thuê xe: lan trả, cả 4 người chia
    INSERT INTO trip_expenses (trip_id, title, amount, category, payer_user_id, created_by, expense_date, created_at, updated_at)
    VALUES (v_trip, 'Thuê xe máy', 800000, 'transport', v_lan, v_lan, v_now - interval '20 hours', v_now, v_now) RETURNING id INTO v_exp;
    INSERT INTO trip_expense_splits (expense_id, user_id, created_at, updated_at)
    SELECT v_exp, u, v_now, v_now FROM unnest(ARRAY[v_demo, v_test, v_lan, v_minh]) AS u;

    -- 8.3 Ăn tối: test trả, 4 người chia (số lẻ để minh họa chia dư: 650.003 / 4)
    INSERT INTO trip_expenses (trip_id, title, amount, category, payer_user_id, created_by, expense_date, created_at, updated_at)
    VALUES (v_trip, 'Ăn tối lẩu gà lá é', 650003, 'dining', v_test, v_test, v_now - interval '18 hours', v_now, v_now) RETURNING id INTO v_exp;
    INSERT INTO trip_expense_splits (expense_id, user_id, created_at, updated_at)
    SELECT v_exp, u, v_now, v_now FROM unnest(ARRAY[v_demo, v_test, v_lan, v_minh]) AS u;

    -- 8.4 Vé tham quan: minh trả, chỉ 3 người đi (demo, lan, minh)
    INSERT INTO trip_expenses (trip_id, title, amount, category, payer_user_id, created_by, expense_date, created_at, updated_at)
    VALUES (v_trip, 'Vé tham quan Langbiang', 450000, 'activity', v_minh, v_minh, v_now - interval '10 hours', v_now, v_now) RETURNING id INTO v_exp;
    INSERT INTO trip_expense_splits (expense_id, user_id, created_at, updated_at)
    SELECT v_exp, u, v_now, v_now FROM unnest(ARRAY[v_demo, v_lan, v_minh]) AS u;

    -- 8.5 Cafe: demo trả, 2 người chia (demo, test)
    INSERT INTO trip_expenses (trip_id, title, amount, category, payer_user_id, created_by, expense_date, created_at, updated_at)
    VALUES (v_trip, 'Cafe view đồi', 180000, 'dining', v_demo, v_demo, v_now - interval '4 hours', v_now, v_now) RETURNING id INTO v_exp;
    INSERT INTO trip_expense_splits (expense_id, user_id, created_at, updated_at)
    SELECT v_exp, u, v_now, v_now FROM unnest(ARRAY[v_demo, v_test]) AS u;

    RAISE NOTICE 'Đã nạp dữ liệu demo: 4 tài khoản, giao dịch, ngân sách, mục tiêu tiết kiệm, chuyến đi Đà Lạt (trip_id=%).', v_trip;
END
$seed$;
