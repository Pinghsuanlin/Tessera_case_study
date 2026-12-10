-- WARN: a closed month in mrr_monthly no longer matches what the snapshot held when Finance closed it
-- (late CRM edit, backdated renewal, FX rerun). The board number doesn't move; a person decides
-- whether it's a real correction worth restating, with the CFO's approval.
{{ config(severity = 'warn') }}
with at_close as (
    select s.customer_id, s.month_end, sum(s.mrr_usd) as mrr_at_close
    from {{ ref('snp_mrr_monthly') }} as s
    inner join {{ ref('month_close_calendar') }} as c on c.month_end = s.month_end
    where c.closed_at is not null
      and c.closed_at >= s.dbt_valid_from
      and c.closed_at <  coalesce(s.dbt_valid_to, '9999-12-31'::timestamp)
    group by 1, 2
),
today as (
    select customer_id, month_end, sum(mrr_usd) as mrr_today
    from {{ source('analytics', 'mrr_monthly') }}
    where month_end in (select month_end from {{ ref('month_close_calendar') }} where closed_at is not null)
    group by 1, 2
)
select coalesce(a.customer_id, t.customer_id) as customer_id,
       coalesce(a.month_end, t.month_end)     as month_end,
       a.mrr_at_close, t.mrr_today
from at_close as a
full outer join today as t on t.customer_id = a.customer_id and t.month_end = a.month_end
where abs(coalesce(a.mrr_at_close, 0) - coalesce(t.mrr_today, 0)) > 0.01
