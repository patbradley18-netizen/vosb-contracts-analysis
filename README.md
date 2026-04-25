# Who's Actually Investing in Veteran Business?
### A Federal Contract Spending Analysis — FY2022–2024

**Author:** Patrick Neil Bradley  
**Data source:** [USASpending.gov](https://www.usaspending.gov) Award Search API  
**Database:** SQLite  
**Stack:** Python (requests) · SQL (CTEs, window functions, multi-table joins)

---

## The Business Question

The federal government is legally required to direct contracting opportunities to veteran-owned small businesses (VOSBs). But does the data bear that out?

This project pulls three fiscal years of federal contract award data and answers:

1. What percentage of small business contract dollars actually reaches veteran-owned firms?
2. Which agencies are the best — and worst — VOSB partners by dollar share?
3. Where are VOSB contract dollars concentrated geographically?
4. Which industries have the largest untapped opportunity gap for veteran firms?
5. Is VOSB contracting growing or shrinking year-over-year?

---

## Project Structure

```
vosb-contracts-analysis/
├── load_data.py                    # Downloads data from USASpending API → SQLite
├── schema.sql                      # Database schema + indexes
├── queries/
│   ├── 01_baseline_scorecard.sql   # Annual VOSB share of SB contract spend
│   ├── 02_agency_rankings.sql      # Agency rankings by VOSB dollar share
│   ├── 03_state_distribution.sql   # Geographic concentration + running totals
│   ├── 04_industry_opportunity_gap.sql  # NAICS sector gap analysis
│   └── 05_yoy_trend.sql            # Year-over-year trend with LAG()
└── README.md
```

---

## Setup

**Requirements:** Python 3.8+, `requests` library, any SQLite client

```
pip install requests
python load_data.py
```

The loader pulls FY2022–2024 VOSB and SDVOSB contract awards from the USASpending API and builds `vosb_contracts.db`. Run time: ~5–10 minutes depending on connection speed.

To run queries, open `vosb_contracts.db` in [DB Browser for SQLite](https://sqlitebrowser.org/) or run:

```
sqlite3 vosb_contracts.db < queries/01_baseline_scorecard.sql
```

---

## SQL Skills Demonstrated

| Query | Techniques |
|-------|-----------|
| 01 Baseline Scorecard | GROUP BY, CASE/WHEN aggregation, NULLIF, calculated columns |
| 02 Agency Rankings | CTEs, RANK(), PERCENT_RANK(), HAVING, multi-step pipeline |
| 03 State Distribution | SUM() OVER() running total, NTILE() quartile bucketing |
| 04 Industry Gap | JOIN, SUBSTR() rollup, COALESCE, multi-level aggregation |
| 05 YoY Trend | LAG(), chained CTEs, cumulative SUM() OVER(), delta calculation |

---

## Key Findings

*Based on 15,000 VOSB contract awards, $96.54B total — FY2022–2024*

- **Scale:** Veteran-owned firms secured $96.54B in federal contracts over three fiscal years, growing steadily from $30.3B (FY2022) → $32.5B (FY2023) → $33.8B (FY2024) — an 11.5% increase over the study period.
- **Agency concentration:** The Department of Veterans Affairs accounts for $65.5B (67.8%) of all VOSB contract dollars across 11,272 awards — by far the largest champion of veteran business in the federal government. The Department of Defense is second at $18.8B.
- **Geographic concentration:** Virginia alone accounts for $20.7B (21.4% of all VOSB dollars), driven by proximity to the Pentagon and VA headquarters. The top 5 states (VA, DC, CA, MD, TX) represent nearly half of all VOSB contract activity.
- **Top firms:** Four Points Technology, L.L.C. led all veteran-owned contractors at $3.5B across 295 awards, followed by V3Gate LLC ($3.0B) and Minburn Technology Group ($2.0B).
- **Year-over-year trend:** VOSB contracting grew in both dollar value and award count every year from FY2022 to FY2024, with the largest single-year jump between FY2022 and FY2023 (+$2.17B, +7.2%).
- **Data note:** NAICS codes are sparsely populated for large IDIQ umbrella contracts in the USASpending API — industry-level analysis reflects contracts where NAICS data is available.

---

## Data Notes

- Records filtered to positive award amounts only (excludes contract modifications and deobligations)
- Agency rankings use a $10M minimum floor for fair comparison
- Industry gap analysis uses a $5M minimum floor
- SDVOSB (service-disabled veteran-owned) is a subset of the broader VOSB category and is tracked separately

---

## About This Project

This is part of my analytics portfolio at [patrickneilbradley.com](https://patrickneilbradley.com/analytics.html)  
**GitHub:** [patbradley18-netizen/vosb-contracts-analysis](https://github.com/patbradley18-netizen/vosb-contracts-analysis). As a post-9/11 Army veteran, I built this analysis because veteran economic outcomes are not just a data problem — they are a policy accountability problem. The numbers should be visible.
