{{ config(materialized = 'table') }}
-- Daily calendar the dbt semantic layer (MetricFlow) needs to answer metric queries by date.

with days as (
    {{ dbt.date_spine('day', "to_date('2020-01-01')", "to_date('2030-12-31')") }}
)

select cast(date_day as date) as date_day
from days
