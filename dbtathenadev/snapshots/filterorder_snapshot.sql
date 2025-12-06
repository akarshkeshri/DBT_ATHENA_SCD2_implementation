{% snapshot filterorder_snapshot %}

{{
    config(
        target_database='AwsDataCatalog',
        target_schema='dbtathenadatabase',
        unique_key='order_id',
        strategy='check',
        check_cols=['customer_id', 'product_id', 'quantity', 'order_status'],
        invalidate_hard_deletes=True,
        file_format='parquet'
    )
}}

select * from {{ ref('filterorder') }}
--  from {{ source('dbtathenadatabase', 'filterorder') }}

{% endsnapshot %}
