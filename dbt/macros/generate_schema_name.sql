{#
    By default dbt names a custom schema "<target schema>_<custom schema>" (main_staging).
    This override uses the custom schema as is, so layers land in schemas named
    staging, intermediate and marts. Models without a custom schema use the target schema.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
