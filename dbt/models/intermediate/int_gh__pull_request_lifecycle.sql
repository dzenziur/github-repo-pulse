-- One row per pull request, rebuilt from its events. The payload has no merged_at, so every
-- timestamp comes from the event that carries the action.
--
-- Only part of the history is visible: a pull request opened before the loaded window has no
-- 'opened' event, so opened_at stays null and the duration is unknown.

with pr_events as (

    select * from {{ ref('stg_gh__pull_request_events') }}

),

-- Actions that change the state, newest first. Labels and assignments do not.
state_events as (

    select
        pull_request_id,
        action,
        row_number() over (
            partition by pull_request_id
            order by created_at desc, event_id desc
        ) as recency_rank
    from pr_events
    where action in ('opened', 'reopened', 'closed', 'merged')

),

latest_state as (

    select
        pull_request_id,
        action as latest_state_action
    from state_events
    where recency_rank = 1

),

aggregated as (

    select
        pull_request_id,
        min(repo_id) as repo_id,
        min(pull_request_number) as pull_request_number,
        min(created_at) as first_event_at,
        max(created_at) as last_event_at,
        min(created_at) filter (where action = 'opened') as opened_at,
        min(created_at) filter (where action = 'merged') as merged_at,
        min(created_at) filter (where action = 'closed') as closed_at,
        count(*) filter (where action = 'reopened') as reopened_count,
        count(*) filter (where action = 'labeled') as labeled_count,
        count(*) as event_count,
        max(_loaded_at) as last_loaded_at
    from pr_events
    group by pull_request_id

)

select
    aggregated.pull_request_id,
    aggregated.repo_id,
    aggregated.pull_request_number,
    aggregated.first_event_at,
    aggregated.last_event_at,
    aggregated.opened_at,
    aggregated.merged_at,
    aggregated.closed_at,
    aggregated.reopened_count,
    aggregated.labeled_count,
    aggregated.event_count,
    aggregated.opened_at is not null as is_opened_in_window,
    case
        when aggregated.merged_at is not null then 'merged'
        when latest_state.latest_state_action = 'closed' then 'closed'
        when latest_state.latest_state_action in ('opened', 'reopened') then 'open'
        else 'unknown'  -- only labels or assignments were seen
    end as state,
    date_diff('second', aggregated.opened_at, aggregated.merged_at) / 3600.0 as hours_to_merge,
    aggregated.last_loaded_at
from aggregated
left join latest_state
    on aggregated.pull_request_id = latest_state.pull_request_id
