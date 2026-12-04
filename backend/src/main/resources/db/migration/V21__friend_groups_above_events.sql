-- V21: Friend groups that sit above events (trips).
--
-- A friend group is a persistent set of people (owner + members) that holds many events.
-- Each event KEEPS its own independent GroupBudget (V16-V20 contract: financial scope is unchanged);
-- the friend group only gathers people and events. "friend_groups" is used instead of "groups"
-- because GROUPS is a reserved word in PostgreSQL.

CREATE TABLE friend_groups (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    created_by INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT chk_friend_groups_name_nonempty CHECK (TRIM(name) <> '')
);

CREATE INDEX idx_friend_groups_creator ON friend_groups (created_by);

CREATE TRIGGER trg_friend_groups_audit
BEFORE INSERT OR UPDATE ON friend_groups
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

CREATE TABLE friend_group_members (
    friend_group_id INTEGER NOT NULL REFERENCES friend_groups(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role VARCHAR(32) NOT NULL,
    joined_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    left_at TIMESTAMP(6) WITHOUT TIME ZONE NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    CONSTRAINT pk_friend_group_members PRIMARY KEY (friend_group_id, user_id),
    CONSTRAINT chk_fgm_role CHECK (role IN ('OWNER', 'MEMBER'))
);

-- Invariant: at most one OWNER per friend group
CREATE UNIQUE INDEX uq_fgm_single_owner ON friend_group_members (friend_group_id) WHERE (role = 'OWNER');
CREATE INDEX idx_fgm_user_active ON friend_group_members (user_id) WHERE (left_at IS NULL);

CREATE TRIGGER trg_friend_group_members_audit
BEFORE INSERT OR UPDATE ON friend_group_members
FOR EACH ROW EXECUTE FUNCTION set_audit_timestamps();

-- An event may belong to a friend group. Nullable so existing and standalone events keep working.
-- Deleting a friend group detaches its events instead of deleting financial data.
ALTER TABLE trips ADD COLUMN friend_group_id INTEGER NULL REFERENCES friend_groups(id) ON DELETE SET NULL;
CREATE INDEX idx_trips_friend_group ON trips (friend_group_id) WHERE (friend_group_id IS NOT NULL);

-- Backfill: every existing event gets its own friend group with the same people and roles.
-- Nothing is lost: owners stay owners, members who left stay left.
ALTER TABLE friend_groups ADD COLUMN migrated_from_trip_id INTEGER;

INSERT INTO friend_groups (name, created_by, migrated_from_trip_id)
SELECT t.name, t.created_by, t.id FROM trips t;

UPDATE trips t
SET friend_group_id = g.id
FROM friend_groups g
WHERE g.migrated_from_trip_id = t.id;

INSERT INTO friend_group_members (friend_group_id, user_id, role, joined_at, left_at)
SELECT g.id, m.user_id, m.role, m.joined_at, m.left_at
FROM friend_groups g
JOIN trips t ON t.id = g.migrated_from_trip_id
JOIN group_budget_members m ON m.group_budget_id = t.group_budget_id;

ALTER TABLE friend_groups DROP COLUMN migrated_from_trip_id;
