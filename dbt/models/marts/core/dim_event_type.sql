-- Event type dimension, kept in the event_types seed.

select
    event_type,
    event_group,
    description as event_description
from {{ ref('event_types') }}
