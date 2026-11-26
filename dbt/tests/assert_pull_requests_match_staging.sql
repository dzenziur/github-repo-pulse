-- Reconciliation: fct_pull_requests has one row for every pull request seen in staging.
-- Fails (returns a row) when the merge-based incremental load misses or duplicates a pull request.

with totals as (

    select
        (select count(distinct pull_request_id) from {{ ref('stg_gh__pull_request_events') }}) as staged_pull_requests,
        (select count(*) from {{ ref('fct_pull_requests') }}) as fact_pull_requests

)

select staged_pull_requests, fact_pull_requests
from totals
where staged_pull_requests is distinct from fact_pull_requests
