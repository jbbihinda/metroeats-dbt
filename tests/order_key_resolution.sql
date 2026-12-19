-- Missing or multiple SCD matches would lose or duplicate the order and all its lines.
SELECT order_id FROM {{ ref('int_order_keys') }}
GROUP BY order_id
HAVING COUNT(*) != 1 OR COUNTIF(customer_key IS NULL OR restaurant_key IS NULL OR date_key IS NULL OR driver_key IS NULL OR context_key IS NULL) > 0
