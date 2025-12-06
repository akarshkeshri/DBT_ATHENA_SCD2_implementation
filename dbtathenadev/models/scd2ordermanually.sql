{{ config(
    materialized='incremental',
    table_type='iceberg',
    format='parquet',
    unique_key='order_id',
    incremental_strategy='merge'
) }}

with src as (
    select
        order_id,
        customer_id,
        product_id,
        order_status,
        order_date,
        price,
        quantity,
        current_timestamp as record_loaded_at
    from {{ ref('filterorder') }}
)

{% if is_incremental() %}

, current_dim as (
    select *
    from {{ this }}
    where valid_to is null
)

select
    s.order_id,
    s.customer_id,
    s.product_id,
    s.order_status,
    s.order_date,
    s.price,
    s.quantity,
    {{ dbt.current_timestamp() }} as valid_from,
    cast(null as timestamp)      as valid_to,
    1                            as is_current
from src s
left join current_dim d
  on s.order_id = d.order_id
 and (
       s.customer_id  <> d.customer_id
    or s.product_id   <> d.product_id
    or s.order_status <> d.order_status
    or s.price        <> d.price
    or s.quantity     <> d.quantity
 )
where d.order_id is not null   -- changed rows only

{% else %}

-- first run: base load, no reference to {{ this }}
select
    s.order_id,
    s.customer_id,
    s.product_id,
    s.order_status,
    s.order_date,
    s.price,
    s.quantity,
    {{ dbt.current_timestamp() }} as valid_from,
    cast(null as timestamp)      as valid_to,
    1                            as is_current
from src s

{% endif %}
