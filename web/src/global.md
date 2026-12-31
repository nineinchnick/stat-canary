---
title: Major Economies
---

```js
import {gapChart, trendChart} from "./components/charts.js";
import {formatChange, formatNumber, formatPeriod, formatValue, isNumber, withDates} from "./components/format.js";
import {cyclePhase, latestPerCountry, unemploymentGaps} from "./components/selectors.js";
import {countryCodes, countryColor, countryName, sourceName} from "./components/theme.js";
import {chartData, dataTable, missingNote, provenance} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const macro = FileAttachment("data/global_macro.json").json().then(withDates);
```

# Is Poland turning with the major economies, or on its own?

<p class="standfirst">Poland against the United States, Canada, the United Kingdom, Germany, China, Japan, the EU, and the OECD. Leading indicators come first, and slower confirmation follows.</p>

${provenance(meta)}

```js
const indicators = new Map([
  ["oecd_cli", {name: "Leading indicator (CLI)", title: "OECD composite leading indicator", unit: "Amplitude adjusted, long-term trend = 100. Built to signal turning points early.", reference: {value: 100, label: "Trend = 100"}}],
  ["cpi_yoy", {name: "CPI", title: "Consumer prices", unit: "Percent change on the same month a year earlier"}],
  ["gdp_yoy", {name: "Real GDP", title: "Real gross domestic product", unit: "Percent change on the same quarter a year earlier", reference: {value: 0, label: ""}}],
  ["unemp_total", {name: "Unemployment", title: "Unemployment rate, total", unit: "Percent of the labor force"}],
  ["unemp_youth", {name: "Youth unemployment", title: "Unemployment rate, under 25", unit: "Percent of the labor force under 25"}],
  ["ind_prod", {name: "Industrial production", title: "Industrial production", unit: "Volume index"}]
]);
const available = countryCodes.filter((code) => macro.some((row) => row.country_code === code));
const defaults = ["POL", "USA", "CAN", "GBR", "DEU", "CHN", "JPN", "EU27", "OECD", "G20"].filter((code) => available.includes(code));
const countriesInput = Inputs.checkbox(available, {label: "Countries", value: defaults, format: countryName});
const windowInput = Inputs.radio(new Map([["2 years", 2], ["5 years", 5], ["All", null]]), {label: "Window", value: null});
const countries = Generators.input(countriesInput);
const years = Generators.input(windowInput);
```

<div class="filters">${countriesInput}${windowInput}</div>

```js
const newest = d3.max(macro, (row) => row.date);
const start = years === null || !newest ? new Date(0) : d3.utcYear.offset(newest, -years);
const sliced = macro.filter((row) => countries.includes(row.country_code) && row.date >= start);
const inSlice = (code) => sliced.filter((row) => row.indicator_code === code);
const missingFrom = (rows) => countries.filter((code) => !rows.some((row) => row.country_code === code)).map(countryName);
const countryTrend = (rows, options) => trendChart(rows, {
  series: (row) => row.country_code,
  name: countryName,
  color: countryColor,
  isFocus: (code) => code === "POL",
  ...options
});
const macroColumns = {
  columns: ["country_name", "period_date", "value", "yoy_change", "z_score_vs_pre2025", "source_api"],
  header: {country_name: "Country", period_date: "Period", value: "Value", yoy_change: "Change in a year", z_score_vs_pre2025: "Z-score vs pre-2025", source_api: "Source"},
  format: {
    period_date: (value, i, rows) => formatPeriod(rows[i].date, rows[i].frequency),
    value: (value, i, rows) => formatValue(value, rows[i].unit),
    yoy_change: (value) => formatChange(value, "", 1),
    z_score_vs_pre2025: (value) => formatChange(value, "", 2),
    source_api: sourceName
  }
};
```

## Indicator explorer

```js
const indicatorInput = Inputs.radio([...indicators.keys()], {label: "Indicator", value: "oecd_cli", format: (code) => indicators.get(code).name});
const indicator = Generators.input(indicatorInput);
```

<div class="filters">${indicatorInput}</div>

```js
const explored = inSlice(indicator);
const exploredIndicator = indicators.get(indicator);
```

<div class="card">
  <h2>${exploredIndicator.title}</h2>
  <h3>${exploredIndicator.unit}</h3>
  ${resize((width) => countryTrend(explored, {width, height: 420, reference: exploredIndicator.reference, frequency: explored[0]?.frequency, formatY: (value, row) => formatValue(value, row.unit)}))}
  ${missingNote(missingFrom(explored), exploredIndicator.title)}
  ${chartData(explored, {...macroColumns, filename: `stat-canary-${indicator}`})}
</div>

## Youth unemployment as an entry-level hiring canary

If employers stop hiring juniors first, the gap between under-25 and total unemployment widens before the total rate moves. A wider gap fits that story but does not prove it: school calendars, minimum wages, and demographics move it too.

```js
const gaps = unemploymentGaps(sliced);
const latestGaps = latestPerCountry(gaps);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>The youth gap over time</h2>
    <h3>Under-25 rate minus the total rate, percentage points</h3>
    ${resize((width) => countryTrend(gaps, {width, height: 380, y: "gap", formatY: (value) => formatChange(value, "pp")}))}
    ${missingNote(missingFrom(gaps), "youth unemployment")}
  </div>
  <div class="card">
    <h2>Where young workers stand now</h2>
    <h3>Latest month per country, percent of the labor force. The label is the gap.</h3>
    ${resize((width) => gapChart(latestGaps, {width, name: countryName}))}
  </div>
</div>

${chartData(gaps, {
  columns: ["country_name", "period_date", "total", "youth", "gap"],
  header: {country_name: "Country", period_date: "Period", total: "Total", youth: "Under 25", gap: "Gap"},
  format: {period_date: (value, i, rows) => formatPeriod(rows[i].date), total: (value) => formatValue(value, "pct"), youth: (value) => formatValue(value, "pct"), gap: (value) => formatChange(value, "pp")},
  filename: "stat-canary-youth-gap"
})}

## Prices and growth

```js
const prices = inSlice("cpi_yoy");
const growth = inSlice("gdp_yoy");
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Consumer prices</h2>
    <h3>Monthly, percent change on a year earlier</h3>
    ${resize((width) => countryTrend(prices, {width, height: 380, formatY: (value) => formatValue(value, "pct")}))}
    ${missingNote(missingFrom(prices), "CPI")}
    ${chartData(prices, {...macroColumns, filename: "stat-canary-cpi"})}
  </div>
  <div class="card">
    <h2>Real GDP</h2>
    <h3>Quarterly, percent change on a year earlier</h3>
    ${resize((width) => countryTrend(growth, {width, height: 380, frequency: "Q", reference: {value: 0, label: ""}, formatY: (value) => formatValue(value, "pct")}))}
    ${missingNote(missingFrom(growth), "GDP")}
    ${chartData(growth, {...macroColumns, filename: "stat-canary-gdp"})}
  </div>
</div>

## Country scoreboard

```js
const scoreboard = countries.map((code) => {
  const rows = macro.filter((row) => row.country_code === code);
  const row = {country: countryName(code), periods: {}};
  for (const indicatorCode of indicators.keys()) {
    const latest = d3.greatest(rows.filter((candidate) => candidate.indicator_code === indicatorCode && isNumber(candidate.value)), (candidate) => candidate.date);
    row[indicatorCode] = latest?.value;
    row.periods[indicatorCode] = latest && formatPeriod(latest.date, latest.frequency);
  }
  row.phase = cyclePhase(d3.sort(rows.filter((candidate) => candidate.indicator_code === "oecd_cli"), (candidate) => candidate.date));
  row.gap = latestPerCountry(unemploymentGaps(rows))[0]?.gap;
  return row;
});
const scoreboardInput = Inputs.search(scoreboard, {label: "Search countries", placeholder: "Country or cycle phase"});
const scoreboardRows = Generators.input(scoreboardInput);
```

```js
const reading = (indicatorCode, format) => (value, i, rows) =>
  isNumber(value) ? html`${format(value)} <span class="period">${rows[i].periods[indicatorCode]}</span>` : "–";
const percent = (value) => formatValue(value, "pct");
```

<div class="filters">${scoreboardInput}</div>

<div class="card">
  <h2>Latest reading per indicator</h2>
  <h3>The period follows each value, because release calendars differ by country. Click a header to sort.</h3>
  ${dataTable(scoreboardRows, {
    columns: ["country", "oecd_cli", "phase", "unemp_total", "unemp_youth", "gap", "cpi_yoy", "gdp_yoy", "ind_prod"],
    header: {country: "Country", oecd_cli: "CLI", phase: "Cycle phase", unemp_total: "Unemployment", unemp_youth: "Under 25", gap: "Youth gap", cpi_yoy: "CPI YoY", gdp_yoy: "GDP YoY", ind_prod: "Ind. production"},
    format: {
      oecd_cli: reading("oecd_cli", (value) => formatNumber(value, 2)),
      phase: (value) => value ?? "–",
      unemp_total: reading("unemp_total", percent),
      unemp_youth: reading("unemp_youth", percent),
      gap: (value) => formatChange(value, "pp"),
      cpi_yoy: reading("cpi_yoy", percent),
      gdp_yoy: reading("gdp_yoy", percent),
      ind_prod: reading("ind_prod", (value) => formatNumber(value))
    }
  })}
  <p class="chart-note">Cycle phase: above 100 and rising is expansion, above and falling is downturn, below and falling is slowdown, below and rising is recovery. The direction compares the latest value with three months earlier.</p>
</div>
