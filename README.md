# Tessera certified NRR (Make take-home)

The write-up is in `Tessera_NRR_submission.pdf`. This repo holds the dbt code behind section 3.

## Flow

`mrr_monthly` (source) -> `snp_mrr_monthly` (snapshot) -> `fct_nrr_customer` -> `nrr_quarterly` -> `nrr` metric (what the assistant reads)

Side input: `int_enterprise_renewals_open` flags expired contracts still in renewal talks.
See `models/README.md` for each model's grain and the tests.

## Run

Needs dbt-core 1.9+ with dbt-snowflake, and a `profiles.yml` (not in the repo) pointing at a Snowflake schema that has `analytics.mrr_monthly` and `crm.opportunity_history`.

```
dbt deps
dbt seed
dbt snapshot
dbt build
```

## Decisions as config

`pending_renewal_treatment` (D1) and the renewal rule (`open_renewal_stages`, `renewal_grace_days`) are vars in `dbt_project.yml`, so a business decision changes config, not SQL.

## Status

Logic checked in DuckDB on the 7 sample customers: `uv run --with duckdb python analysis/sample_check.py` gives Finance 92.5%, assistant logic 141.9%, this definition 109.6%. The dbt project passes `dbt parse` (dbt 1.12 + dbt-snowflake) but has not been run against Snowflake (no access).
