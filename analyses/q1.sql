-- Q1: Which restaurants rank in the top three per complete month for delivered, non-anomalous gross sales?
WITH monthly AS (
    SELECT d.month_start, r.restaurant_id, r.restaurant_name,
        SUM(f.delivered_gross_amount) AS delivered_gross_sales
    FROM {{ ref('fct_order_lines') }} AS f
    JOIN {{ ref('dim_date') }} AS d USING (date_key)
    JOIN {{ ref('dim_restaurant') }} AS r USING (restaurant_key)
    WHERE NOT d.is_partial_month
    GROUP BY d.month_start, r.restaurant_id, r.restaurant_name
    HAVING SUM(f.delivered_gross_amount) > 0
), ranked AS (
    SELECT *, DENSE_RANK() OVER (PARTITION BY month_start ORDER BY delivered_gross_sales DESC) AS sales_rank
    FROM monthly
)
SELECT * FROM ranked WHERE sales_rank <= 3
ORDER BY month_start, sales_rank, restaurant_id
