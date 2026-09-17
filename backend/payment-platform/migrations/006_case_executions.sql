-- One durable execution reservation per refund/reversal case. This is an
-- internal control record, not evidence of an external provider settlement.
CREATE TABLE case_executions (
  id UUID PRIMARY KEY,
  case_id UUID NOT NULL UNIQUE REFERENCES consumer_cases(id),
  executor_reference TEXT,
  status TEXT NOT NULL CHECK (status IN ('EXECUTION_PENDING','COMPLETED','FAILED')),
  requested_by TEXT NOT NULL,
  result JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  completed_at TIMESTAMPTZ
);
