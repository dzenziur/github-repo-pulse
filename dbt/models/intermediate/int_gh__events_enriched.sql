-- Every event with time buckets and flags, ready to become a fact row.
-- The join to the seed marks events in tracked repositories.

with events as (

    select * from {{ ref('stg_gh__events') }}

),

tracked as (

    select * from {{ ref('tracked_repositories') }}

)

select
    events.event_id,
    events.event_type,
    events.actor_id,
    events.repo_id,
    events.created_at,
    cast(date_trunc('hour', events.created_at) as timestamp) as event_hour,
    cast(events.created_at as date) as event_date,
    tracked.repo_id is not null as is_tracked_repo,
    -- GitHub names bot accounts with a [bot] suffix; other automation is not detected.
    ends_with(events.actor_login, '[bot]') as is_bot_actor,
    events._loaded_at
from events
left join tracked
    on events.repo_id = tracked.repo_id
