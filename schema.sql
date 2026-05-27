-- ============================================================
-- Safety KPI Pipeline — Database Schema
-- PostgreSQL / Supabase
-- ============================================================
-- Grain: 1 row = 1 safety report
-- All analytical logic lives in Power BI (DAX) or SQL views.
-- No business logic in the pipeline layer.
-- ============================================================


-- ------------------------------------------------------------
-- TABLE: reports
-- Core consumption dataset. Populated via upsert on every run.
-- Primary source for Power BI dashboard.
-- ------------------------------------------------------------
CREATE TABLE reports (
    report_id               TEXT            PRIMARY KEY,
    report_name             TEXT,
    report_date             DATE            NOT NULL,   -- sovereign date for all time-based KPIs
    sta_name                TEXT,                       -- Pendiente / En proceso / Realizado
    priority_name           TEXT,
    area_involved_name      TEXT,
    country_name            TEXT,
    is_quick_action         BOOLEAN,
    person_id               INTEGER,
    person_name             TEXT,
    created_at              TIMESTAMPTZ     DEFAULT NOW()
);

-- Indexes for common dashboard filter patterns
CREATE INDEX idx_reports_report_date       ON reports (report_date);
CREATE INDEX idx_reports_sta_name          ON reports (sta_name);
CREATE INDEX idx_reports_priority_name     ON reports (priority_name);
CREATE INDEX idx_reports_area_involved     ON reports (area_involved_name);


-- ------------------------------------------------------------
-- TABLE: status_events
-- Incremental event log. One row per detected state change.
-- Built from snapshot diffs — source system does not expose history.
--
-- event_type values:
--   CREATED       — first observation of the report
--   STATUS_CHANGE — state transition detected between snapshots
--
-- NOTE: Reports already in 'Realizado' at first snapshot receive
-- event_type = 'CREATED', not 'STATUS_CHANGE'. Their lead time
-- is unreliable and must be excluded from KPI calculations.
-- ------------------------------------------------------------
CREATE TABLE status_events (
    id              BIGINT          PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
    report_id       TEXT            NOT NULL REFERENCES reports (report_id),
    event_type      TEXT            NOT NULL,   -- CREATED | STATUS_CHANGE
    sta_name        TEXT            NOT NULL,
    observed_date   DATE            NOT NULL,   -- date the pipeline detected the change
    snapshot_name   TEXT,                       -- source snapshot filename for traceability
    created_at      TIMESTAMPTZ     DEFAULT NOW()
);

CREATE INDEX idx_status_events_report_id     ON status_events (report_id);
CREATE INDEX idx_status_events_observed_date ON status_events (observed_date);
CREATE INDEX idx_status_events_event_type    ON status_events (event_type);


-- ------------------------------------------------------------
-- VIEW: v_lead_time
-- Lead time per report: report_date → first STATUS_CHANGE to 'Realizado'.
--
-- Design decisions:
--   - Uses MIN(observed_date) to handle rare duplicate events
--   - Filters event_type = 'STATUS_CHANGE' to exclude reports whose
--     closure was never directly observed (pre-pipeline history)
--   - Result is in calendar days (integer)
--   - Required KPI under the organization's quality management system
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW v_lead_time AS
SELECT
    r.report_id,
    r.report_name,
    r.report_date,
    r.priority_name,
    r.area_involved_name,
    r.country_name,
    MIN(e.observed_date)                        AS closed_date,
    (MIN(e.observed_date) - r.report_date)      AS lead_time_days
FROM reports r
JOIN status_events e
    ON  e.report_id   = r.report_id
    AND e.sta_name    = 'Realizado'
    AND e.event_type  = 'STATUS_CHANGE'
GROUP BY
    r.report_id,
    r.report_name,
    r.report_date,
    r.priority_name,
    r.area_involved_name,
    r.country_name;
