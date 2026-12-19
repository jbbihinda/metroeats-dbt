-- Snapshot historical loyalty only; master descriptors are Type 1.
WITH first_seen AS (
    SELECT customer_id, MIN(dbt_valid_from) AS first_observed_at
    FROM {{ ref('snap_customer') }} GROUP BY customer_id
), versions AS (
    SELECT customer_id, dbt_scd_id AS version_id, loyalty_tier,
        dbt_valid_from AS effective_at,
        COALESCE(dbt_valid_to, TIMESTAMP '9999-12-31 00:00:00+00') AS expiration_at,
        dbt_valid_to IS NULL AS is_current, TRUE AS history_known
    FROM {{ ref('snap_customer') }}
    UNION ALL
    SELECT customer_id, 'prehistory', 'unknown',
        TIMESTAMP '1900-01-01 00:00:00+00', first_observed_at, FALSE, FALSE
    FROM first_seen
)
SELECT TO_HEX(SHA256(CONCAT(CAST(v.customer_id AS STRING), '|', v.version_id))) AS customer_key,
    v.customer_id, c.first_name, c.last_name, c.city, c.state, c.zip_code, c.signup_date,
    v.loyalty_tier, c.loyalty_tier AS current_loyalty_tier,
    v.effective_at, v.expiration_at, v.is_current, v.history_known
FROM versions AS v
LEFT JOIN {{ ref('stg_customers') }} AS c USING (customer_id)
