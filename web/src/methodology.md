---
title: Methodology & SQL
---

```js
import {provenance} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
```

# How the canary works, and where it can be wrong

<p class="standfirst">Trino queries public statistics APIs directly, Iceberg keeps the history, and plain SQL computes every signal. This site only displays the exported results.</p>

${provenance(meta)}

## Three ways to misread this data

<ol>
  <li><strong>Section letters changed meaning in 2026.</strong> Never compare NACE section J, K, L, M, or N across the change without the mapping below.</li>
  <li><strong>GUS sends suppressed values as zero.</strong> The sync stores them as <code>NULL</code>, so a gap in a chart can mean confidentiality, not missing work.</li>
  <li><strong>A robust z-score is not a cause.</strong> It measures how far a series moved from its trimmed pre-COVID + 2024 median using scaled MAD, which removes 2020-2023 distortion when history reaches back to 2015. Newer series fall back to their full available pre-2025 median/MAD.</li>
</ol>

## Architecture

<ol class="flow">
  <li><strong>1. Query</strong>Trino 484 with the <a href="https://github.com/nineinchnick/trino-openapi">trino-openapi</a> 2.5 connector queries all five sources directly in SQL: GUS DBW, BDL, and TranStat, Eurostat JSON-stat, and OECD SDMX-JSON. There are no Python scripts and no CSV staging.</li>
  <li><strong>2. Store</strong>Merges write observations to Iceberg tables with a file metastore. The files sync to S3, so no AWS Glue catalog is needed.</li>
  <li><strong>3. Detect</strong>SQL queries compute growth rates, z-scores, seasonal factors, and crossovers.</li>
  <li><strong>4. Publish</strong>The results are exported as JSON. Observable Framework builds this static site for GitHub Pages, and the browser never calls a statistics API.</li>
</ol>

The store uses `MERGE` because GUS revises published values. A revision updates the old row instead of adding a second one.

## Signals

<div class="prose-table">

| Signal              | Definition                                                                                          |
| ------------------- | --------------------------------------------------------------------------------------------------- |
| YoY                 | Percent change on the same period a year earlier. Rates and shares use percentage points.           |
| Z-score             | Latest metric minus baseline median, divided by scaled MAD (`1.4826 * MAD`, floored at `0.15 pp` / `0.5%`). Baseline trims out 2020-2023 shocks when 2015-2019 + 2024 has at least 12 periods. CPI and GDP YoY rates are scored on their level rather than second-differenced. |
| Watch               | Robust z-score of at least 1.5 in either direction.                                                 |
| Breakout            | Robust z-score of at least 2.0 in either direction.                                                 |
| Flagged             | How many of the last three periods passed the watch threshold in the same direction as the latest reading. |
| YoY vs 6 periods ago | Latest YoY minus the YoY six periods earlier. Quarterly series count quarters.                     |
| 3M SAAR             | Seasonally adjusted 3-month average against the previous 3-month average, raised to an annual rate. Rates use pp x 4. |
| Spread              | 3M SAAR minus 12M YoY. Positive means acceleration, and negative means deceleration.                |

</div>

The scanner needs a full baseline. A series that starts late has no z-score and appears as "no baseline".

## SQL queries

Every number on this site comes from a query in the repository: **[github.com/nineinchnick/stat-canary/tree/main/sql](https://github.com/nineinchnick/stat-canary/tree/main/sql)**.

<div class="prose-table">

| Page                                     | Exported files & SQL                                                                                                                                                                                                                                |
| ---------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [Canary Radar](./)                       | [`07-divergences.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/07-divergences.sql), [`01-regime-shift-scanner.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/01-regime-shift-scanner.sql), [`00-meta.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/00-meta.sql) |
| [Software & Nearshoring](./software-economics) | [`08-software-economics.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/08-software-economics.sql) |
| [Labor Flows & Cohorts](./labor-micro)   | [`09-labor-micro.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/09-labor-micro.sql) |
| [Concrete, Freight & Power](./physical-economy) | [`10-physical-spillovers.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/10-physical-spillovers.sql), [`11-coasean-firm.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/11-coasean-firm.sql) |
| [Major Economies](./global)              | [`06-global-macro.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/06-global-macro.sql)                                                                                                                                              |
| [AI & Labor Shift](./ai-labor)           | [`02-ai-adoption.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/02-ai-adoption.sql), [`03-labor-sectors.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/03-labor-sectors.sql)                                    |
| [Inflections & Real Economy](./momentum) | [`04-seasonal-momentum.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/04-seasonal-momentum.sql)                                                                                                                                    |
| [Poland Regional Pulse](./regions)       | [`05-regional-pulse.sql`](https://github.com/nineinchnick/stat-canary/blob/main/sql/05-regional-pulse.sql)                                                                                                                                          |

</div>

## Data caveats

### NACE Rev. 2 to Rev. 2.1

In 2026, GUS moved vacancies, the Labour Force Survey, AI use, and wages by division to PKD 2025, the Polish version of NACE Rev. 2.1. The same letter now covers different activities.

<div class="prose-table">

| Activity                                             | NACE Rev. 2 | NACE Rev. 2.1 |
| ---------------------------------------------------- | ----------- | ------------- |
| Publishing, broadcasting, content production         | J (part)    | J             |
| Telecoms, computer programming, IT services          | J (part)    | K             |
| Finance and insurance                                | K           | L             |
| Real estate                                          | L           | M             |
| Professional, scientific, and technical activities   | M           | N             |
| Administrative and support services                  | N           | O             |

</div>

Every row stores its letter, its classification version, and a harmonized sector group. Queries compare groups, not letters. The groups are approximate, because some activities also moved between sections.

### Suppressed values in DBW

DBW returns `0.0` with `id-brak-wartosci = 38` when a value is suppressed. Loading that zero as data would create false crashes, so the sync converts it to `NULL`.

```sql run=false
CASE WHEN id_brak_wartosci = 38 THEN NULL ELSE wartosc END
```

### Zero-based pages in DBW

DBW numbers pages from 0, and `page-count` is the index of the last page. A `page-count` of 2 means three pages: 0, 1, and 2. The patched specs configure `trino-openapi` 2.5 with `pageStart: 0` and `lastPagePath` so multi-page scans start at page 0 and include the final page automatically.

### Year-to-date totals

DBW publishes housing starts, building permits, and software spending as totals since January. A monthly or quarterly flow is the difference between two consecutive periods in the same year. Comparing raw totals within a year only shows the calendar.

## GUS request budget

The project calls GUS without an API key, so history fills in over several scheduled runs. Until the backfill completes, some charts have few points and some series have no baseline.

<div class="prose-table">

| Window     | Anonymous | Registered key |
| ---------- | --------- | -------------- |
| 1 second   | 5         | 10             |
| 15 minutes | 100       | 500            |
| 12 hours   | 1,000     | 5,000          |
| 7 days     | 10,000    | 50,000         |

</div>

The connector paces requests at 0.4 requests per second while each scheduled run caps DBW to 3 batches (at most ~36 calls every 3 hours), staying safely inside both the 15-minute and 12-hour anonymous windows. DBW needs one request per variable, section, year, and period. BDL returns all years of a variable in one request, so it is the cheaper source for regional history.

## Sources

- [Statistics Poland DBW](https://dbw.stat.gov.pl/), the knowledge databases API
- [Statistics Poland BDL](https://bdl.stat.gov.pl/), the Local Data Bank
- [TranStat](https://api-transtat.stat.gov.pl/apidocs/index.html), experimental transport statistics
- [Eurostat](https://ec.europa.eu/eurostat/), including `jvs_q_r21`, `isoc_e_aits`, `isoc_ai_iaiu`, `lfsq_egan22d`, `lfsi_long_q`, `lfsq_urgaed`, `lfsq_egais`, `sts_rb_q`, `sts_sepr_m`, `sts_setu_m`, `sts_sepp_q`, `sts_cobp_q`, `bop_c6_q`, `namq_10_an6`, `nrg_cb_em`, `nrg_cb_pem`, `migr_asytpsm`, `tour_occ_nim`, and `isoc_eb_ai`
- [OECD Data Explorer](https://data-explorer.oecd.org/), including composite leading indicators
