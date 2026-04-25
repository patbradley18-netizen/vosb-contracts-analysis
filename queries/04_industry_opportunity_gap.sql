-- ============================================================
-- Query 4: Industry Opportunity Gap Analysis
-- ============================================================
-- Business Question:
--   In which industries are veteran-owned firms winning contracts —
--   and where is the largest untapped opportunity gap?
--
-- Skills demonstrated: JOIN across tables, subquery,
--   SUBSTR() for NAICS sector rollup, NULLIF, NTILE(),
--   multi-level aggregation (6-digit → 2-digit NAICS)
-- ============================================================

WITH industry_totals AS (
    SELECT
        a.naics_code,
        a.naics_description,

        -- Roll 6-digit NAICS up to 2-digit sector for grouping
        SUBSTR(a.naics_code, 1, 2)                                      AS naics_sector,

        SUM(a.award_amount)                                              AS total_sb_dollars,
        SUM(CASE WHEN a.is_veteran_owned = 1
                 THEN a.award_amount ELSE 0 END)                        AS vosb_dollars,
        COUNT(DISTINCT
            CASE WHEN a.is_veteran_owned = 1
                 THEN a.recipient_name END)                              AS distinct_vosb_firms,
        COUNT(DISTINCT a.recipient_name)                                 AS distinct_sb_firms
    FROM awards a
    WHERE a.is_small_business = 1
      AND a.award_amount > 0
      AND a.naics_code IS NOT NULL
    GROUP BY a.naics_code, a.naics_description
    HAVING SUM(a.award_amount) >= 5000000   -- $5M floor
),

-- Join to sector name lookup for readable labels
with_sector AS (
    SELECT
        t.naics_code,
        t.naics_description,
        COALESCE(s.sector_name, 'Sector ' || t.naics_sector)            AS sector_name,
        ROUND(t.total_sb_dollars / 1e6, 1)                              AS total_sb_millions,
        ROUND(t.vosb_dollars     / 1e6, 1)                              AS vosb_millions,
        ROUND(t.total_sb_dollars / 1e6, 1)
            - ROUND(t.vosb_dollars / 1e6, 1)                           AS opportunity_gap_millions,
        t.distinct_vosb_firms,
        t.distinct_sb_firms,
        ROUND(100.0 * t.vosb_dollars / NULLIF(t.total_sb_dollars, 0), 1) AS vosb_pct,
        NTILE(4) OVER (
            ORDER BY 100.0 * t.vosb_dollars / NULLIF(t.total_sb_dollars, 0)
        )                                                                AS vosb_quartile
    FROM industry_totals t
    LEFT JOIN naics_sectors s
        ON t.naics_sector = s.naics_2digit
)

SELECT *
FROM with_sector
ORDER BY opportunity_gap_millions DESC
LIMIT 20;
