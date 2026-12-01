-- V19: repair system category names that V8 stored with literal '?' instead of Vietnamese letters.
-- Forward-only data repair. V1/V8 are immutable. Only system categories (user_id IS NULL) whose name is
-- EXACTLY one of the ten known corrupted literals are renamed; IDs and every foreign key are preserved.
-- User-created categories are never touched. If a system category with the correct name already exists
-- (collision with uq_categories_user_name) the corrupted row is left untouched and reported via NOTICE
-- so the owner can decide on a bounded manual merge; nothing is merged or deleted here.
-- Correct names are written as Unicode escapes so the migration is independent of file encoding.
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT c.id, m.corrupted, m.fixed
        FROM categories c
        JOIN (VALUES
            ('?n u?ng', U&'\0102n u\1ED1ng'),  -- Ăn uống
            ('Di chuy?n', U&'Di chuy\1EC3n'),  -- Di chuyển
            ('Mua s?m', U&'Mua s\1EAFm'),  -- Mua sắm
            ('Th?c ph?m', U&'Th\1EF1c ph\1EA9m'),  -- Thực phẩm
            ('Gi?i tr?', U&'Gi\1EA3i tr\00ED'),  -- Giải trí
            ('Ti?n ?ch', U&'Ti\1EC7n \00EDch'),  -- Tiện ích
            ('Gi?o d?c', U&'Gi\00E1o d\1EE5c'),  -- Giáo dục
            ('S?c kh?e', U&'S\1EE9c kh\1ECFe'),  -- Sức khỏe
            ('Nh? ?', U&'Nh\00E0 \1EDF'),  -- Nhà ở
            ('Kh?c', U&'Kh\00E1c')  -- Khác
        ) AS m(corrupted, fixed) ON c.name = m.corrupted
        WHERE c.user_id IS NULL
        ORDER BY c.id
    LOOP
        IF EXISTS (SELECT 1 FROM categories x WHERE x.user_id IS NULL AND x.name = r.fixed) THEN
            RAISE NOTICE 'V19: category id % keeps corrupted name % because a system category named % already exists', r.id, r.corrupted, r.fixed;
        ELSE
            UPDATE categories SET name = r.fixed WHERE id = r.id AND user_id IS NULL;
        END IF;
    END LOOP;
END $$;
