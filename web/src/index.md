---
title: Canary Radar
---

```js
import {zScoreChart, sparkline} from "./components/charts.js";
import {formatChange, formatNumber, formatPeriod, formatPeriodText, formatValue, changeUnit, isNumber, withDates} from "./components/format.js";
import {cyclePhase, headlineLeadingIndicator, isInformationTechnology, polandAiAdoption} from "./components/selectors.js";
import {countryName, domainName, sourceName} from "./components/theme.js";
import {dataTable, provenance, statusBadge, tile, zScoreCell} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const regimes = FileAttachment("data/regime_scanner.json").json();
const adoption = FileAttachment("data/ai_adoption.json").json();
const labor = FileAttachment("data/labor_sectors.json").json().then(withDates);
const macro = FileAttachment("data/global_macro.json").json().then(withDates);
```

# Which public statistics have left their normal range?

<p class="standfirst">The radar compares every tracked series with its own 2019-2024 history. It flags the ones that now move unusually fast or unusually slowly.</p>

${provenance(meta)}

```js
const breakouts = regimes.filter((row) => row.status.startsWith("BREAKOUT"));
const watches = regimes.filter((row) => row.status.startsWith("WATCH"));
const aiAdoption = polandAiAdoption(adoption);
const itWages = labor
  .filter((row) => row.country_code === "POL" && row.indicator_code === "avg_gross_wage" && isInformationTechnology(row) && isNumber(row.yoy_pct))
  .sort((a, b) => a.date - b.date);
const itWage = itWages.at(-1);
const leading = headlineLeadingIndicator(macro);
const leadingLatest = leading.at(-1);
```

<div class="tiles">
  ${tile({
    label: "Active breakouts",
    value: breakouts.length,
    note: `${breakouts.filter((row) => row.status.endsWith("HIGH")).length} high, ${breakouts.filter((row) => row.status.endsWith("LOW")).length} low. ${watches.length} on watch.`
  })}
  ${tile({
    label: "Latest period",
    value: formatPeriodText(meta[0]?.latest_period),
    note: "Newest observation in any source"
  })}
  ${tile({
    label: "Series tracked",
    value: formatNumber(meta[0]?.series_count, 0),
    note: `${formatNumber(meta[0]?.observation_count, 0)} observations, ${formatNumber(meta[0]?.country_count, 0)} countries`
  })}
  ${tile({
    label: "Polish enterprises using AI",
    value: formatValue(aiAdoption?.ai_pct, "pct"),
    note: aiAdoption ? `${aiAdoption.year}, all sectors` : "Not loaded yet"
  })}
  ${tile({
    label: "Poland IT/Comms wage, YoY",
    value: formatChange(itWage?.yoy_pct),
    note: itWage ? `${formatValue(itWage.value, itWage.unit)} in ${formatPeriod(itWage.date, itWage.frequency)}` : "Not loaded yet",
    chart: sparkline(itWages.slice(-24), {y: "yoy_pct"})
  })}
  ${tile({
    label: `${leadingLatest ? countryName(leadingLatest.country_code) : "OECD"} leading indicator`,
    value: formatNumber(leadingLatest?.value, 1),
    note: leadingLatest ? `${cyclePhase(leading) ?? "Phase unknown"} in ${formatPeriod(leadingLatest.date)}. Trend is 100.` : "Not loaded yet",
    chart: sparkline(leading.slice(-24))
  })}
</div>

## Regime-shift scanner

```js
const searchInput = Inputs.search(regimes, {label: "Search", placeholder: "Indicator, country, sector"});
const countryInput = Inputs.select([null, ...new Set(regimes.map((row) => row.country_code))].sort((a, b) => (a === null ? -1 : b === null ? 1 : countryName(a).localeCompare(countryName(b)))), {label: "Country", format: (code) => (code === null ? "All countries" : countryName(code))});
const domainInput = Inputs.select([null, ...[...new Set(regimes.map((row) => row.domain))].sort()], {label: "Domain", format: (domain) => (domain === null ? "All domains" : domainName(domain))});
const statusInput = Inputs.checkbox(["Breakout", "Watch", "Normal"], {label: "Status", value: ["Breakout", "Watch", "Normal"]});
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
const scannerRows = selected.map((row) => ({
  ...row,
  country: countryName(row.country_code),
  domain_name: domainName(row.domain),
  source: sourceName(row.source_api),
  z_rank: Math.abs(row.z_score ?? 0)
})).sort((a, b) => b.z_rank - a.z_rank);
const changeFormat = (value, i, rows) => formatChange(value, changeUnit(rows[i].unit));
```

<div class="card">
  <h2>Distance from normal</h2>
  <h3>3-month average YoY change against the 2019-2024 baseline. ${selected.length > chartLimit ? `The ${chartLimit} largest deviations of ${selected.length} series.` : `${charted.length} scored series.`} Dashed lines mark the watch (1.5) and breakout (2) thresholds. Red means above baseline and blue means below, not good or bad.</h3>
  <div class="chart">${resize((width) => zScoreChart(charted, {width, name: (row) => `${row.indicator_name} · ${row.country_code}`}))}</div>
</div>

<div class="card">
  <h2>All series in this slice</h2>
  <h3>Click a column header to sort. Rates change in percentage points (pp), and everything else changes in percent.</h3>
  ${dataTable(scannerRows, {
    columns: ["status", "z_score", "indicator_name", "country", "latest_period", "latest_value", "yoy_latest", "yoy_3m", "accel_6m", "baseline_mean", "yoy_6m", "streak_months", "domain_name", "source"],
    header: {
      status: "Status", z_score: "Z-score", indicator_name: "Indicator", country: "Country", domain_name: "Domain", latest_period: "Period", latest_value: "Latest",
      yoy_latest: "YoY", yoy_3m: "YoY, 3M avg", yoy_6m: "YoY, 6M avg", accel_6m: "6M accel.", baseline_mean: "Baseline", streak_months: "Streak", source: "Source"
    },
    align: {z_score: "left", latest_value: "right"},
    format: {
      status: statusBadge,
      z_score: zScoreCell,
      latest_period: formatPeriodText,
      latest_value: (value, i, rows) => formatValue(value, rows[i].unit),
      yoy_latest: changeFormat,
      yoy_3m: changeFormat,
      yoy_6m: changeFormat,
      accel_6m: (value) => formatChange(value, "pp"),
      baseline_mean: changeFormat,
      streak_months: (value) => (isNumber(value) ? `${value} mo` : "–")
    }
  })}
</div>

A breakout says that a series is unusual, not why. Check the [methodology](./methodology) before reading a flag as an effect of AI: classification changes and short histories also move z-scores.
