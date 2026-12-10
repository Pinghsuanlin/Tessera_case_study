{{ config(materialized = 'table') }}
-- Grain: one row per (quarter-end, customer in that quarter's starting cohort).
-- Every certified NRR figure can be traced to these rows. Definition: section 2 of Tessera_NRR_submission.pdf

with periods as (   -- closed calendar quarter-ends and their base month 12 months earlier
    select
        month_end                                 as period_end,
        last_day(dateadd(month, -12, month_end))  as base_month_end
    from {{ ref('month_close_calendar') }}
    where closed_at is not null
      and month(month_end) in (3, 6, 9, 12)
),

month_end as (      -- one row per customer per closed month, figures as at close
                    -- (day-1 state for months closed before the snapshot started: macros/as_at_close.sql)
    select
        s.customer_id,
        s.month_end,
        min(c.closed_at)                                                 as closed_at,
        sum(s.mrr_usd)                                                   as mrr,   -- one total per customer
        nullif(listagg(distinct iff(s.mrr_usd > 0, s.motion, null), ',')
            within group (order by iff(s.mrr_usd > 0, s.motion, null)), '')  as motions   -- '' (no paid motion, e.g. free plan) -> null
    from {{ ref('snp_mrr_monthly') }} as s
    inner join {{ ref('month_close_calendar') }} as c
        on c.month_end = s.month_end
    where c.closed_at is not null
      and {{ as_at_close('s', 'c') }}
    group by 1, 2
),

base as (           -- cohort: paying at the base date. New and returning customers (C-7) never enter
    select
        p.period_end,
        p.base_month_end,
        m.customer_id,
        m.mrr      as base_mrr,
        m.motions  as base_motions,
        -- base month closed before the snapshot started: read from the day-1 state, not as at close
        m.closed_at::timestamp < (select min(dbt_valid_from) from {{ ref('snp_mrr_monthly') }})  as is_pre_snapshot
    from periods as p
    inner join month_end as m
        on m.month_end = p.base_month_end
    where m.mrr > 0
),

joined as (
    select
        b.*,
        e.customer_id is not null        as has_row_at_end,
        coalesce(e.mrr, 0)               as end_mrr,           -- no row = $0 (C-2, C-4)
        e.motions                        as end_motions,
        r.customer_id is not null        as is_renewal_pending -- C-4 (RevOps' rule, decision D1)
    from base as b
    left join month_end as e
        on  e.customer_id = b.customer_id
        and e.month_end   = b.period_end
    left join {{ ref('int_enterprise_renewals_open') }} as r
        on  r.customer_id = b.customer_id
        and r.as_of_date  = b.period_end
)

select
    period_end,
    base_month_end,
    customer_id,
    base_mrr                                                    as base_mrr_usd,
    end_mrr                                                     as end_mrr_usd,
    case
        when end_mrr = 0        then 'churn'
        when end_mrr > base_mrr then 'expansion'                -- C-1, C-3, C-5
        when end_mrr < base_mrr then 'contraction'
        else 'flat'
    end                                                         as movement_type,
    has_row_at_end and end_mrr = 0                              as is_free_only,       -- C-6: logo kept
    is_renewal_pending,
    is_pre_snapshot,
    base_motions <> coalesce(end_motions, base_motions)        as has_motion_change,  -- C-3
    -- Decision D1 (CFO). Default 'zero': an expired contract counts as $0 until it signs.
    case
        when is_renewal_pending and '{{ var("pending_renewal_treatment", "zero") }}' = 'prior_mrr'
        then base_mrr
        else end_mrr
    end                                                         as nrr_end_mrr_usd,
    '{{ var("nrr_definition_version") }}'                       as definition_version
from joined
