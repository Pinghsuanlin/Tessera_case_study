# How the certified NRR is built

Each model answers one question, so when a number looks wrong you can see which step caused it.

| Model | Layer · materialization | One row per | Answers |
|---|---|---|---|
| `analytics.mrr_monthly` | Source, rebuilt nightly (not changed before the board lock) | customer, month, motion | What is each customer paying, per motion? |
| `snp_mrr_monthly` (`snapshots/`) | Snapshot (SCD2), `hard_deletes = invalidate` | version of each source row, with `dbt_valid_from` / `dbt_valid_to` | What did the table say when Finance closed each month? |
| `int_enterprise_renewals_open` | Intermediate · view | customer with an expired contract and an open renewal, per closed month | Which renewals are still in negotiation (RevOps' rule, decision D1)? |
| `fct_nrr_customer` | Mart · table | quarter-end, customer in the starting cohort | Start MRR, end MRR, movement type and flags. The `nrr` semantic model reads it |
| `nrr_quarterly` | Mart · table | closed quarter-end | The board number, with its bridge and disclosures |
| `nrr` metric | Semantic layer | — | What the assistant is allowed to answer. Must equal `nrr_quarterly.nrr` (test) |

Inside `fct_nrr_customer`, the `month_end` step reads the snapshot as at each close date (`macros/as_at_close.sql`; months closed before the snapshot started use its first run and are flagged `is_pre_snapshot`) and adds the motions into one total per customer, so a motion switch isn't counted as churn and a customer paying for both motions isn't counted twice.

## Tests

| On | Test | Severity |
|---|---|---|
| `mrr_monthly` (source) | unique (customer, month, motion); motion in (self_service, enterprise); MRR ≥ 0 | error |
| snapshot vs source | closed months unchanged since close (`assert_closed_months_unchanged`) | warn |
| `fct_nrr_customer` | unique (quarter, customer); base > 0; movement type in accepted values; flags not null; unit tests on C-1 to C-7 and on months closed before the snapshot started | error |
| `fct_nrr_customer` vs snapshot | cohort base MRR = all positive MRR at the base date (`assert_cohort_total_matches_snapshot`) | error |
| snapshot vs Finance | MRR × 12 within 0.5% of Finance's reported ARR (`assert_arr_reconciles_to_finance`) | warn |
| `nrr_quarterly` | bridge reconciles; GRR ≤ NRR; NRR within 70–140% (warn); certified value unchanged (`assert_certified_nrr_unchanged`) | error |
| `nrr` metric vs `nrr_quarterly` | exact match (`assert_metric_matches_nrr_quarterly`) | error |

Rule: error when the output would be wrong, warn when someone needs to look.

`models/utilities/metricflow_time_spine` is the daily calendar the semantic layer requires; it holds no business logic.

No staging layer yet: the source is a single clean table. When `mrr_monthly` itself is rebuilt as dbt models (after the lock), staging comes first.
