---
title: Canary Radar
---

```js
import {zScoreChart} from "./components/charts.js";
import {formatChange, formatPeriod, formatValue, changeUnit, isNumber, withDates} from "./components/format.js";
import {radarTakeaways, zScoreExample} from "./components/insights.js";
import {indicatorLabel, sectorOfSeries, uniqueSeriesLabels} from "./components/labels.js";
import {countryName, domainName, sourceName} from "./components/theme.js";
import {canaryCard, coverageStrip, dataTable, provenance, statusBadge, takeaways, zScoreCell} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const divergences = FileAttachment("data/divergences.json").json();
const regimes = FileAttachment("data/regime_scanner.json").json();
const adoption = FileAttachment("data/ai_adoption.json").json();
const labor = FileAttachment("data/labor_sectors.json").json().then(withDates);
const macro = FileAttachment("data/global_macro.json").json().then(withDates);
```

# Early signals in public economic and AI-era labor data

<p class="standfirst">Eight live cross-source checks compare Polish and European programming productivity, hiring flows, office permits, AI depth, and real activity against their benchmarks. Null findings and counter-evidence stay on the front page alongside real divergences.</p>

${provenance(meta)}

## Canary divergence board

<div class="canary-grid">${divergences.map(canaryCard)}</div>

<div>${takeaways("Additional radar checks", radarTakeaways({regimes, adoption, labor, macro}))}</div>

## Regime-shift scanner

```js
const seriesLabels = uniqueSeriesLabels(regimes);
const scanned = regimes.map((row) => ({
  ...row,
  label: seriesLabels.get(row.series_id),
  indicator: indicatorLabel(row),
  sector: sectorOfSeries(row),
  country: countryName(row.country_code),
  domain_name: domainName(row.domain),
  source: sourceName(row.source_api)
}));
const searchInput = Inputs.search(scanned, {label: "Search", placeholder: "Indicator, country, sector"});
const countryInput = Inputs.select([null, ...new Set(regimes.map((row) => row.country_code))].sort((a, b) => (a === null ? -1 : b === null ? 1 : countryName(a).localeCompare(countryName(b)))), {label: "Country", format: (code) => (code === null ? "All countries" : countryName(code))});
const domainInput = Inputs.select([null, ...[...new Set(regimes.map((row) => row.domain))].sort()], {label: "Domain", format: (domain) => (domain === null ? "All domains" : domainName(domain))});
const statusInput = Inputs.checkbox(["Breakout", "Watch", "Normal", "No baseline", "Stale"], {label: "Status", value: ["Breakout", "Watch", "Normal"]});
const found = Generators.input(searchInput);
const country = Generators.input(countryInput);
const domain = Generators.input(domainInput);
const statuses = Generators.input(statusInput);
```

<div class="filters">${searchInput}${countryInput}${domainInput}${statusInput}</div>

```js
const selected = found.filter((row) =>
  (country === null || row.country_code === country) &&
  (domain === null || row.domain === domain) &&
  statuses.some((status) => row.status.startsWith(status.toUpperCase()))
);
const chartLimit = 30;
const charted = selected
  .filter((row) => isNumber(row.z_score))
  .sort((a, b) => Math.abs(b.z_score) - Math.abs(a.z_score))
  .slice(0, chartLimit);
const scannerRows = d3.sort(selected, (row) => -Math.abs(row.z_score ?? 0));
const example = zScoreExample(regimes);
const changeFormat = (value, i, rows) => formatChange(value, changeUnit(rows[i].unit));
```

<div class="card">
  <h2>Distance from normal</h2>
  <h3>Latest reading compared with each series's trimmed median/MAD baseline (2015-2019 + 2024, excluding 2020-2023 shocks where history allows). ${selected.length > chartLimit ? `The ${charted.length} largest deviations of ${selected.length} series.` : `${charted.length} scored series.`}</h3>
  <p class="reading"><strong>How to read this chart.</strong> Each dot is one series, and 0 is its usual pace. Inside the shaded band (-1.5 to +1.5), the change is ordinary. Past a dashed line (-2 or +2), it is a breakout. Stale series (&gt;6 months behind) and short-history series without a baseline are hidden by default; toggle them in the filter bar above.</p>
  ${example ? html`<p class="reading"><strong>Example.</strong> ${example}</p>` : ""}
  <div class="chart">${resize((width) => zScoreChart(charted, {width, name: (row) => row.label}))}</div>
</div>

<div class="card">
  <h2>All series in this slice</h2>
  <h3>Click a column header to sort. Rates change in percentage points (pp), and everything else changes in percent. "Last 3" and "last 6" count months for monthly series and quarters for quarterly ones. "Flagged" counts how many of the last three periods passed the watch threshold.</h3>
  ${dataTable(scannerRows, {
    columns: ["status", "z_score", "indicator", "sector", "country", "latest_period", "latest_value", "yoy_latest", "yoy_3m", "accel_6m", "baseline_mean", "yoy_6m", "streak_months", "domain_name", "source"],
    header: {
      status: "Status", z_score: "Z-score", indicator: "Indicator", sector: "Sector", country: "Country", domain_name: "Domain", latest_period: "Period", latest_value: "Latest",
      yoy_latest: "YoY", yoy_3m: "YoY, last 3", yoy_6m: "YoY, last 6", accel_6m: "YoY vs 6 periods ago", baseline_mean: "Usual YoY", streak_months: "Flagged", source: "Source"
    },
    align: {z_score: "left", latest_value: "right"},
    format: {
      status: statusBadge,
      z_score: zScoreCell,
      sector: (value) => value ?? "",
      latest_period: (value, i, rows) => formatPeriod(new Date(value), rows[i].frequency),
      latest_value: (value, i, rows) => formatValue(value, rows[i].unit),
      yoy_latest: changeFormat,
      yoy_3m: changeFormat,
      yoy_6m: changeFormat,
      accel_6m: (value) => formatChange(value, "pp"),
      baseline_mean: changeFormat,
      streak_months: (value) => (isNumber(value) ? `${value} of 3` : "–")
    }
  })}
</div>

A breakout says that a series is unusual, not why. Check the [methodology](./methodology) before reading a flag as an effect of AI: classification changes and short histories also move z-scores.

${coverageStrip(meta)}
