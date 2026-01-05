{% test scd2_unique_current(model, key_columns, is_current_column='is_current') %}
-- Fail if there is more than one current row per key
with current_rows as (
    select
        {% for col in key_columns %}
            {{ col }}{% if not loop.last %}, {% endif %}
        {% endfor %}
    from {{ model }}
    where {{ is_current_column }} = 1
    group by
        {% for col in key_columns %}
            {{ col }}{% if not loop.last %}, {% endif %}
        {% endfor %}
    having count(*) > 1
)

select *
from current_rows
{% endtest %}

{% test scd2_valid_to_consistent(model,
                                 is_current_column='is_current',
                                 valid_to_column='valid_to') %}
-- Fail if:
-- 1) is_current = 1 but valid_to is not null
-- 2) is_current = 0 but valid_to is null

select *
from {{ model }}
where
      ( {{ is_current_column }} = 1 and {{ valid_to_column }} is not null )
   or ( {{ is_current_column }} = 0 and {{ valid_to_column }} is null )
{% endtest %}

{% test scd2_no_overlaps(model,
                         key_columns,
                         valid_from_column='valid_from',
                         valid_to_column='valid_to') %}
-- Fail if any row's valid_from is before the previous row's valid_to
-- for the same key (i.e., overlapping ranges).

with base as (
    select
        {% for col in key_columns %}
            {{ col }}{% if not loop.last %}, {% endif %}
        {% endfor %},
        {{ valid_from_column }} as valid_from,
        coalesce({{ valid_to_column }}, timestamp '9999-12-31 23:59:59') as valid_to
    from {{ model }}
),

ordered as (
    select
        *,
        row_number() over (
            partition by
                {% for col in key_columns %}
                    {{ col }}{% if not loop.last %}, {% endif %}
                {% endfor %}
            order by valid_from
        ) as rn
    from base
),

with_prev as (
    select
        o.*,
        lag(valid_to) over (
            partition by
                {% for col in key_columns %}
                    {{ col }}{% if not loop.last %}, {% endif %}
                {% endfor %}
            order by valid_from
        ) as prev_valid_to
    from ordered o
)

select *
from with_prev
where prev_valid_to is not null
  and prev_valid_to > valid_from
{% endtest %}
