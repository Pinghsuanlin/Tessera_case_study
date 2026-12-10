# Tessera certified NRR

The dbt code behind section 3 of `Tessera_NRR_submission.pdf` (the write-up).

## What it does

1. **`mrr_monthly`** (source): the existing MRR table, rebuilt every night. Left untouched.
2. **`snp_mrr_monthly`** (snapshot): keeps every version of every row, so a month can be read as it was when Finance closed it.
3. **`fct_nrr_customer`**: one row per customer per quarter-end, with start MRR, end MRR, movement type (expansion, contraction, flat, churn) and flags.
4. **`nrr_quarterly`**: the board number per closed quarter, with the bridge (start + expansion − contraction − churn = end).
5. **`nrr` metric** (semantic layer): what the AI assistant reads. A test checks it equals `nrr_quarterly`.

Side input: `int_enterprise_renewals_open` flags expired contracts still in renewal talks (C-4).
Model grains and the full test list: `models/README.md`.

## Result on the 7 sample customers (Snowflake, 10 Dec 2026)

| | Value |
|---|---|
| NRR, Q3 2026 | **109.6%** (15,400 / 14,050) |
| GRR | 76.2% |
| NRR if C-4's pending renewal signs | 131.0% |
| Bridge | 14,050 + 4,700 − 0 − 3,350 = 15,400 |
| `dbt build` | 34 passed, 1 warning, 0 errors |

The one warning is expected: the ARR check compares sample MRR × 12 with Finance's $182M, which a 7-customer sample can't match.
The same 109.6% comes out of a plain DuckDB check: `uv run --with duckdb python analysis/sample_check.py`.

## Two bugs found by running it, both fixed

**1. Q3 came back empty.** The model reads each month as it was at Finance's close. But the snapshot only starts when it is first run, which is after Q3 closed, so there was nothing "as at close" to read.
Fix: for months closed before the snapshot started, use the snapshot's first run instead, and mark those rows `is_pre_snapshot = true` so the board footnote can say so. (`macros/as_at_close.sql`, plus a unit test for this case.)

**2. A free-plan customer counted as switching motion.** C-6 moved to the free plan, so it has no paid motion at the end. On Snowflake, `listagg` of nothing gives an empty string, not null, so the model saw "self_service → (empty)" as a switch.
Fix: treat the empty string as "no motion" (`nullif`). The unit test on C-1 to C-7 caught this; the DuckDB check could not.

## How to run

Needs dbt-core 1.9+ with dbt-snowflake, and a `profiles.yml` (not in the repo) pointing at a database with `analytics.mrr_monthly` and `crm.opportunity_history`.

```
dbt deps
dbt seed
dbt snapshot
dbt build
```

## Business decisions are settings, not code

The CFO's choice on renewals still in negotiation (decision D1) is `pending_renewal_treatment` in `dbt_project.yml`, and RevOps' definition of "in negotiation" is `open_renewal_stages` and `renewal_grace_days`. Changing a decision means changing a setting, not the SQL.

## Files

| Folder | What's in it |
|---|---|
| `snapshots/` | The SCD2 snapshot of `mrr_monthly` |
| `models/` | The NRR models, their tests and unit tests (`schema.yml`), the semantic metric, and the calendar the semantic layer needs (`utilities/`) |
| `macros/` | `as_at_close`: picks the version of each month Finance saw at close |
| `tests/` | Checks across models: closed months unchanged, cohort total, ARR vs Finance, certified value locked, metric = table |
| `seeds/` | Month-close dates, Finance's reported ARR, and certified NRR values (empty until the CFO signs off) |
| `analysis/` | The DuckDB check of the three NRR logics on the sample |
