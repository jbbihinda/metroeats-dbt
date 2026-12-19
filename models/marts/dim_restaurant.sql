-- Preserve observed contract rate and active status; don't assign today's rate to old orders.
WITH first_seen AS (
    SELECT restaurant_id, MIN(dbt_valid_from) AS first_observed_at
    FROM {{ ref('snap_restaurant') }} GROUP BY restaurant_id
), versions AS (
    SELECT restaurant_id, dbt_scd_id AS version_id, commission_rate, is_active = 1 AS is_active,
        dbt_valid_from AS effective_at,
        COALESCE(dbt_valid_to, TIMESTAMP '9999-12-31 00:00:00+00') AS expiration_at,
        dbt_valid_to IS NULL AS is_current, TRUE AS history_known
    FROM {{ ref('snap_restaurant') }}
    UNION ALL
    SELECT restaurant_id, 'prehistory', CAST(NULL AS NUMERIC), CAST(NULL AS BOOL),
        TIMESTAMP '1900-01-01 00:00:00+00', first_observed_at, FALSE, FALSE
    FROM first_seen
)
SELECT TO_HEX(SHA256(CONCAT(CAST(v.restaurant_id AS STRING), '|', v.version_id))) AS restaurant_key,
    v.restaurant_id, r.restaurant_name, REGEXP_REPLACE(r.restaurant_name, r'\s*#\d+$', '') AS brand,
    r.cuisine, r.city, r.state, r.zip_code, v.commission_rate, v.is_active,
    r.commission_rate AS current_commission_rate, r.is_active = 1 AS current_is_active,
    v.effective_at, v.expiration_at, v.is_current, v.history_known
FROM versions AS v LEFT JOIN {{ ref('stg_restaurants') }} AS r USING (restaurant_id)
