{{ config(
    materialized='scd2_incremental',
    iceberg_location_root='s3://dbtathenabucket/icebergformatsourcefile/'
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
),

dedup as (
    select
        order_id,
        customer_id,
        product_id,
        order_status,
        order_date,
        price,
        quantity,
        row_number() over (
            partition by order_id
            order by order_date desc
        ) as rn
    from src
)

select
    order_id,
    customer_id,
    product_id,
    order_status,
    order_date,
    price,
    quantity,
    {{ dbt.current_timestamp() }} as valid_from
from dedup
where rn = 1
