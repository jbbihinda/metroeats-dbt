{% snapshot snap_customer %}
{{ config(target_schema=target.schema, unique_key='customer_id', strategy='check', check_cols=['loyalty_tier']) }}
SELECT customer_id, loyalty_tier
FROM {{ ref('stg_customers') }}
{% endsnapshot %}
