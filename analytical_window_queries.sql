-- Q1: Which restaurants rank in the top three per complete month for delivered, non-anomalous gross sales?
WITH monthly AS (
    SELECT d.month_start, r.restaurant_id, r.restaurant_name,
        SUM(f.delivered_gross_amount) AS delivered_gross_sales
    FROM `aly6600-510203.Milestone3.fct_order_lines` AS f
    JOIN `aly6600-510203.Milestone3.dim_date` AS d USING (date_key)
    JOIN `aly6600-510203.Milestone3.dim_restaurant` AS r USING (restaurant_key)
    WHERE NOT d.is_partial_month
    GROUP BY d.month_start, r.restaurant_id, r.restaurant_name
    HAVING SUM(f.delivered_gross_amount) > 0
), ranked AS (
    SELECT *, DENSE_RANK() OVER (PARTITION BY month_start ORDER BY delivered_gross_sales DESC) AS sales_rank
    FROM monthly
)
SELECT * FROM ranked WHERE sales_rank <= 3
ORDER BY month_start, sales_rank, restaurant_id;

-- Q2: How much delivered, quality-filtered gross sales has MetroEats accumulated year to date?
WITH monthly AS (
    SELECT d.calendar_year, d.month_start, SUM(f.delivered_gross_amount) AS monthly_sales
    FROM `aly6600-510203.Milestone3.dim_date` AS d
    LEFT JOIN `aly6600-510203.Milestone3.fct_order_lines` AS f USING (date_key)
    WHERE NOT d.is_partial_month
    GROUP BY d.calendar_year, d.month_start
)
SELECT calendar_year, month_start, COALESCE(monthly_sales, 0) AS monthly_sales,
    SUM(COALESCE(monthly_sales, 0)) OVER (
        PARTITION BY calendar_year ORDER BY month_start
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS ytd_sales
FROM monthly ORDER BY month_start;

-- Q3: How does complete-month delivered order volume vary by CURRENT loyalty cohort month over month?
-- Current-tier cohort is retrospective, NOT loyalty tier at transaction time.
WITH months AS (
    SELECT DISTINCT month_start FROM `aly6600-510203.Milestone3.dim_date` WHERE NOT is_partial_month
), tiers AS (
    SELECT DISTINCT current_loyalty_tier FROM `aly6600-510203.Milestone3.dim_customer` WHERE is_current
), counts AS (
    SELECT d.month_start, c.current_loyalty_tier, SUM(f.order_count - f.cancelled_order_count) AS delivered_orders
    FROM `aly6600-510203.Milestone3.fct_orders` AS f
    JOIN `aly6600-510203.Milestone3.dim_date` AS d USING (date_key)
    JOIN `aly6600-510203.Milestone3.dim_customer` AS c USING (customer_key)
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
FROM compared ORDER BY current_loyalty_tier, month_start;
