{% snapshot snap_restaurant %}
{{ config(target_schema=target.schema, unique_key='restaurant_id', strategy='check', check_cols=['commission_rate', 'is_active']) }}
SELECT restaurant_id, commission_rate, is_active
FROM {{ ref('stg_restaurants') }}
{% endsnapshot %}
