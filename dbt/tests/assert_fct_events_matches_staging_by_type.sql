-- Reconciliation: every event type has the same number of rows in staging and in fct_events.
-- Fails (returns rows) when an incremental run lost or duplicated events.

with staged as (

    select event_type, count(*) as events
    from {{ ref('stg_gh__events') }}
    group by event_type

),

facts as (

    select event_type, count(*) as events
    from {{ ref('fct_events') }}
    group by event_type

)

select
    coalesce(staged.event_type, facts.event_type) as event_type,
    staged.events as staged_events,
    facts.events as fact_events
from staged
full outer join facts
    on staged.event_type = facts.event_type
where staged.events is distinct from facts.events
