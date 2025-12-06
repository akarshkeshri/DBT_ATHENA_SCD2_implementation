{{ config(
    materialized = 'table',
    table_type   = 'iceberg',
    format       = 'parquet'
) }}

select
    order_id,
    customer_id,
    order_date,
    product_id,
    quantity,
    price,
    order_status
from {{ ref('filterorder') }}
