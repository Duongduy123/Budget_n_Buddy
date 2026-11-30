-- M2: includes physically deleted rows. No split/proposal rewrite.
DO $$ BEGIN
 IF EXISTS (SELECT 1 FROM transactions x LEFT JOIN trips t ON t.id=x.trip_id LEFT JOIN group_budgets g ON g.id=t.group_budget_id WHERE x.trip_id IS NOT NULL AND (t.id IS NULL OR g.id IS NULL))
 THEN RAISE EXCEPTION 'Transaction scope preflight failed; manual review required'; END IF;
END $$;
ALTER TABLE transactions ADD COLUMN group_budget_id INTEGER;
UPDATE transactions x SET group_budget_id=t.group_budget_id FROM trips t WHERE t.id=x.trip_id;
ALTER TABLE trips ADD CONSTRAINT uq_trip_group_pair UNIQUE(id,group_budget_id);
ALTER TABLE transactions ADD CONSTRAINT fk_transaction_group FOREIGN KEY(group_budget_id) REFERENCES group_budgets(id) ON DELETE NO ACTION,
 ADD CONSTRAINT ck_transaction_trip_group_present CHECK(trip_id IS NULL OR group_budget_id IS NOT NULL),
 ADD CONSTRAINT fk_transaction_trip_group FOREIGN KEY(trip_id,group_budget_id) REFERENCES trips(id,group_budget_id) ON DELETE NO ACTION;
CREATE INDEX idx_transactions_group_date_id ON transactions(group_budget_id,date,id) WHERE deleted_at IS NULL;
-- A nullable composite FK alone cannot reject missing Event mirrors.
CREATE FUNCTION check_transaction_event_mirror() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE expected_trip INTEGER;
BEGIN
 SELECT id INTO expected_trip FROM trips WHERE group_budget_id=NEW.group_budget_id;
 IF expected_trip IS NOT NULL AND NEW.trip_id IS DISTINCT FROM expected_trip THEN
  RAISE EXCEPTION 'Event transaction requires consistent Trip mirror' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER trg_transaction_event_mirror BEFORE INSERT OR UPDATE OF trip_id,group_budget_id ON transactions FOR EACH ROW EXECUTE FUNCTION check_transaction_event_mirror();
