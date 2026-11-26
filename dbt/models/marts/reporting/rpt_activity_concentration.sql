-- How concentrated the activity is: the share of all events of a type that comes from
-- the 10, 100 and 1000 busiest repositories.

with repo_events as (

    select
        event_type,
        repo_id,
        count(*) as events
    from {{ ref('fct_events') }}
    group by event_type, repo_id

),

ranked as (

    select
        event_type,
        events,
        row_number() over (
            partition by event_type
            order by events desc, repo_id
        ) as repo_rank,
        cast(sum(events) over (
            partition by event_type
            order by events desc, repo_id
            rows between unbounded preceding and current row
        ) as bigint) as cumulative_events,
        cast(sum(events) over (partition by event_type) as bigint) as total_events
    from repo_events

),

cohorts as (

    select * from (values (10), (100), (1000)) as cohort(top_n)

)

select
    ranked.event_type,
    cohorts.top_n,
    ranked.cumulative_events as events_in_top,
    ranked.total_events,
    round(ranked.cumulative_events * 1.0 / ranked.total_events, 4) as share_of_events
from ranked
inner join cohorts
    on ranked.repo_rank = cohorts.top_n
