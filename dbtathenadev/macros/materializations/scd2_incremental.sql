{% materialization scd2_incremental, adapter='default' %}

  {%- set target = this -%}
  {%- set temp   = make_temp_relation(this) -%}

  {# Root location for managed Iceberg tables (can be overridden per model) #}
  {%- set location_root = config.get('iceberg_location_root', 's3://dbtathenabucket/icebergformatsourcefile/') -%}
  {%- set table_path = location_root ~ target.schema ~ '/' ~ target.identifier ~ '/' -%}

  {{ run_hooks(pre_hooks) }}

  {#  Drop temp table ONLY if it actually exists #}
  {%- set existing_temp = adapter.get_relation(
        database=temp.database,
        schema=temp.schema,
        identifier=temp.identifier
      ) -%}

  {% if existing_temp is not none %}
    {% do adapter.drop_relation(existing_temp) %}
  {% endif %}

  {#  SELECT (current snapshot rows) #}
  {% call statement('create_temp') %}
    create table {{ temp }} as
    {{ sql }}
  {% endcall %}

  {# Check if target already exists #}
  {%- set existing = adapter.get_relation(
        database=target.database,
        schema=target.schema,
        identifier=target.identifier
      ) -%}

  {% if existing is none %}

    {# First run: bootstrap the SCD2 table as a MANAGED ICEBERG table #}
    {% call statement('bootstrap') %}
      create table {{ target }}
      with (
        table_type  = 'ICEBERG',
        format      = 'PARQUET',
        is_external = false,
        location    = '{{ table_path }}'
      ) as
      select
          order_id,
          customer_id,
          product_id,
          order_status,
          order_date,
          price,
          quantity,
          valid_from,
          cast(null as timestamp) as valid_to,
          1                       as is_current
      from {{ temp }}
    {% endcall %}

  {% else %}

    {# Subsequent runs: merge snapshot into existing SCD2 table #}
    {% call statement('scd2_merge_stmt') %}
      {{ scd2_merge(target, temp) }}
    {% endcall %}

  {% endif %}

  {#  Clean up temp table at the end (again: only if it exists) #}
  {%- set existing_temp2 = adapter.get_relation(
        database=temp.database,
        schema=temp.schema,
        identifier=temp.identifier
      ) -%}

  {% if existing_temp2 is not none %}
    {% do adapter.drop_relation(existing_temp2) %}
  {% endif %}

  {# dbt v2 requirement: call a 'main' statement at least once #}
  {% call statement('main') %}
    -- no-op query; all real work already done above
    select 1
  {% endcall %}

  {{ run_hooks(post_hooks) }}

  {{ return({'relations': [target]}) }}

{% endmaterialization %}
