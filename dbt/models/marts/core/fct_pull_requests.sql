-- One row per pull request, updated as new events arrive (an accumulating fact).
--
-- A pull request is opened first and merged later, so its row changes over time. On each
-- run only pull requests with events loaded since the last run are read, and merge
-- updates the rows that already exist (matched on pull_request_id) and inserts the new ones.

{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key='pull_request_id',
        on_schema_change='fail'
    )
}}

select
    pull_request_id,
    repo_id,
    pull_request_number,
    first_event_at,
    last_event_at,
    opened_at,
    merged_at,
    closed_at,
    reopened_count,
    labeled_count,
    event_count,
    is_opened_in_window,
    state,
    hours_to_merge,
    last_loaded_at
from {{ ref('int_gh__pull_request_lifecycle') }}

{% if is_incremental() %}
where last_loaded_at > (select max(last_loaded_at) from {{ this }})
{% endif %}
