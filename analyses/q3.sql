-- Q3: How does complete-month delivered order volume vary by CURRENT loyalty cohort month over month?
-- Current-tier cohort is retrospective, NOT loyalty tier at transaction time.
WITH months AS (
    SELECT DISTINCT month_start FROM {{ ref('dim_date') }} WHERE NOT is_partial_month
), tiers AS (
    SELECT DISTINCT current_loyalty_tier FROM {{ ref('dim_customer') }} WHERE is_current
), counts AS (
    SELECT d.month_start, c.current_loyalty_tier, SUM(f.order_count - f.cancelled_order_count) AS delivered_orders
    FROM {{ ref('fct_orders') }} AS f
    JOIN {{ ref('dim_date') }} AS d USING (date_key)
    JOIN {{ ref('dim_customer') }} AS c USING (customer_key)
    WHERE NOT d.is_partial_month
    GROUP BY d.month_start, c.current_loyalty_tier
), monthly AS (
    SELECT m.month_start, t.current_loyalty_tier, COALESCE(c.delivered_orders, 0) AS delivered_orders
    FROM months AS m CROSS JOIN tiers AS t
    LEFT JOIN counts AS c USING (month_start, current_loyalty_tier)
), compared AS (
    SELECT *, LAG(delivered_orders) OVER (
        PARTITION BY current_loyalty_tier ORDER BY month_start
    ) AS prior_month_orders
    FROM monthly
)
SELECT *, delivered_orders - prior_month_orders AS mom_change
FROM compared ORDER BY current_loyalty_tier, month_start
