{{ config(
    materialized='incremental',
    table_type='iceberg',
    format='parquet',
    incremental_strategy='merge',
    unique_key=['order_id', 'valid_from']
) }}

with src as (
    select
        order_id,
        customer_id,
        product_id,
        order_status,
        order_date,
        price,
        quantity
    from {{ ref('filterorder') }}
)

{% if is_incremental() %}

, current_dim as (
    -- current active versions in target
    select *
    from {{ this }}
    where valid_to is null
)

, changed as (
    -- only rows where any tracked column changed
    select
        s.order_id,
        s.customer_id,
        s.product_id,
        s.order_status,
        s.order_date,
        s.price,
        s.quantity,
        d.valid_from as old_valid_from   -- needed to close old row
    from src s
    join current_dim d
      on s.order_id = d.order_id
     and (
           s.customer_id  <> d.customer_id
        or s.product_id   <> d.product_id
        or s.order_status <> d.order_status
        or s.price        <> d.price
        or s.quantity     <> d.quantity
     )
)

, closing_rows as (
    -- update the existing version: set valid_to, is_current=0
    select
        c.order_id,
        d.customer_id,
        d.product_id,
        d.order_status,
        d.order_date,
        d.price,
        d.quantity,
        c.old_valid_from         as valid_from,
        {{ dbt.current_timestamp() }} as valid_to,
        0                        as is_current
    from changed c
    join current_dim d
      on c.order_id = d.order_id
)

, new_rows as (
    -- insert new current version: new valid_from, null valid_to, is_current=1
    select
        c.order_id,
        c.customer_id,
        c.product_id,
        c.order_status,
        c.order_date,
        c.price,
        c.quantity,
        {{ dbt.current_timestamp() }} as valid_from,
        cast(null as timestamp)      as valid_to,
        1                            as is_current
    from changed c
)

select * from closing_rows
union all
select * from new_rows

{% else %}

-- first run: base load, one current row per order_id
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
