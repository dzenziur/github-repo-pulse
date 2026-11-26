-- One row per user or bot account. The latest login seen is kept.

with events as (

    select actor_id, actor_login, event_id, created_at
    from {{ ref('stg_gh__events') }}

),

latest_login as (

    select
        actor_id,
        actor_login,
        row_number() over (
            partition by actor_id
            order by created_at desc, event_id desc
        ) as recency_rank
    from events

),

stats as (

    select
        actor_id,
        min(created_at) as first_seen_at,
        max(created_at) as last_seen_at,
        count(distinct actor_login) as logins_seen
    from events
    group by actor_id

)

select
    latest_login.actor_id,
    latest_login.actor_login,
    ends_with(latest_login.actor_login, '[bot]') as is_bot,
    stats.first_seen_at,
    stats.last_seen_at,
    stats.logins_seen
from latest_login
inner join stats
    on latest_login.actor_id = stats.actor_id
where latest_login.recency_rank = 1
