-- Calendar dimension. The range comes from the calendar_start / calendar_end variables
-- in dbt_project.yml (end date is exclusive).

with spine as (

    {{ dbt_utils.date_spine(
        datepart='day',
        start_date="cast('" ~ var('calendar_start') ~ "' as date)",
        end_date="cast('" ~ var('calendar_end') ~ "' as date)"
    ) }}

)

select
    cast(date_day as date) as date_day,
    year(date_day) as year_number,
    month(date_day) as month_number,
    day(date_day) as day_of_month,
    isodow(date_day) as iso_day_of_week,
    dayname(date_day) as day_name,
    isodow(date_day) in (6, 7) as is_weekend,
    cast(date_trunc('week', date_day) as date) as week_start_date
from spine
