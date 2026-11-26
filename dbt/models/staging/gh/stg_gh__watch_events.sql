-- Stars. GitHub sends action = 'started' for every watch event.

select
    event_id,
    actor_id,
    repo_id,
    created_at,
    {{ json_field('payload', 'action') }} as action
from {{ ref('stg_gh__events') }}
where event_type = 'WatchEvent'
