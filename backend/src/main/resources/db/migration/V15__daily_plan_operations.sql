-- Never discard duplicate historical plans to satisfy the new invariant.
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM daily_plans GROUP BY user_id,plan_date HAVING count(*) > 1) THEN
    RAISE EXCEPTION 'Duplicate daily plans exist; inspect user_id, plan_date groups before migration';
  END IF;
END $$;
ALTER TABLE daily_plans ADD COLUMN version BIGINT NOT NULL DEFAULT 0;
ALTER TABLE daily_plans ADD CONSTRAINT uq_daily_plan_user_date UNIQUE (user_id,plan_date);
DROP INDEX idx_daily_plans_user_date;
CREATE TABLE daily_plan_requests (
  user_id INTEGER NOT NULL REFERENCES users(id),
  request_key VARCHAR(100) NOT NULL,
  fingerprint VARCHAR(64) NOT NULL,
  plan_id INTEGER NOT NULL REFERENCES daily_plans(id),
  result_version BIGINT NOT NULL,
  mode VARCHAR(10) NOT NULL CHECK (mode IN ('CREATE','APPEND','REPLACE')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
  PRIMARY KEY(user_id,request_key)
);
