{#
    Extract one field from a JSON column and cast it.
    json_field('payload', 'pull_request.base.ref')   -> varchar
    json_field('actor', 'id', 'bigint')              -> bigint
    This is the only place that knows the DuckDB JSON syntax.
#}
{% macro json_field(column, path, data_type='varchar') -%}
    cast(json_extract_string({{ column }}, '$.{{ path }}') as {{ data_type }})
{%- endmacro %}
