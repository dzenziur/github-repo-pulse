-- The repositories that got the most stars in each hour, with their rank and how far the
-- rank moved compared with the previous hour.
--
-- Ranks are computed for every repository with stars, and only then cut to the top
-- (var top_n). That way a repository that was 35th in the previous hour still gets a
-- correct rank change when it enters the top in the next one.

with stars as (

    select
        repo_id,
        event_hour,
        star_events
    from {{ ref('fct_repo_activity_hourly') }}
    where star_events > 0

),

ranked as (

    select
        repo_id,
        event_hour,
        star_events,
        rank() over (
            partition by event_hour
            order by star_events desc
        ) as star_rank
    from stars

),

with_previous as (

    select
        *,
        lag(star_rank) over (partition by repo_id order by event_hour) as previous_rank,
        lag(event_hour) over (partition by repo_id order by event_hour) as previous_hour
    from ranked

)

select
    with_previous.event_hour,
    with_previous.star_rank,
    with_previous.repo_id,
    dim_repo.repo_name,
    dim_repo.is_tracked,
    with_previous.star_events,
    -- Positive means the repository moved up. Null when it had no stars in the previous hour.
    case
        when with_previous.previous_hour = with_previous.event_hour - interval 1 hour
            then with_previous.previous_rank - with_previous.star_rank
    end as rank_change
from with_previous
inner join {{ ref('dim_repo') }} as dim_repo
    on with_previous.repo_id = dim_repo.repo_id
where with_previous.star_rank <= {{ var('top_n') }}
