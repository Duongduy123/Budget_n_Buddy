-- Avatar asset identity (MVP-PRODUCT-HARDENING, Phase 4).
-- users.avatar_url (V7) keeps the delivery URL. The Cloudinary public id is stored separately so the
-- server can replace/delete exactly the asset it created for this user, and nothing else.
-- Server-generated ids always look like budgetbuddy/avatars/user-<userId>-<random>; legacy rows keep
-- avatar_public_id NULL (their avatar_url is never used to delete a remote asset).
ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar_public_id VARCHAR(255) NULL;

ALTER TABLE users ADD CONSTRAINT chk_users_avatar_public_id_namespace
    CHECK (avatar_public_id IS NULL OR avatar_public_id LIKE 'budgetbuddy/avatars/user-%');

-- One asset belongs to at most one user.
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_avatar_public_id ON users (avatar_public_id)
    WHERE avatar_public_id IS NOT NULL;
