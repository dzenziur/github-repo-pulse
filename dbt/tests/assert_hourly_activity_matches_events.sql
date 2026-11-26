-- Reconciliation: the hourly activity table adds up to the number of events.
-- Fails (returns a row) when the aggregation drops or double counts events.

with totals as (

    select
        (select count(*) from {{ ref('fct_events') }}) as events,
        (select sum(total_events) from {{ ref('fct_repo_activity_hourly') }}) as hourly_events

)

select events, hourly_events
from totals
where events is distinct from hourly_events
