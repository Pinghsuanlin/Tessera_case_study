-- WARN: MRR x 12 at a closed month should be within 0.5% of the ARR on Finance's dashboard (~$182M).
-- Finance's figure is rounded and built elsewhere, so an exact match isn't expected.
-- A bigger gap usually means an FX or customer-ID mapping error that would make the NRR base wrong.
{{ config(severity = 'warn') }}
with at_close as (
    select s.month_end, sum(s.mrr_usd) as mrr
    from {{ ref('snp_mrr_monthly') }} as s
    inner join {{ ref('month_close_calendar') }} as c on c.month_end = s.month_end
    where c.closed_at >= s.dbt_valid_from
      and c.closed_at <  coalesce(s.dbt_valid_to, '9999-12-31'::timestamp)
    group by 1
)
select a.month_end, a.mrr * 12 as arr_usd, r.reported_arr_usd
from at_close as a
inner join {{ ref('finance_reported_arr') }} as r on r.month_end = a.month_end
where abs(a.mrr * 12 / r.reported_arr_usd - 1) > 0.005
