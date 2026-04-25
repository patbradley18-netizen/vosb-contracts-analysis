-- ============================================================
-- Query 2: Agency VOSB Partnership Rankings
-- ============================================================
-- Business Question:
--   Which federal agencies direct the highest (and lowest)
--   share of contract dollars to veteran-owned small businesses?
--
-- Skills demonstrated: CTEs, RANK() window function,
--   PERCENT_RANK() window function, JOIN, HAVING,
--   multi-step aggregation pipeline
-- ============================================================

-- Step 1: Aggregate total and VOSB dollars by agency
WITH agency_totals AS (
    SELECT
        a.awarding_agency,
        a.awarding_sub_agency,
        COUNT(*)                                                AS total_awards,
        SUM(a.award_amount)                                     AS total_dollars,
        SUM(CASE WHEN a.is_veteran_owned = 1
                 THEN a.award_amount ELSE 0 END)               AS vosb_dollars,
        COUNT(DISTINCT
            CASE WHEN a.is_veteran_owned = 1
                 THEN a.recipient_name END)                     AS distinct_vosb_firms
    FROM awards a
    WHERE a.is_small_business = 1
      AND a.award_amount > 0
      AND a.fiscal_year BETWEEN 2022 AND 2024
    GROUP BY a.awarding_agency, a.awarding_sub_agency
    HAVING SUM(a.award_amount) >= 10000000  -- $10M floor for fair comparison
),

-- Step 2: Calculate rates and apply window-function rankings
ranked AS (
    SELECT
        awarding_agency,
        awarding_sub_agency,
        total_awards,
        ROUND(total_dollars  / 1e6, 1)                         AS total_millions,
        ROUND(vosb_dollars   / 1e6, 1)                         AS vosb_millions,
        distinct_vosb_firms,
        ROUND(
            100.0 * vosb_dollars / NULLIF(total_dollars, 0),
        2)                                                      AS vosb_pct,

        -- Rank agencies best → worst on VOSB share
        RANK() OVER (
            ORDER BY vosb_dollars / NULLIF(total_dollars, 0) DESC
        )                                                       AS rank_best_vosb,

        -- Percentile position (0 = worst, 1 = best)
        ROUND(
            PERCENT_RANK() OVER (
                ORDER BY vosb_dollars / NULLIF(total_dollars, 0)
            ),
        3)                                                      AS percentile_rank
    FROM agency_totals
)

SELECT *
FROM ranked
ORDER BY vosb_pct DESC;
