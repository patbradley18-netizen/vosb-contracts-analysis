-- ============================================================
-- Query 1: Annual Baseline Scorecard
-- ============================================================
-- Business Question:
--   What share of federal small business contract dollars
--   actually reached veteran-owned firms in FY2022-2024?
--
-- Skills demonstrated: GROUP BY, CASE/WHEN aggregation,
--   ROUND, NULLIF (divide-by-zero safety), calculated columns
-- ============================================================

SELECT
    fiscal_year,

    -- Total small business contract picture
    COUNT(*)                                        AS total_sb_awards,
    ROUND(SUM(award_amount) / 1e9, 2)              AS total_sb_billions,

    -- Veteran-owned (VOSB + SDVOSB combined)
    SUM(CASE WHEN is_veteran_owned = 1 THEN 1 ELSE 0 END)
                                                    AS vosb_awards,
    ROUND(
        SUM(CASE WHEN is_veteran_owned = 1 THEN award_amount ELSE 0 END) / 1e9,
    2)                                              AS vosb_billions,

    -- Service-disabled veteran-owned subset
    SUM(CASE WHEN is_sdvosb = 1 THEN 1 ELSE 0 END)
                                                    AS sdvosb_awards,
    ROUND(
        SUM(CASE WHEN is_sdvosb = 1 THEN award_amount ELSE 0 END) / 1e9,
    2)                                              AS sdvosb_billions,

    -- VOSB share of total small business spend (the headline metric)
    ROUND(
        100.0
        * SUM(CASE WHEN is_veteran_owned = 1 THEN award_amount ELSE 0 END)
        / NULLIF(SUM(award_amount), 0),
    2)                                              AS vosb_pct_of_sb_spend

FROM awards
WHERE is_small_business = 1
  AND award_amount > 0          -- exclude contract modifications/deobligations
GROUP BY fiscal_year
ORDER BY fiscal_year;
