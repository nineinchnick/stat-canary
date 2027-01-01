# stat-canary

Early trend detection over public statistics from **Statistics Poland (GUS)**, **Eurostat**, **OECD**, **ECB**, **NBP**, **PSE**, **US BLS**, **UK ONS**, **World Bank**, **US Treasury**, and **dane.gov.pl**—built with **Trino**, **trino-openapi**, a Glue-free file-based **Apache Iceberg** warehouse synced to S3, and **Observable Framework** published on GitHub Pages.

Live dashboard: **https://nineinchnick.github.io/stat-canary/**

## Architecture

1. **Keyless public ingestion (`.github/workflows/sync.yml`)**:
   - **GUS DBW, BDL, and TranStat**: queried directly in SQL through [`trino-openapi`](https://github.com/nineinchnick/trino-openapi) (`v2.5`) using merge-patched OpenAPI 3.0 specs in `sync/specs/` with native zero-based pagination (`pageStart: 0`, `lastPagePath`).
   - **Eurostat, OECD & ECB**: queried directly in pure Trino SQL through `trino-openapi` (`v2.5`) over Eurostat JSON-stat 2.0 (`sync/specs/patched/eurostat.json`), OECD SDMX-JSON (`sync/specs/patched/oecd.json`), and ECB SDMX-JSON (`sync/specs/patched/ecb.json`)—no Python scripts or CSV staging needed.
   - **Whole-economy keyless feeds**: **NBP** (full Table A FX & gold), **PSE** (full daily Polish KSE grid load, fuel mix & RCE power prices), **US BLS v1** (payrolls, JOLTS, wages, CPI), **UK ONS** (monthly GDP & CPIH), **World Bank Data360** (WDI macro), **US Treasury Fiscal Data** (rates, debt, Monthly Treasury Statement), and **dane.gov.pl** (Ministry of Finance recurring tables).
   - **Anonymous rate-limit discipline**: DBW syncs in bounded `(variable, section, year)` batches (`SYNC_MAX_BATCHES=3`) every 3 hours, backfilling historical years automatically while staying safely inside GUS's anonymous quotas (`5/1s`, `100/15m`, `1,000/12h`, `10,000/7d`).
2. **Glue-free Iceberg on S3 (`bin/s3-sync.sh`)**:
   - Uses Trino's local file-based Iceberg metastore (`catalog/lakehouse.properties`) synced to `s3://stat-canary-428825817873/iceberg/` via GitHub OIDC (`arn:aws:iam::428825817873:role/stat-canary-github`).
3. **Minimal-dependency interactive reports (`.github/workflows/reports.yml`)**:
   - Trino SQL queries in `sql/` compute regime-shift z-scores, seasonal 3M SAAR momentum inflections, AI/labor sectoral shifts, regional diffusion, and major-economy macro series, exporting compact JSON arrays to `web/src/data/`.
   - `web/` uses only `@observablehq/framework` (`package.json`) to build a fast static site (~2.3 MB) with client-side filtering, search, sorting, and Observable Plot charts—deployed directly to GitHub Pages.

## Local usage

```bash
# 1. Pull existing Iceberg warehouse from S3 (optional on fresh local run)
./bin/s3-sync.sh pull

# 2. Start Trino 484 with Iceberg + all 13 keyless OpenAPI catalogs
./bin/run-trino.sh dbw bdl transtat eurostat oecd ecb nbp pse bls ons worldbank treasury dane

# 3. Run incremental SQL-only sync (caps DBW to 3 batches for anonymous quota safety)
SYNC_STEPS_DIR=sync/gus SYNC_MAX_BATCHES=3 ./bin/sync.sh

# 4. Export JSON report datasets and preview the Observable Framework site
./bin/export-reports.sh
cd web && npm ci && npm run dev
```

## Key 2026 statistical caveats handled in SQL

- **NACE Rev. 2 -> Rev. 2.1 (PKD 2025)**: New 2026 DBW tables (AI adoption `1658/1942`, vacancies `426/2197`) shift IT/telecoms from section `J` to `K`, finance from `K` to `L`, and professional services from `M` to `N`. `observations` tracks `classification_version` and harmonized `sector_group` explicitly.
- **DBW suppressed values**: DBW returns `0.0` with `id-brak-wartosci = 38` for confidential cells; `06-dbw_data/02-fetch_batch.sql` normalizes these to `NULL`.
- **DBW zero-based pagination**: DBW numbers pages from `0` and reports the inclusive last page index in `page-count`; `sync/specs/patched/dbw.json` and `bdl.json` configure `trino-openapi` `v2.5` with `pageStart: 0` and `lastPagePath` so queries paginate automatically without manual page filters.
