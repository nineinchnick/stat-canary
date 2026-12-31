---
title: Canary Radar
---

```js
import {zScoreChart, sparkline} from "./components/charts.js";
import {formatChange, formatNumber, formatPeriod, formatPeriodText, formatValue, changeUnit, isNumber, withDates} from "./components/format.js";
import {cyclePhase, headlineLeadingIndicator, isInformationTechnology, polandAiAdoption} from "./components/selectors.js";
import {radarTakeaways, zScoreExample} from "./components/insights.js";
import {indicatorLabel, sectorOfSeries, uniqueSeriesLabels} from "./components/labels.js";
import {countryName, domainName, sourceName} from "./components/theme.js";
import {dataTable, provenance, statusBadge, takeaways, tile, zScoreCell} from "./components/ui.js";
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

<div>${takeaways("What the canary sees right now", radarTakeaways({regimes, adoption, labor, macro}))}</div>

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
  <h3>Latest change in a year, compared with the same series in 2019-2024, in standard deviations. ${selected.length > chartLimit ? `The ${charted.length} largest deviations of ${selected.length} series.` : `${charted.length} scored series.`}</h3>
  <p class="reading"><strong>How to read this chart.</strong> Each dot is one series, and 0 is its usual pace. Inside the shaded band (-1.5 to +1.5), the change is ordinary. Past a dashed line (-2 or +2), it is a breakout. A dot at -2.7 moves far more slowly, or falls far faster, than usual. A dot at +2.0 does the opposite. Color shows direction, not good or bad.</p>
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
