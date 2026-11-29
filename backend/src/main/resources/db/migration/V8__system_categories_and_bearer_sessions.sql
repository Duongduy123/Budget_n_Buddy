-- Reference categories are shared data, never personal financial fixtures.
INSERT INTO categories (name, is_active, created_at, updated_at)
SELECT defaults.name, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
FROM (VALUES ('?n u?ng'), ('Di chuy?n'), ('Mua s?m'), ('Th?c ph?m'), ('Gi?i tr?'),
             ('Ti?n ?ch'), ('Gi?o d?c'), ('S?c kh?e'), ('Nh? ?'), ('Kh?c')) AS defaults(name)
WHERE NOT EXISTS (SELECT 1 FROM categories c WHERE c.user_id IS NULL AND c.name = defaults.name);

-- Only a SHA-256 digest is persisted. Raw bearer credentials are returned once at login.
CREATE TABLE auth_bearer_tokens (
    token_hash CHAR(64) PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    expires_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX idx_auth_bearer_tokens_user ON auth_bearer_tokens(user_id);
CREATE INDEX idx_auth_bearer_tokens_expiry ON auth_bearer_tokens(expires_at);
