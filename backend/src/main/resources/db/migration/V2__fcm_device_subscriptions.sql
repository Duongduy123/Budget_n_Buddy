-- ============================================================================
-- Budget&Buddy Branch B — Flyway Migration V2
-- Description: Migrate push_subscriptions from custom Web Push to FCM device tokens
-- ============================================================================

-- 1. Drop obsolete Web Push RFC 8291 cryptographic key columns
ALTER TABLE push_subscriptions
    DROP COLUMN p256dh,
    DROP COLUMN auth_key;

-- 2. Rename endpoint column to fcm_token and update unique constraint
ALTER TABLE push_subscriptions
    RENAME COLUMN endpoint TO fcm_token;

ALTER TABLE push_subscriptions
    RENAME CONSTRAINT uq_push_subscriptions_endpoint TO uq_push_subscriptions_fcm_token;

-- 3. Add device_type column for multi-platform support (WEB, ANDROID, IOS)
ALTER TABLE push_subscriptions
    ADD COLUMN device_type VARCHAR(32) NOT NULL DEFAULT 'WEB';

ALTER TABLE push_subscriptions
    ADD CONSTRAINT chk_push_subscriptions_device_type CHECK (device_type IN ('WEB', 'ANDROID', 'IOS'));

-- 4. Create index on (user_id, device_type)
CREATE INDEX idx_push_subscriptions_user_device ON push_subscriptions (user_id, device_type);
