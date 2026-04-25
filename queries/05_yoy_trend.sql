-- ============================================================
-- Query 5: Year-over-Year Trend Analysis
-- ============================================================
-- Business Question:
--   Is veteran-owned business contracting growing or shrinking
--   relative to total federal small business spend over time?
--
-- Skills demonstrated: LAG() window function, chained CTEs,
--   SUM() OVER() cumulative running total, percentage change
--   calculation, NULL handling on first-year LAG values
-- ============================================================

-- Step 1: Annual summary totals
WITH annual_summary AS (
    SELECT
        fiscal_year,
        SUM(award_amount)                                                AS total_sb_dollars,
        SUM(CASE WHEN is_veteran_owned = 1 THEN award_amount ELSE 0 END) AS vosb_dollars,
        SUM(CASE WHEN is_sdvosb        = 1 THEN award_amount ELSE 0 END) AS sdvosb_dollars,
        COUNT(DISTINCT
            CASE WHEN is_veteran_owned = 1 THEN recipient_name END)      AS distinct_vosb_firms
    FROM awards
    WHERE is_small_business = 1
      AND award_amount > 0
    GROUP BY fiscal_year
),

-- Step 2: Add prior-year values via LAG for YoY delta calculation
with_prior_year AS (
    SELECT
        fiscal_year,
        total_sb_dollars,
        vosb_dollars,
        sdvosb_dollars,
        distinct_vosb_firms,

        LAG(vosb_dollars)       OVER (ORDER BY fiscal_year)             AS prior_vosb_dollars,
        LAG(total_sb_dollars)   OVER (ORDER BY fiscal_year)             AS prior_total_sb_dollars,
        LAG(distinct_vosb_firms) OVER (ORDER BY fiscal_year)            AS prior_distinct_firms
    FROM annual_summary
),

-- Step 3: Compute rates, deltas, and cumulative totals
final AS (
    SELECT
        fiscal_year,
        ROUND(total_sb_dollars  / 1e9, 2)                               AS total_sb_billions,
        ROUND(vosb_dollars      / 1e9, 2)                               AS vosb_billions,
        ROUND(sdvosb_dollars    / 1e9, 2)                               AS sdvosb_billions,
        distinct_vosb_firms,

        -- VOSB share of total small business spend
        ROUND(100.0 * vosb_dollars / NULLIF(total_sb_dollars, 0), 2)   AS vosb_share_pct,

        -- Year-over-year VOSB dollar growth (NULL for first year)
        ROUND(
            100.0 * (vosb_dollars - prior_vosb_dollars)
            / NULLIF(prior_vosb_dollars, 0),
        1)                                                              AS vosb_yoy_growth_pct,

        -- Year-over-year firm count change
        distinct_vosb_firms - prior_distinct_firms                      AS firm_count_delta,

        -- Cumulative VOSB dollars across the full study period
        ROUND(
            SUM(vosb_dollars) OVER (ORDER BY fiscal_year) / 1e9,
        2)                                                              AS cumulative_vosb_billions
    FROM with_prior_year
)

SELECT * FROM final
ORDER BY fiscal_year;
