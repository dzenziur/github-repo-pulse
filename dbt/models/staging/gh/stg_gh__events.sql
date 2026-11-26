-- One row per event: typed columns, ids and names pulled out of the actor and repo JSON.
-- GH Archive can repeat an event, so rows are deduplicated on the event id.

with source as (

    select * from {{ source('gh', 'gh_events') }}

),

deduplicated as (

    select
        *,
        row_number() over (
            partition by id
            order by _loaded_at desc, _source_file
        ) as row_num
    from source

)

select
    cast(id as bigint) as event_id,
    type as event_type,
    {{ json_field('actor', 'id', 'bigint') }} as actor_id,
    {{ json_field('actor', 'login') }} as actor_login,
    {{ json_field('repo', 'id', 'bigint') }} as repo_id,
    {{ json_field('repo', 'name') }} as repo_name,
    payload,
    created_at,
    _source_file,
    _loaded_at
from deduplicated
where row_num = 1
