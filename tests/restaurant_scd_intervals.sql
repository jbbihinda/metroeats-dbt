-- Overlapping or gapped validity can duplicate or drop facts; first row represents unknown prehistory, not observed values.
WITH versions AS (
    SELECT restaurant_id, effective_at, expiration_at, is_current, history_known,
        LAG(expiration_at) OVER (PARTITION BY restaurant_id ORDER BY effective_at) AS previous_end,
        ROW_NUMBER() OVER (PARTITION BY restaurant_id ORDER BY effective_at) AS version_number,
        COUNTIF(is_current) OVER (PARTITION BY restaurant_id) AS open_versions
    FROM {{ ref('dim_restaurant') }}
)
SELECT * FROM versions
WHERE effective_at >= expiration_at OR open_versions != 1
   OR (previous_end IS NOT NULL AND previous_end != effective_at)
   OR (version_number = 1 AND (history_known OR effective_at != TIMESTAMP '1900-01-01 00:00:00+00'))
   OR (version_number > 1 AND NOT history_known)
   OR is_current != (expiration_at = TIMESTAMP '9999-12-31 00:00:00+00')
