-- ERROR: adding motions into one total per customer must neither lose nor double-count MRR.
-- The cohort's base MRR in fct_nrr_customer must equal all positive MRR in the snapshot at the base date.
with snapshot_total as (
    select s.month_end, sum(s.mrr_usd) as total_mrr
    from {{ ref('snp_mrr_monthly') }} as s
    inner join {{ ref('month_close_calendar') }} as c on c.month_end = s.month_end
    where c.closed_at >= s.dbt_valid_from
      and c.closed_at <  coalesce(s.dbt_valid_to, '9999-12-31'::timestamp)
      and s.mrr_usd > 0
    group by 1
)
select f.base_month_end, sum(f.base_mrr_usd) as cohort_base_mrr, max(t.total_mrr) as snapshot_mrr
from {{ ref('fct_nrr_customer') }} as f
inner join snapshot_total as t on t.month_end = f.base_month_end
group by f.period_end, f.base_month_end
having abs(sum(f.base_mrr_usd) - max(t.total_mrr)) > 0.01
