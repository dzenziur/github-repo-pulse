-- Pull request health per repository over the loaded window.
-- Repositories with fewer than var min_pull_requests pull requests are left out.
--
-- merge_rate = merged / (merged + closed without merging). Pull requests that are still open
-- or of unknown state are not counted, because their outcome is not known yet.
-- median_hours_to_merge uses only pull requests opened and merged inside the window.

with pull_requests as (

    select * from {{ ref('fct_pull_requests') }}

),

per_repo as (

    select
        repo_id,
        count(*) as pull_requests,
        count(*) filter (where state = 'merged') as merged,
        count(*) filter (where state = 'closed') as closed_unmerged,
        count(*) filter (where state = 'open') as still_open,
        median(hours_to_merge) as median_hours_to_merge
    from pull_requests
    group by repo_id
    having count(*) >= {{ var('min_pull_requests') }}

)

select
    per_repo.repo_id,
    dim_repo.repo_name,
    dim_repo.is_tracked,
    per_repo.pull_requests,
    per_repo.merged,
    per_repo.closed_unmerged,
    per_repo.still_open,
    round(per_repo.merged * 1.0 / nullif(per_repo.merged + per_repo.closed_unmerged, 0), 3) as merge_rate,
    round(per_repo.median_hours_to_merge, 2) as median_hours_to_merge
from per_repo
inner join {{ ref('dim_repo') }} as dim_repo
    on per_repo.repo_id = dim_repo.repo_id
