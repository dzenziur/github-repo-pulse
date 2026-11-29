-- The name history must be a clean timeline: every repository has exactly one current row,
-- and the periods of its rows do not overlap. Returns the repositories that break either rule.

with history as (

    select * from {{ ref('snap_repo_names') }}

),

without_one_current_row as (

    select repo_id
    from history
    group by repo_id
    having count(*) filter (where dbt_valid_to is null) <> 1

),

overlapping as (

    select earlier.repo_id
    from history as earlier
    inner join history as later
        on earlier.repo_id = later.repo_id
        and earlier.dbt_scd_id <> later.dbt_scd_id
        and earlier.dbt_valid_from < coalesce(later.dbt_valid_to, timestamp '9999-12-31')
        and later.dbt_valid_from < coalesce(earlier.dbt_valid_to, timestamp '9999-12-31')

)

select repo_id from without_one_current_row
union
select repo_id from overlapping
