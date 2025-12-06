{{ config(materialized='view') }}
-- Use the `ref` function to select from other models

select *
from {{ ref('filterorder') }}
where order_id ='1'
