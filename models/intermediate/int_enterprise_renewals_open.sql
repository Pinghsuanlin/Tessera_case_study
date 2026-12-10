-- One row per enterprise customer whose contract had expired at a closed month-end
-- while a renewal opportunity was open in the CRM.
-- The definition of "open renewal" (which stages, max days since the contract expired) is owned by RevOps (decision D1).
-- Assumption: the CRM opportunity table exposes type, stage, contract_end_date and history.

with month_ends as (
    select month_end as as_of_date
    from {{ ref('month_close_calendar') }}
    where closed_at is not null
)

select distinct
    o.customer_id,
    me.as_of_date,
    o.expected_mrr_usd
from {{ source('crm', 'opportunity_history') }} as o
inner join month_ends as me
    on  o.valid_from <= me.as_of_date
    and (o.valid_to > me.as_of_date or o.valid_to is null)        -- stage AS OF that date, not today
where o.opportunity_type = 'renewal'
  and o.stage in ({{ "'" ~ var('open_renewal_stages') | join("','") ~ "'" }})
  and o.previous_contract_end_date <  me.as_of_date
  and o.previous_contract_end_date >= dateadd(day, -{{ var('renewal_grace_days') }}, me.as_of_date)
