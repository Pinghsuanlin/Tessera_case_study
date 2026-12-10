-- ERROR: the assistant (nrr metric = sum(nrr_end_mrr_usd) / sum(base_mrr_usd) on fct_nrr_customer)
-- must give exactly the number on the Finance dashboard (nrr_quarterly).
with metric as (
    select period_end, div0(sum(nrr_end_mrr_usd), sum(base_mrr_usd)) as nrr_metric
    from {{ ref('fct_nrr_customer') }}
    group by 1
)
select q.period_end, q.nrr, m.nrr_metric
from {{ ref('nrr_quarterly') }} as q
full outer join metric as m on m.period_end = q.period_end
where q.nrr is null or m.nrr_metric is null or abs(q.nrr - m.nrr_metric) > 0.000001
