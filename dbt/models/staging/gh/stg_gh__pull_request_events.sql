-- One row per pull request action (opened, merged, closed, ...). The payload has no
-- merged_at or author, so the lifecycle is rebuilt later from these event timestamps.

select
    event_id,
    actor_id,
    repo_id,
    created_at,
    {{ json_field('payload', 'action') }} as action,
    {{ json_field('payload', 'pull_request.id', 'bigint') }} as pull_request_id,
    {{ json_field('payload', 'number', 'integer') }} as pull_request_number,
    {{ json_field('payload', 'pull_request.head.ref') }} as head_ref,
    {{ json_field('payload', 'pull_request.base.ref') }} as base_ref,
    _loaded_at
from {{ ref('stg_gh__events') }}
where event_type = 'PullRequestEvent'
