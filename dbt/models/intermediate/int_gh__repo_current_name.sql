-- One row per repository: the name it has now and when that name first appeared.
-- This is the input of the snapshot snap_repo_names.
--
-- name_since is the start of the latest run of events under the current name. If a repository
-- was renamed and then renamed back, the run restarts at the second change, so name_since moves
-- forward on every rename and stays put while the name does not change. The snapshot uses it
-- as its updated_at column.

with events as (

    select repo_id, repo_name, event_id, created_at
    from {{ ref('stg_gh__events') }}

),

ranked as (

    select
        repo_id,
        repo_name,
        row_number() over (
            partition by repo_id
            order by created_at desc, event_id desc
        ) as recency_rank
    from events

),

current_name as (

    select repo_id, repo_name
    from ranked
    where recency_rank = 1

),

-- Last event carrying any other name; null for repositories that were never renamed.
last_other_name as (

    select
        events.repo_id,
        max(events.created_at) as last_other_at
    from events
    inner join current_name
        on events.repo_id = current_name.repo_id
        and events.repo_name <> current_name.repo_name
    group by events.repo_id

)

select
    current_name.repo_id,
    current_name.repo_name,
    min(events.created_at) as name_since
from current_name
inner join events
    on current_name.repo_id = events.repo_id
    and current_name.repo_name = events.repo_name
left join last_other_name
    on current_name.repo_id = last_other_name.repo_id
where last_other_name.last_other_at is null
    or events.created_at > last_other_name.last_other_at
group by current_name.repo_id, current_name.repo_name
