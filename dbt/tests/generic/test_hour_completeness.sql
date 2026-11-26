{#
    Fails for every hour that has no row between the first and the last hour of a
    timestamp column. A missing hourly archive file shows up as a gap.

    It cannot see a missing first or last hour, because the range comes from the data itself.
    generate_series over timestamps is DuckDB syntax.

    Usage:
        columns:
          - name: created_at
            data_tests:
              - hour_completeness
#}
{% test hour_completeness(model, column_name) %}

with bounds as (

    select
        date_trunc('hour', min({{ column_name }})) as first_hour,
        date_trunc('hour', max({{ column_name }})) as last_hour
    from {{ model }}

),

expected as (

    select unnest(generate_series(first_hour, last_hour, interval 1 hour)) as expected_hour
    from bounds

),

actual as (

    select distinct date_trunc('hour', {{ column_name }}) as actual_hour
    from {{ model }}

)

select expected.expected_hour as missing_hour
from expected
left join actual
    on expected.expected_hour = actual.actual_hour
where actual.actual_hour is null

{% endtest %}
