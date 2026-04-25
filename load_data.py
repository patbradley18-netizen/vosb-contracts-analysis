"""
load_data.py
============
Downloads veteran-owned small business contract award data from
USASpending.gov and loads it into a local SQLite database.

Data source: USASpending.gov Award Search API (v2)
  https://api.usaspending.gov/api/v2/search/spending_by_award/

Usage:
  pip install requests
  python load_data.py

Output:
  vosb_contracts.db  (SQLite, ready for SQL queries)

Author: Patrick Neil Bradley
"""

import sqlite3
import requests
import time
import json

# ── Configuration ────────────────────────────────────────────
DB_PATH        = "vosb_contracts.db"
API_BASE       = "https://api.usaspending.gov/api/v2"
FISCAL_YEARS   = [2022, 2023, 2024]
PAGE_LIMIT     = 100        # max records per API page
MAX_PAGES      = 50         # safety cap (~5,000 records per run)
SLEEP_SECONDS  = 0.5        # polite delay between API calls

# USASpending set-aside codes for veteran-owned firms
VOSB_SET_ASIDE_CODES  = ["VOSBC"]       # Veteran-Owned Small Business
SDVOSB_SET_ASIDE_CODES = ["SDVOSBC"]    # Service-Disabled Veteran-Owned SB

# ── Schema ───────────────────────────────────────────────────
SCHEMA_SQL = """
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
    is_small_business   INTEGER,
    is_veteran_owned    INTEGER,
    is_sdvosb           INTEGER,
    set_aside_type      TEXT
);

CREATE TABLE IF NOT EXISTS agencies (
    agency_code   TEXT PRIMARY KEY,
    agency_name   TEXT NOT NULL,
    department    TEXT
);

CREATE TABLE IF NOT EXISTS naics_sectors (
    naics_2digit  TEXT PRIMARY KEY,
    sector_name   TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_awards_fy      ON awards(fiscal_year);
CREATE INDEX IF NOT EXISTS idx_awards_agency  ON awards(awarding_agency);
CREATE INDEX IF NOT EXISTS idx_awards_state   ON awards(recipient_state);
CREATE INDEX IF NOT EXISTS idx_awards_veteran ON awards(is_veteran_owned);
CREATE INDEX IF NOT EXISTS idx_awards_naics   ON awards(naics_code);
"""

# 2-digit NAICS sector reference
NAICS_SECTORS = [
    ("11", "Agriculture, Forestry, Fishing"),
    ("21", "Mining, Quarrying, Oil & Gas"),
    ("22", "Utilities"),
    ("23", "Construction"),
    ("31", "Manufacturing"),
    ("32", "Manufacturing"),
    ("33", "Manufacturing"),
    ("42", "Wholesale Trade"),
    ("44", "Retail Trade"),
    ("45", "Retail Trade"),
    ("48", "Transportation & Warehousing"),
    ("49", "Transportation & Warehousing"),
    ("51", "Information"),
    ("52", "Finance & Insurance"),
    ("53", "Real Estate"),
    ("54", "Professional, Scientific & Technical Services"),
    ("55", "Management of Companies"),
    ("56", "Administrative & Support Services"),
    ("61", "Educational Services"),
    ("62", "Health Care & Social Assistance"),
    ("71", "Arts, Entertainment & Recreation"),
    ("72", "Accommodation & Food Services"),
    ("81", "Other Services"),
    ("92", "Public Administration"),
]


# ── API helpers ──────────────────────────────────────────────
def build_payload(fiscal_year: int, set_aside_codes: list, page: int) -> dict:
    """Build the USASpending spending_by_award request body."""
    return {
        "filters": {
            "time_period": [
                {
                    "start_date": f"{fiscal_year - 1}-10-01",
                    "end_date":   f"{fiscal_year}-09-30"
                }
            ],
            "award_type_codes": ["A", "B", "C", "D"],   # contract types
            "set_aside_type_codes": set_aside_codes,
        },
        "fields": [
            "Award ID",
            "Start Date",
            "Recipient Name",
            "recipient_location_state_name",
            "Awarding Agency",
            "Awarding Sub Agency",
            "NAICS Code",
            "NAICS Description",
            "Award Amount",
            "SAI Number",
            "Type of Set Aside",
        ],
        "page":   page,
        "limit":  PAGE_LIMIT,
        "sort":   "Award Amount",
        "order":  "desc",
    }


def fetch_page(fiscal_year: int, set_aside_codes: list, page: int) -> dict:
    """POST to spending_by_award and return parsed JSON."""
    url     = f"{API_BASE}/search/spending_by_award/"
    payload = build_payload(fiscal_year, set_aside_codes, page)

    response = requests.post(url, json=payload, timeout=30)
    response.raise_for_status()
    return response.json()


def is_veteran_set_aside(code: str, vosb_codes: list) -> int:
    """Return 1 if set_aside code matches VOSB/SDVOSB, else 0."""
    return 1 if code in vosb_codes else 0


# ── Data loading ─────────────────────────────────────────────
def load_awards(conn: sqlite3.Connection, fiscal_year: int,
                set_aside_codes: list, is_sdvosb_flag: int) -> int:
    """Fetch all pages for a given FY + set_aside filter and insert into DB."""
    cursor      = conn.cursor()
    total_rows  = 0

    for page in range(1, MAX_PAGES + 1):
        print(f"  FY{fiscal_year} | {'SDVOSB' if is_sdvosb_flag else 'VOSB ':6} | page {page:02d}", end="")

        try:
            data = fetch_page(fiscal_year, set_aside_codes, page)
        except requests.HTTPError as e:
            print(f"  → HTTP error: {e}")
            break

        results = data.get("results", [])
        if not results:
            print("  → no more results")
            break

        rows = []
        for r in results:
            rows.append((
                r.get("Award ID"),
                r.get("Start Date"),
                fiscal_year,
                r.get("Awarding Agency"),
                r.get("Awarding Sub Agency"),
                r.get("Recipient Name"),
                r.get("recipient_location_state_name"),
                r.get("NAICS Code"),
                r.get("NAICS Description"),
                r.get("Award Amount") or 0.0,
                1,                          # all pulled records are small business contracts
                1,                          # all are veteran-owned (filtered at API level)
                is_sdvosb_flag,
                r.get("Type of Set Aside"),
            ))

        cursor.executemany("""
            INSERT OR IGNORE INTO awards
                (award_id, action_date, fiscal_year,
                 awarding_agency, awarding_sub_agency,
                 recipient_name, recipient_state,
                 naics_code, naics_description,
                 award_amount, is_small_business,
                 is_veteran_owned, is_sdvosb, set_aside_type)
            VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)
        """, rows)
        conn.commit()

        page_count  = len(rows)
        total_rows += page_count
        print(f"  → inserted {page_count:4d} rows  (running total: {total_rows})")

        # Stop if we got fewer results than the page limit (last page)
        if page_count < PAGE_LIMIT:
            break

        time.sleep(SLEEP_SECONDS)

    return total_rows


# ── Main ─────────────────────────────────────────────────────
def main():
    print(f"\nVOSB Contracts — Data Loader")
    print(f"Database: {DB_PATH}")
    print(f"Fiscal years: {FISCAL_YEARS}\n")

    conn = sqlite3.connect(DB_PATH)
    conn.executescript(SCHEMA_SQL)

    # Seed NAICS sector lookup
    conn.executemany(
        "INSERT OR IGNORE INTO naics_sectors VALUES (?,?)",
        NAICS_SECTORS
    )
    conn.commit()
    print("NAICS sector reference loaded.\n")

    grand_total = 0

    for fy in FISCAL_YEARS:
        print(f"── Fiscal Year {fy} ──────────────────────────────")

        # Pull VOSB awards (includes SDVOSB — union of both codes)
        n_vosb = load_awards(conn, fy, VOSB_SET_ASIDE_CODES + SDVOSB_SET_ASIDE_CODES,
                             is_sdvosb_flag=0)

        # Re-flag SDVOSB records so queries can distinguish the subset
        print(f"\n  Flagging SDVOSB subset for FY{fy}...")
        conn.execute("""
            UPDATE awards
            SET is_sdvosb = 1
            WHERE fiscal_year = ?
              AND set_aside_type IN ('SDVOSBC', 'SDVOSB')
        """, (fy,))
        conn.commit()

        grand_total += n_vosb
        print(f"  FY{fy} complete — {n_vosb} records loaded.\n")

    # Summary
    cur = conn.cursor()
    cur.execute("SELECT COUNT(*), ROUND(SUM(award_amount)/1e9, 2) FROM awards")
    count, total_b = cur.fetchone()
    print(f"══ Load complete ══════════════════════════════════")
    print(f"   Total records : {count:,}")
    print(f"   Total dollars : ${total_b}B")
    print(f"   Database      : {DB_PATH}\n")
    print("Run the queries in /queries/ against this database.")

    conn.close()


if __name__ == "__main__":
    main()
