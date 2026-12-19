-- Each order tip, including NULL or zero, must reconcile exactly once; prevents the 92.8% raw overstatement.
WITH expected AS (
    SELECT order_id, ANY_VALUE(order_tip) AS expected_tip FROM {{ ref('stg_orders') }} GROUP BY order_id
), actual AS (
    SELECT order_id, COUNT(*) AS n, ANY_VALUE(tip_amount) AS actual_tip FROM {{ ref('fct_orders') }} GROUP BY order_id
)
SELECT COALESCE(e.order_id, a.order_id) AS order_id
FROM expected AS e FULL OUTER JOIN actual AS a USING (order_id)
WHERE e.order_id IS NULL OR a.order_id IS NULL OR a.n != 1
    OR e.expected_tip IS DISTINCT FROM a.actual_tip
