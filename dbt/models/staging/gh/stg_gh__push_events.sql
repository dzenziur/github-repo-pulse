-- Pushes. The 2026 payload has no commit list, only the ref and the before/after commits.

select
    event_id,
    actor_id,
    repo_id,
    created_at,
    {{ json_field('payload', 'push_id', 'bigint') }} as push_id,
    {{ json_field('payload', 'ref') }} as ref,
    {{ json_field('payload', 'before') }} as before_sha,
    {{ json_field('payload', 'head') }} as head_sha
from {{ ref('stg_gh__events') }}
where event_type = 'PushEvent'
