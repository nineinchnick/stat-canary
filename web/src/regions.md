---
title: Poland Regional Pulse
---

```js
import {rankedBars, trendChart} from "./components/charts.js";
import {changeUnit, formatChange, formatNumber, formatPeriod, formatValue, isNumber, latestBy, unitName, withDates} from "./components/format.js";
import {chartData, dataTable, legend, provenance, tile} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const regions = FileAttachment("data/regions.json").json().then(withDates);
```

# Do Poland's tech hubs still set the pace?

<p class="standfirst">Mazowieckie, Małopolskie, Dolnośląskie, and Pomorskie contain Warsaw, Kraków, Wrocław, and the Tricity. If demand for IT work shifts, these four voivodeships are the first place to look.</p>

${provenance(meta)}

```js
const indicatorNames = new Map(regions.map((row) => [row.indicator_code, row.indicator_name]));
const indicatorInput = Inputs.select([...indicatorNames.keys()], {label: "Indicator", format: (code) => indicatorNames.get(code)});
const measureInput = Inputs.radio(new Map([["Change in a year", "yoy_pct"], ["Gap to median", "spread_vs_poland_pp"], ["Level", "value"]]), {label: "Measure", value: "yoy_pct"});
const clusterInput = Inputs.radio(["All 16", "Tech hubs", "Rest of Poland"], {label: "Voivodeships", value: "All 16"});
const highlightInput = Inputs.select([null, ...[...new Set(regions.map((row) => row.region_name))].sort((a, b) => a.localeCompare(b, "pl"))], {label: "Highlight", format: (name) => name ?? "None"});
const indicator = Generators.input(indicatorInput);
const measure = Generators.input(measureInput);
const cluster = Generators.input(clusterInput);
const highlight = Generators.input(highlightInput);
```

<div class="filters">${indicatorInput}${measureInput}${clusterInput}${highlightInput}</div>

```js
const indicatorRows = regions.filter((row) => row.indicator_code === indicator);
const visible = indicatorRows.filter((row) => cluster === "All 16" || row.is_tech_hub === (cluster === "Tech hubs"));
const latestDate = d3.max(indicatorRows, (row) => row.date);
const latestRows = [...latestBy(visible.filter((row) => isNumber(row.value)), (row) => row.region_code).values()];
const latestNational = [...latestBy(indicatorRows, (row) => row.region_code).values()].filter((row) => isNumber(row.yoy_pct));
const hubGrowth = d3.mean(latestNational.filter((row) => row.is_tech_hub), (row) => row.yoy_pct);
const restGrowth = d3.mean(latestNational.filter((row) => !row.is_tech_hub), (row) => row.yoy_pct);
const hubGap = isNumber(hubGrowth) && isNumber(restGrowth) ? hubGrowth - restGrowth : undefined;
const fastest = d3.greatest(latestNational, (row) => row.yoy_pct);
const medianGrowth = latestNational.find((row) => +row.date === +latestDate)?.national_median_yoy;
const hubs = new Set(regions.filter((row) => row.is_tech_hub).map((row) => row.region_name));
const regionColor = (name) => (name === highlight ? "var(--blue)" : hubs.has(name) ? "var(--canary)" : "var(--context)");
const changeSuffix = changeUnit(indicatorRows[0]?.unit);
const formatMeasure = (value) => (measure === "value" ? formatValue(value, indicatorRows[0]?.unit) : formatChange(value, measure === "yoy_pct" ? changeSuffix : "pp"));
const measureTitle = {yoy_pct: "Change on a year earlier", spread_vs_poland_pp: "Growth minus the median voivodeship, percentage points", value: `Level, ${unitName(indicatorRows[0]?.unit)}`}[measure];
const regionLegend = [{name: "Tech hub", color: "var(--canary)"}, {name: "Rest of Poland", color: "var(--context)"}, ...(highlight ? [{name: highlight, color: "var(--blue)"}] : [])];
```

<div class="tiles">
  ${tile({label: "Tech hubs, average growth", value: formatChange(hubGrowth, changeSuffix), note: latestDate ? `Simple average of 4, ${formatPeriod(latestDate)}` : "Not loaded yet"})}
  ${tile({label: "Rest of Poland, average growth", value: formatChange(restGrowth, changeSuffix), note: "Simple average of 12"})}
  ${tile({label: "Hub gap", value: formatChange(hubGap, "pp"), note: hubGap === undefined ? "Not loaded yet" : hubGap >= 0 ? "Hubs are growing faster" : "Hubs are growing more slowly"})}
  ${tile({label: "Fastest voivodeship", value: formatChange(fastest?.yoy_pct, changeSuffix), note: fastest?.region_name ?? "Not loaded yet"})}
</div>

## Trajectory and ranking

<div class="grid grid-cols-2">
  <div class="card">
    <h2>${indicatorNames.get(indicator) ?? "Regional indicator"}</h2>
    <h3>${measureTitle}</h3>
    ${legend(regionLegend)}
    ${resize((width) => trendChart(visible, {
      width,
      height: 470,
      y: measure,
      series: (row) => row.region_name,
      color: regionColor,
      isFocus: (name) => hubs.has(name) || name === highlight,
      isLabelled: (name) => hubs.has(name) || name === highlight,
      showsLegend: false,
      emptyHint: measure === "value" ? undefined : "Growth needs the same period a year earlier, which may not be loaded yet. Try the Level measure.",
      connectGaps: true,
      reference: measure === "spread_vs_poland_pp" ? {value: 0, label: "Median voivodeship"} : undefined,
      formatY: formatMeasure
    }))}
  </div>
  <div class="card">
    <h2>Latest ranking${latestDate ? `, ${formatPeriod(latestDate)}` : ""}</h2>
    <h3>${measureTitle}</h3>
    ${legend(regionLegend)}
    <div class="chart">${resize((width) => rankedBars(latestRows, {
      width,
      y: "region_name",
      x: measure,
      color: (row) => regionColor(row.region_name),
      formatX: formatMeasure,
      reference: measure === "yoy_pct" && isNumber(medianGrowth) ? {value: medianGrowth, label: `Median ${formatChange(medianGrowth, changeSuffix)}`} : undefined,
      channels: {Period: (row) => formatPeriod(row.date)}
    }))}</div>
  </div>
</div>

## All readings

```js
const tableRows = visible
  .map((row) => ({...row, cluster: row.is_tech_hub ? "Tech hub" : "Rest of Poland"}))
  .sort((a, b) => b.date - a.date || (b.yoy_pct ?? -Infinity) - (a.yoy_pct ?? -Infinity));
const searchInput = Inputs.search(tableRows, {label: "Search readings", placeholder: "Voivodeship, year, cluster"});
const foundRows = Generators.input(searchInput);
```

<div class="filters">${searchInput}</div>

<div class="card">
  <h2>Voivodeship by period</h2>
  <h3>Newest first, then fastest growth. Click a header to sort.</h3>
  ${dataTable(foundRows, {
    columns: ["region_name", "cluster", "period_date", "value", "yoy_pct", "national_median_yoy", "spread_vs_poland_pp"],
    header: {region_name: "Voivodeship", cluster: "Cluster", period_date: "Period", value: "Value", yoy_pct: "Change in a year", national_median_yoy: "Median change", spread_vs_poland_pp: "Gap to median"},
    format: {
      period_date: (value, i, rows) => formatPeriod(rows[i].date),
      value: (value, i, rows) => formatValue(value, rows[i].unit),
      yoy_pct: (value) => formatChange(value, changeSuffix),
      national_median_yoy: (value) => formatChange(value, changeSuffix),
      spread_vs_poland_pp: (value) => formatChange(value, "pp")
    }
  })}
</div>

GUS BDL publishes each calendar month of a wage series as a separate variable, so some months can arrive before others during the backfill. Growth always compares the same month in two years.
