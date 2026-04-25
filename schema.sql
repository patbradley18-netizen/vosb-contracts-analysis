-- ============================================================
-- VOSB Federal Contracts Analysis
-- Schema: Veteran-Owned Small Business Contract Awards
-- Source: USASpending.gov (FY2022-2024)
-- Author: Patrick Neil Bradley
-- ============================================================

-- Core awards table
-- Loaded from USASpending.gov API via load_data.py
CREATE TABLE IF NOT EXISTS awards (
    award_id            TEXT,
    action_date         TEXT,
    fiscal_year         INTEGER,
    awarding_agency     TEXT,
    awarding_sub_agency TEXT,
    recipient_name      TEXT,
    recipient_state     TEXT,
    naics_code          TEXT,
    naics_description   TEXT,
    award_amount        REAL,
    is_small_business   INTEGER,  -- 1 = yes, 0 = no
    is_veteran_owned    INTEGER,  -- 1 = yes, 0 = no (VOSB or SDVOSB)
    is_sdvosb           INTEGER,  -- 1 = service-disabled veteran-owned
    set_aside_type      TEXT      -- raw set-aside code from USASpending
);

-- Agency reference lookup
-- Used for clean agency names and department grouping in joins
CREATE TABLE IF NOT EXISTS agencies (
    agency_code   TEXT PRIMARY KEY,
    agency_name   TEXT NOT NULL,
    department    TEXT
);

-- NAICS sector lookup
-- Maps 6-digit NAICS to 2-digit sector name for sector-level rollups
CREATE TABLE IF NOT EXISTS naics_sectors (
    naics_2digit  TEXT PRIMARY KEY,
    sector_name   TEXT NOT NULL
);

-- Indexes for query performance
CREATE INDEX IF NOT EXISTS idx_awards_fy          ON awards(fiscal_year);
CREATE INDEX IF NOT EXISTS idx_awards_agency       ON awards(awarding_agency);
CREATE INDEX IF NOT EXISTS idx_awards_state        ON awards(recipient_state);
CREATE INDEX IF NOT EXISTS idx_awards_veteran      ON awards(is_veteran_owned);
CREATE INDEX IF NOT EXISTS idx_awards_naics        ON awards(naics_code);
