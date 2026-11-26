-- One row per event. Incremental: a run adds only rows loaded since the last run.
--
-- The watermark is _loaded_at, not created_at. The loader replaces the rows of a file when it
-- is loaded again, so those rows get a new _loaded_at and are picked up even though their
-- event time is old. delete+insert on event_id then replaces them instead of duplicating.

{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key='event_id',
        on_schema_change='fail'
    )
}}

select
    event_id,
    event_type,
    actor_id,
    repo_id,
    created_at,
    event_hour,
    event_date,
    is_tracked_repo,
    is_bot_actor,
    _loaded_at
from {{ ref('int_gh__events_enriched') }}

{% if is_incremental() %}
where _loaded_at > (select max(_loaded_at) from {{ this }})
{% endif %}
