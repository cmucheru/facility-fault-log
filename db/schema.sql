CREATE TABLE IF NOT EXISTS faults (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    facility    TEXT        NOT NULL,
    equipment   TEXT        NOT NULL,
    description TEXT        NOT NULL,
    severity    TEXT        NOT NULL CHECK (severity IN ('low', 'medium', 'high')),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    resolved_at TIMESTAMPTZ
);
