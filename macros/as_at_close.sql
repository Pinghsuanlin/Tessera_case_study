{% macro as_at_close(snapshot_alias, calendar_alias) %}
{#- Picks the snapshot version Finance saw when it closed the month.
    Months closed before the snapshot started have no version "at close", so they use the
    snapshot's first run (the day-1 state) instead: the best record available, flagged is_pre_snapshot. -#}
{%- set as_of -%}
greatest({{ calendar_alias }}.closed_at::timestamp, (select min(dbt_valid_from) from {{ ref('snp_mrr_monthly') }}))
{%- endset -%}
{{ snapshot_alias }}.dbt_valid_from <= {{ as_of }}
      and {{ as_of }} < coalesce({{ snapshot_alias }}.dbt_valid_to, '9999-12-31'::timestamp)
{%- endmacro %}
