{{ config(materialized='table') }}

with source_data as (

    select *
    from dbtathenaordertable

)

select *
from source_data

