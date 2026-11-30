-- M3: maintenance-only additive migration. Never repair financial history.
DO $$ DECLARE bad text; BEGIN
 SELECT string_agg('split:'||s.id, ',') INTO bad FROM event_expense_splits s LEFT JOIN trips t ON t.id=s.trip_id WHERE t.id IS NULL;
 IF bad IS NOT NULL THEN RAISE EXCEPTION 'Unmappable historical scope: %',bad; END IF;
 SELECT string_agg('proposal:'||p.id, ',') INTO bad FROM debt_offset_proposals p LEFT JOIN trips t ON t.id=p.trip_id WHERE t.id IS NULL;
 IF bad IS NOT NULL THEN RAISE EXCEPTION 'Unmappable historical scope: %',bad; END IF;
 SELECT string_agg('split:'||s.id, ',') INTO bad FROM event_expense_splits s JOIN trips st ON st.id=s.trip_id JOIN transactions x ON x.id=s.transaction_id
 WHERE s.retired_at IS NULL AND (x.deleted_at IS NOT NULL OR st.group_budget_id IS DISTINCT FROM x.group_budget_id);
 IF bad IS NOT NULL THEN RAISE EXCEPTION 'Active allocation scope mismatch: %',bad; END IF;
 SELECT string_agg('allocation:'||a.proposal_id||'/'||a.debt_split_id, ',') INTO bad FROM debt_offset_allocations a JOIN debt_offset_proposals p ON p.id=a.proposal_id JOIN trips pt ON pt.id=p.trip_id JOIN event_expense_splits s ON s.id=a.debt_split_id JOIN trips st ON st.id=s.trip_id WHERE pt.group_budget_id<>st.group_budget_id;
 IF bad IS NOT NULL THEN RAISE EXCEPTION 'Proposal provenance mismatch: %',bad; END IF;
 IF EXISTS(SELECT 1 FROM event_debt_balances WHERE remaining_amount<0 OR payment_count>3) THEN RAISE EXCEPTION 'Invalid historical debt equation/count'; END IF;
END $$;
ALTER TABLE event_expense_splits ADD COLUMN group_budget_id INTEGER;
ALTER TABLE debt_offset_proposals ADD COLUMN group_budget_id INTEGER;
-- Approved M3-only exception: preserve historical updated_at during normalization.
-- V17 has this named audit trigger on splits; proposals have no audit trigger.
-- Never suspend FK or financial integrity triggers.
ALTER TABLE event_expense_splits DISABLE TRIGGER trg_event_expense_splits_audit;
UPDATE event_expense_splits s SET group_budget_id=t.group_budget_id FROM trips t WHERE t.id=s.trip_id;
UPDATE debt_offset_proposals p SET group_budget_id=t.group_budget_id FROM trips t WHERE t.id=p.trip_id;
ALTER TABLE event_expense_splits ENABLE TRIGGER trg_event_expense_splits_audit;
ALTER TABLE event_expense_splits ALTER COLUMN group_budget_id SET NOT NULL, ALTER COLUMN trip_id DROP NOT NULL,
 ADD CONSTRAINT fk_split_group FOREIGN KEY(group_budget_id) REFERENCES group_budgets(id) ON DELETE NO ACTION,
 ADD CONSTRAINT fk_split_trip_group FOREIGN KEY(trip_id,group_budget_id) REFERENCES trips(id,group_budget_id) ON DELETE NO ACTION;
ALTER TABLE debt_offset_proposals ALTER COLUMN group_budget_id SET NOT NULL, ALTER COLUMN trip_id DROP NOT NULL,
 ADD CONSTRAINT fk_proposal_group FOREIGN KEY(group_budget_id) REFERENCES group_budgets(id) ON DELETE NO ACTION,
 ADD CONSTRAINT fk_proposal_trip_group FOREIGN KEY(trip_id,group_budget_id) REFERENCES trips(id,group_budget_id) ON DELETE NO ACTION;
CREATE INDEX idx_split_group_user_active ON event_expense_splits(group_budget_id,user_id,id) WHERE retired_at IS NULL;
CREATE INDEX idx_proposal_group ON debt_offset_proposals(group_budget_id,id);
CREATE FUNCTION check_group_allocation_scope() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE expense INTEGER; split INTEGER; proposal INTEGER;
BEGIN
 IF TG_TABLE_NAME='transactions' THEN expense=COALESCE(NEW.id,OLD.id);
 ELSIF TG_TABLE_NAME='event_expense_splits' THEN expense=COALESCE(NEW.transaction_id,OLD.transaction_id);split=COALESCE(NEW.id,OLD.id);
 ELSIF TG_TABLE_NAME='debt_offset_proposals' THEN proposal=COALESCE(NEW.id,OLD.id);
 ELSE proposal=COALESCE(NEW.proposal_id,OLD.proposal_id);split=COALESCE(NEW.debt_split_id,OLD.debt_split_id); END IF;
 IF expense IS NOT NULL AND EXISTS(SELECT 1 FROM event_expense_splits s JOIN transactions t ON t.id=s.transaction_id WHERE s.transaction_id=expense AND s.retired_at IS NULL AND (t.deleted_at IS NOT NULL OR t.group_budget_id IS DISTINCT FROM s.group_budget_id)) THEN
  RAISE EXCEPTION 'Active allocation scope mismatch for expense %',expense USING ERRCODE='23514';
 END IF;
 IF EXISTS(SELECT 1 FROM debt_offset_allocations a JOIN event_expense_splits s ON s.id=a.debt_split_id JOIN debt_offset_proposals p ON p.id=a.proposal_id WHERE (a.proposal_id=proposal OR a.debt_split_id=split) AND s.group_budget_id<>p.group_budget_id) THEN
  RAISE EXCEPTION 'Proposal allocation scope mismatch' USING ERRCODE='23514';
 END IF;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER trg_split_scope AFTER INSERT OR UPDATE OR DELETE ON event_expense_splits DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_group_allocation_scope();
CREATE CONSTRAINT TRIGGER trg_expense_scope AFTER UPDATE OR DELETE ON transactions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_group_allocation_scope();
CREATE CONSTRAINT TRIGGER trg_proposal_scope AFTER INSERT OR UPDATE OR DELETE ON debt_offset_proposals DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_group_allocation_scope();
CREATE CONSTRAINT TRIGGER trg_offset_scope AFTER INSERT OR UPDATE OR DELETE ON debt_offset_allocations DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_group_allocation_scope();
CREATE FUNCTION immutable_financial_provenance() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_TABLE_NAME='event_expense_splits' THEN
  IF NEW.transaction_id IS DISTINCT FROM OLD.transaction_id THEN RAISE EXCEPTION 'Split transaction provenance is immutable' USING ERRCODE='23514'; END IF;
 END IF;
 IF NEW.group_budget_id IS DISTINCT FROM OLD.group_budget_id OR NEW.trip_id IS DISTINCT FROM OLD.trip_id THEN RAISE EXCEPTION 'Financial provenance is immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER trg_split_provenance BEFORE UPDATE ON event_expense_splits FOR EACH ROW EXECUTE FUNCTION immutable_financial_provenance();
CREATE TRIGGER trg_proposal_provenance BEFORE UPDATE ON debt_offset_proposals FOR EACH ROW EXECUTE FUNCTION immutable_financial_provenance();
CREATE VIEW group_debt_balances AS
WITH payments AS (
    SELECT debt_split_id, sum(amount) AS paid_amount, count(*) AS payment_count
    FROM member_payments WHERE debt_split_id IS NOT NULL GROUP BY debt_split_id
), offsets AS (
    SELECT a.debt_split_id, sum(a.amount) AS offset_amount
    FROM debt_offset_allocations a JOIN debt_offset_proposals p ON p.id = a.proposal_id
    WHERE p.status = 'APPLIED' GROUP BY a.debt_split_id
)
SELECT s.group_budget_id, s.id AS debt_id, s.transaction_id, s.trip_id, s.user_id AS debtor_user_id,
    coalesce(t.paid_by_user_id, t.user_id) AS creditor_user_id,
    s.share_amount AS original_amount,
    coalesce(p.paid_amount, 0) AS paid_amount,
    coalesce(o.offset_amount, 0) AS offset_amount,
    CASE WHEN s.legacy_settled THEN s.share_amount ELSE 0 END AS legacy_settled_amount,
    s.share_amount - coalesce(p.paid_amount, 0) - coalesce(o.offset_amount, 0)
        - CASE WHEN s.legacy_settled THEN s.share_amount ELSE 0 END AS remaining_amount,
    coalesce(p.payment_count, 0) AS payment_count,
    s.receiving_wallet_id, s.settlement_version, s.created_at
FROM event_expense_splits s
JOIN transactions t ON t.id = s.transaction_id AND t.group_budget_id = s.group_budget_id
LEFT JOIN payments p ON p.debt_split_id = s.id
LEFT JOIN offsets o ON o.debt_split_id = s.id
WHERE t.deleted_at IS NULL AND s.retired_at IS NULL AND s.share_amount > 0
    AND s.user_id <> coalesce(t.paid_by_user_id, t.user_id);

CREATE OR REPLACE VIEW event_debt_balances AS SELECT d.debt_id,d.transaction_id,e.id AS trip_id,d.debtor_user_id,d.creditor_user_id,d.original_amount,d.paid_amount,d.offset_amount,d.legacy_settled_amount,d.remaining_amount,d.payment_count,d.receiving_wallet_id,d.settlement_version,d.created_at FROM group_debt_balances d JOIN trips e ON e.group_budget_id=d.group_budget_id;

CREATE OR REPLACE VIEW financial_data_review AS
SELECT 'BUDGET_MONTH'::text AS issue,id AS resource_id,user_id FROM budgets WHERE EXTRACT(YEAR FROM month)<2000
UNION ALL SELECT 'LEGACY_EXPENSE_WITHOUT_WALLET',id,user_id FROM transactions WHERE wallet_id IS NULL AND deleted_at IS NULL
UNION ALL SELECT 'LEGACY_EVENT_WITHOUT_ALLOCATION',t.id,t.user_id FROM transactions t WHERE t.deleted_at IS NULL AND t.group_budget_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM event_expense_splits s WHERE s.transaction_id=t.id AND s.retired_at IS NULL)
UNION ALL SELECT 'UNVERIFIED_PROVIDER_LINK',id,user_id FROM wallets WHERE is_linked=true AND archived_at IS NULL;
