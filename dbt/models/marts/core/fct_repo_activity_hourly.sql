-- Activity per repository and hour: one row for every pair that had at least one event.

select
    repo_id,
    event_hour,
    count(*) as total_events,
    count(*) filter (where event_type = 'PushEvent') as push_events,
    count(*) filter (where event_type = 'PullRequestEvent') as pull_request_events,
    count(*) filter (where event_type = 'WatchEvent') as star_events,
    count(distinct actor_id) as distinct_actors,
    count(*) filter (where is_bot_actor) as bot_events
from {{ ref('fct_events') }}
group by repo_id, event_hour
