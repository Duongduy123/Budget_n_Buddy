-- M1 only: fail before changing inconsistent ownership/history.
DO $$ BEGIN
 IF EXISTS (SELECT 1 FROM group_budgets g LEFT JOIN users u ON u.id=g.owner_id
 WHERE u.id IS NULL OR (g.archived_at IS NULL AND u.deleted_at IS NOT NULL) OR NOT EXISTS (SELECT 1 FROM group_budget_members m
 WHERE m.group_budget_id=g.id AND m.user_id=g.owner_id AND m.role='OWNER'
 AND (g.archived_at IS NOT NULL OR m.left_at IS NULL)))
 OR EXISTS (SELECT 1 FROM trips t JOIN group_budgets g ON g.id=t.group_budget_id WHERE t.created_by<>g.owner_id)
 THEN RAISE EXCEPTION 'Group ownership preflight failed; manual review required'; END IF;
END $$;
ALTER TABLE group_budgets ADD COLUMN name VARCHAR(255), ADD COLUMN tag VARCHAR(32);
UPDATE group_budgets g SET name=COALESCE((SELECT t.name FROM trips t WHERE t.group_budget_id=g.id),'Group #' || g.id), tag='OTHER';
ALTER TABLE group_budgets ALTER COLUMN name SET NOT NULL, ALTER COLUMN tag SET NOT NULL,
 ADD CONSTRAINT ck_group_name CHECK (name=btrim(name) AND length(name)>0),
 ADD CONSTRAINT ck_group_tag CHECK (tag IN ('FAMILY','FRIENDS','WORK','TRAVEL','CELEBRATION','OTHER'));
