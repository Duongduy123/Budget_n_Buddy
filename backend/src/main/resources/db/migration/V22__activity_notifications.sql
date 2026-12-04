-- V22: Activity notifications (added to a group/event, a group budget or event was created, ...).
--
-- V10 allowed two notification sources only: budget alerts (alert_state_id + breach_episode)
-- and financial events (payment_id or offset_proposal_id, with financial_event_key).
-- Activity notifications have none of those ids; they carry a unique key starting with
-- 'activity:' (the existing UNIQUE (user_id, financial_event_key) keeps them de-duplicated).
-- The two existing sources keep exactly their V10 rules.

ALTER TABLE notifications DROP CONSTRAINT chk_notification_source;

ALTER TABLE notifications ADD CONSTRAINT chk_notification_source CHECK (
    (alert_state_id IS NOT NULL AND breach_episode IS NOT NULL
        AND payment_id IS NULL AND offset_proposal_id IS NULL AND financial_event_key IS NULL)
    OR (alert_state_id IS NULL AND breach_episode IS NULL AND financial_event_key IS NOT NULL
        AND ((payment_id IS NOT NULL AND offset_proposal_id IS NULL)
            OR (payment_id IS NULL AND offset_proposal_id IS NOT NULL)))
    OR (alert_state_id IS NULL AND breach_episode IS NULL
        AND payment_id IS NULL AND offset_proposal_id IS NULL
        AND financial_event_key LIKE 'activity:%')
);
