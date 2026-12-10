{% snapshot snp_mrr_monthly %}
{{ config(
    target_schema = 'snapshots',
    unique_key    = "customer_id || '|' || to_char(month_end) || '|' || motion",
    strategy      = 'check',
    check_cols    = ['mrr_usd'],
    hard_deletes  = 'invalidate'
) }}
-- SCD2 history of mrr_monthly: every version of each (customer, month, motion) row,
-- with dbt_valid_from / dbt_valid_to. Lets us read any month as it was when Finance closed it.
-- hard_deletes = 'invalidate': if the nightly rebuild drops a row, the old version is closed, not lost.
-- Runs nightly, right after the mrr_monthly job.
--
-- History only starts at the first run. Before that first run, take a one-off clone of
-- mrr_monthly (Snowflake: create table ... clone) and load it as the initial version,
-- with dbt_valid_from = the clone date. Months closed before that date can't be recovered
-- as they were reported; they are flagged when compared with past board packs.
select
    customer_id,
    month_end,
    motion,
    mrr_usd
from {{ source('analytics', 'mrr_monthly') }}
{% endsnapshot %}
