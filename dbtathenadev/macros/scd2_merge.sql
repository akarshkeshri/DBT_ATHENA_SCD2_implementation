{% macro scd2_merge(target_relation, source_relation) %}

  {%- set tgt_name = target_relation.schema ~ '.' ~ target_relation.identifier -%}
  {%- set src_name = source_relation.schema ~ '.' ~ source_relation.identifier -%}

MERGE INTO {{ tgt_name }} tgt
USING (
    -- build a stage table with ops:
    --  - 'U' rows: for updating old current versions
    --  - 'I' rows: for inserting new current versions (changed + brand new)
    WITH current_tgt AS (
        SELECT *
        FROM {{ tgt_name }}
        WHERE is_current = 1
    ),

    -- keys that already exist and have changed
    changed AS (
        SELECT
            s.order_id,
            s.customer_id,
            s.product_id,
            s.order_status,
            s.order_date,
            s.price,
            s.quantity,
            s.valid_from
        FROM {{ src_name }} s
        JOIN current_tgt d
          ON s.order_id = d.order_id
        WHERE
               s.customer_id  <> d.customer_id
            OR s.product_id   <> d.product_id
            OR s.order_status <> d.order_status
            OR s.price        <> d.price
            OR s.quantity     <> d.quantity
    ),

    -- keys that are completely new (no current row yet)
    new_keys AS (
        SELECT
            s.order_id,
            s.customer_id,
            s.product_id,
            s.order_status,
            s.order_date,
            s.price,
            s.quantity,
            s.valid_from
        FROM {{ src_name }} s
        LEFT JOIN current_tgt d
          ON s.order_id = d.order_id
        WHERE d.order_id IS NULL
    ),

    stage AS (
        -- for changed keys: one 'U' row (update old), one 'I' row (insert new)
        SELECT
            'U' AS op,
            order_id,
            customer_id,
            product_id,
            order_status,
            order_date,
            price,
            quantity,
            valid_from
        FROM changed

        UNION ALL

        SELECT
            'I' AS op,
            order_id,
            customer_id,
            product_id,
            order_status,
            order_date,
            price,
            quantity,
            valid_from
        FROM changed

        UNION ALL

        -- for brand new keys: only 'I' row (insert new)
        SELECT
            'I' AS op,
            order_id,
            customer_id,
            product_id,
            order_status,
            order_date,
            price,
            quantity,
            valid_from
        FROM new_keys
    )

    SELECT *
    FROM stage
) src
-- IMPORTANT: ON only matches 'U' rows, so 'I' rows fall into NOT MATCHED
ON  tgt.order_id   = src.order_id
AND tgt.is_current = 1
AND src.op         = 'U'

WHEN MATCHED THEN
    UPDATE SET
        valid_to   = src.valid_from,
        is_current = 0

WHEN NOT MATCHED AND src.op = 'I' THEN
    INSERT (
        order_id,
        customer_id,
        product_id,
        order_status,
        order_date,
        price,
        quantity,
        valid_from,
        valid_to,
        is_current
    )
    VALUES (
        src.order_id,
        src.customer_id,
        src.product_id,
        src.order_status,
        src.order_date,
        src.price,
        src.quantity,
        src.valid_from,
        NULL,
        1
    )

{% endmacro %}
