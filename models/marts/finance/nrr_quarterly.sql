{{ config(materialized = 'table') }}
-- Grain: one row per closed quarter-end. The board number is the row for period_end = 2026-09-30.
-- Ships NRR with the bridge and the disclosures, so board footnotes come from the same model.

select
    period_end,
    base_month_end,
    definition_version,
    count(*)                                                              as cohort_customers,
    sum(base_mrr_usd)                                                     as base_mrr_usd,
    sum(nrr_end_mrr_usd)                                                  as retained_mrr_usd,
    div0(sum(nrr_end_mrr_usd), sum(base_mrr_usd))                         as nrr,
    div0(sum(least(nrr_end_mrr_usd, base_mrr_usd)), sum(base_mrr_usd))    as grr,

    -- Disclosures
    sum(iff(is_renewal_pending, base_mrr_usd, 0))                         as pending_renewal_base_mrr_usd,
    div0(sum(iff(is_renewal_pending, base_mrr_usd, nrr_end_mrr_usd)),
         sum(base_mrr_usd))                                               as nrr_if_pending_renewals_sign,
    sum(iff(has_motion_change, end_mrr_usd - base_mrr_usd, 0))            as motion_change_net_mrr_usd,
    count_if(is_free_only)                                                as free_only_customers,

    -- Bridge: base + expansion - contraction - churn = retained
    sum(iff(nrr_end_mrr_usd > base_mrr_usd, nrr_end_mrr_usd - base_mrr_usd, 0))   as expansion_mrr_usd,
    sum(iff(nrr_end_mrr_usd < base_mrr_usd and nrr_end_mrr_usd > 0,
            base_mrr_usd - nrr_end_mrr_usd, 0))                                    as contraction_mrr_usd,
    sum(iff(nrr_end_mrr_usd = 0, base_mrr_usd, 0))                                 as churned_mrr_usd
from {{ ref('fct_nrr_customer') }}
group by period_end, base_month_end, definition_version
