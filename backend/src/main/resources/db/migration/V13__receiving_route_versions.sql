ALTER TABLE users ADD COLUMN receiving_route_version BIGINT NOT NULL DEFAULT 0;
ALTER TABLE event_expense_splits ADD COLUMN receiving_route_version BIGINT NOT NULL DEFAULT 0;
CREATE FUNCTION bump_receiving_route_version() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' OR TG_OP = 'DELETE' THEN
        UPDATE users SET receiving_route_version=receiving_route_version+1 WHERE id=COALESCE(NEW.user_id,OLD.user_id);
    ELSIF NEW.is_default IS DISTINCT FROM OLD.is_default OR NEW.archived_at IS DISTINCT FROM OLD.archived_at
        OR NEW.name IS DISTINCT FROM OLD.name OR NEW.currency IS DISTINCT FROM OLD.currency THEN
        UPDATE users SET receiving_route_version=receiving_route_version+1 WHERE id=NEW.user_id;
    END IF;
    RETURN COALESCE(NEW,OLD);
END $$;
CREATE TRIGGER trg_wallet_receiving_route AFTER INSERT OR UPDATE OR DELETE ON wallets
FOR EACH ROW EXECUTE FUNCTION bump_receiving_route_version();
