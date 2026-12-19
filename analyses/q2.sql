-- Q2: How much delivered, quality-filtered gross sales has MetroEats accumulated year to date?
WITH monthly AS (
    SELECT d.calendar_year, d.month_start, SUM(f.delivered_gross_amount) AS monthly_sales
    FROM {{ ref('dim_date') }} AS d
    LEFT JOIN {{ ref('fct_order_lines') }} AS f USING (date_key)
    WHERE NOT d.is_partial_month
    GROUP BY d.calendar_year, d.month_start
)
SELECT calendar_year, month_start, COALESCE(monthly_sales, 0) AS monthly_sales,
    SUM(COALESCE(monthly_sales, 0)) OVER (
        PARTITION BY calendar_year ORDER BY month_start
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS ytd_sales
FROM monthly ORDER BY month_start
