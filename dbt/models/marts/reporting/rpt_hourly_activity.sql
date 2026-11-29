-- Activity per hour and event type across all repositories: how much happened, in how many
-- repositories, by how many actors and how much of it came from bots.

select
    event_hour,
    event_type,
    count(*) as events,
    count(distinct repo_id) as distinct_repos,
    count(distinct actor_id) as distinct_actors,
    count(*) filter (where is_bot_actor) as bot_events
from {{ ref('fct_events') }}
group by event_hour, event_type
