-- rpt_hourly_activity must account for every event exactly once: per event type, the sum of its
-- hourly events equals the number of rows in fct_events. Returns the event types that differ.

with reported as (

    select event_type, sum(events) as events
    from {{ ref('rpt_hourly_activity') }}
    group by event_type

),

actual as (

    select event_type, count(*) as events
    from {{ ref('fct_events') }}
    group by event_type

)

select
    coalesce(reported.event_type, actual.event_type) as event_type,
    reported.events as reported_events,
    actual.events as actual_events
from reported
full outer join actual
    on reported.event_type = actual.event_type
where reported.events is distinct from actual.events
