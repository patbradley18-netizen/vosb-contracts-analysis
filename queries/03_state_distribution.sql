-- ============================================================
-- Query 3: State-Level VOSB Contract Distribution
-- ============================================================
-- Business Question:
--   Where are veteran-owned contract dollars concentrated
--   geographically — and which states punch above their weight?
--
-- Skills demonstrated: SUM() OVER() running total window function,
--   NTILE() quartile bucketing, multi-column GROUP BY,
--   computed ratio columns
-- ============================================================

WITH state_totals AS (
    SELECT
        recipient_state,
        COUNT(*)                                                         AS award_count,
        SUM(CASE WHEN is_veteran_owned = 1 THEN award_amount ELSE 0 END) AS vosb_dollars,
        SUM(award_amount)                                                AS total_sb_dollars,
        COUNT(DISTINCT
            CASE WHEN is_veteran_owned = 1 THEN recipient_name END)      AS distinct_vosb_firms
    FROM awards
    WHERE is_small_business = 1
      AND award_amount > 0
      AND recipient_state IS NOT NULL
    GROUP BY recipient_state
)

SELECT
    recipient_state,
    award_count,
    ROUND(vosb_dollars    / 1e6, 1)                                     AS vosb_millions,
    ROUND(total_sb_dollars / 1e6, 1)                                    AS total_sb_millions,
    distinct_vosb_firms,

    -- VOSB share within state
    ROUND(100.0 * vosb_dollars / NULLIF(total_sb_dollars, 0), 1)       AS vosb_pct,

    -- Running total (how many states account for 80% of VOSB dollars?)
    ROUND(
        SUM(vosb_dollars) OVER (ORDER BY vosb_dollars DESC)
        / NULLIF(SUM(vosb_dollars) OVER (), 0) * 100,
    1)                                                                  AS cumulative_vosb_pct,

    -- Quartile bucket: 4 = highest VOSB concentration, 1 = lowest
    NTILE(4) OVER (
        ORDER BY 100.0 * vosb_dollars / NULLIF(total_sb_dollars, 0)
    )                                                                   AS vosb_concentration_quartile

FROM state_totals
ORDER BY vosb_millions DESC;
