-- One row per repository. Names change over time, so the latest name seen is kept
-- and names_seen shows how many different names appeared.

with events as (

    select repo_id, repo_name, event_id, created_at
    from {{ ref('stg_gh__events') }}

),

latest_name as (

    select
        repo_id,
        repo_name,
        row_number() over (
            partition by repo_id
            order by created_at desc, event_id desc
        ) as recency_rank
    from events

),

stats as (

    select
        repo_id,
        min(created_at) as first_seen_at,
        max(created_at) as last_seen_at,
        count(distinct repo_name) as names_seen
    from events
    group by repo_id

),

tracked as (

    select * from {{ ref('tracked_repositories') }}

)

select
    latest_name.repo_id,
    latest_name.repo_name,
    split_part(latest_name.repo_name, '/', 1) as owner_login,
    stats.first_seen_at,
    stats.last_seen_at,
    stats.names_seen,
    tracked.repo_id is not null as is_tracked,
    tracked.category as tracked_category
from latest_name
inner join stats
    on latest_name.repo_id = stats.repo_id
left join tracked
    on latest_name.repo_id = tracked.repo_id
where latest_name.recency_rank = 1
