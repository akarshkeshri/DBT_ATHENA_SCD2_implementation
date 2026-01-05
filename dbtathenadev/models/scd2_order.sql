{{ config(
    materialized='incremental',
    table_type='iceberg',
    format='parquet',
    unique_key='order_id',
    incremental_strategy='merge'
) }}

{{ scd2_orders('filterorder') }}
