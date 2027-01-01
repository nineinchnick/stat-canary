---
title: Inflections & Real Economy
---

```js
import {crossoverChart, trendChart} from "./components/charts.js";
import {changeUnit, formatChange, formatNumber, formatPeriod, formatValue, isNumber, latestBy, unitName, withDates} from "./components/format.js";
import {abbr, plainGuide, refLink, referencesSection} from "./components/glossary.js";
import {momentumTakeaways} from "./components/insights.js";
import {uniqueSeriesLabels} from "./components/labels.js";
import {sourceName} from "./components/theme.js";
import {chartData, dataTable, provenance, signalBadge, takeaways} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const momentum = FileAttachment("data/momentum.json").json().then(withDates);
```

# Turning points before the annual rate shows them

<p class="standfirst">A year-on-year rate adds up twelve months of change, so it turns late. The 3-month annualized rate reacts faster. When it crosses the annual rate, momentum has changed direction.</p>

${provenance(meta)}

<div>${takeaways("Key takeaways", momentumTakeaways(momentum))}</div>

## Momentum crossover

Think of driving. The **12-month change (${abbr("YoY")})** is your average speed over the last year. The **3-month annualized change (${abbr("SAAR")})** is your speed now, expressed as a yearly pace. When you brake, the current speed falls at once, but the average takes months to follow. The 3-month line therefore usually turns 3-6 months before the 12-month line, and the point where the two lines cross is the early signal.

${plainGuide("In plain English: seasonal adjustment & why crossovers are noisy", [
  {lead: "What 'seasonally adjusted' means:", text: "Many real-world numbers jump every Christmas or dip every winter. Seasonal adjustment strips out those predictable calendar swings so a January drop is not mistaken for a recession."},
  {lead: "What 'Spread' means in the table:", text: "Spread = 3M SAAR minus 12M YoY (in pp). Positive spread means momentum is speeding up; negative spread means it is slowing down."},
  {lead: "Why unemployment polarity flips:", text: "For factory output or trucks, speeding up is good news. For unemployment, speeding up means more people are out of work, so the labels flip to 'Worsening' and 'Improving'."}
])}

```js
const seriesNames = uniqueSeriesLabels(d3.sort(momentum, (row) => row.country_code !== "POL"));
const seriesInput = Inputs.select([...seriesNames.keys()], {label: "Indicator", format: (id) => seriesNames.get(id)});
const windowInput = Inputs.radio(new Map([["2 years", 24], ["3 years", 36], ["All", null]]), {label: "Window", value: null});
const seriesId = Generators.input(seriesInput);
const monthsShown = Generators.input(windowInput);
```

<div class="filters">${seriesInput}${windowInput}</div>

```js
const fullSeries = d3.sort(momentum.filter((row) => row.series_id === seriesId), (row) => row.date);
const shown = monthsShown === null ? fullSeries : fullSeries.slice(-monthsShown);
const current = fullSeries.at(-1);
const changeSuffix = changeUnit(current?.unit);
const typicalSpread = d3.median(fullSeries, (row) => (isNumber(row.spread_3m_vs_12m) ? Math.abs(row.spread_3m_vs_12m) : undefined));
const levels = shown.flatMap((row) => [{...row, kind: "Published", level: row.value}, {...row, kind: "Seasonally adjusted", level: row.sa_value}]);
```

<div class="card">
  <h2>${seriesNames.get(seriesId) ?? "Momentum"} ${current ? signalBadge(current.inflection_signal) : ""}</h2>
  <h3>${current ? `${formatPeriod(current.date)}: 3-month annualized ${formatChange(current.saar_3m, changeSuffix)}, 12-month ${formatChange(current.yoy_12m, changeSuffix)}, spread ${formatChange(current.spread_3m_vs_12m, "pp")}.` : "No series loaded yet."}</h3>
  <p class="reading"><strong>How to read.</strong> Red shading means acceleration: the 3-month line is above the 12-month line. Blue shading means deceleration. A dot marks each crossover, in the color of the new direction. Red is good news for output, but bad news for unemployment.</p>
  ${typicalSpread > 15 ? html`<p class="reading"><strong>Noisy series.</strong> The two lines are typically ${formatNumber(typicalSpread, 0)} pp apart here, so single crossovers mean little. Rely on the 12-month line.</p>` : ""}
  ${resize((width) => crossoverChart(shown, {width, changeSuffix}))}
</div>

<div class="card">
  <h2>The level behind the rates</h2>
  <h3>${current ? unitName(current.unit) || "Count" : ""}</h3>
  <p class="reading"><strong>How to read.</strong> Use this chart to check the size of a move. A dramatic crossover above can be a small wiggle here. The seasonally adjusted line removes the usual calendar pattern.</p>
  ${resize((width) => trendChart(levels, {
    width,
    height: 260,
    y: "level",
    series: (row) => row.kind,
    color: (kind) => (kind === "Published" ? "var(--context)" : "var(--canary)"),
    isFocus: (kind) => kind !== "Published",
    formatY: (value, row) => formatValue(value, row.unit)
  }))}
  ${chartData(shown, {
    columns: ["period_date", "value", "sa_value", "saar_3m", "yoy_12m", "spread_3m_vs_12m", "inflection_signal"],
    header: {period_date: "Period", value: "Published", sa_value: "Seasonally adjusted", saar_3m: "3M SAAR", yoy_12m: "12M YoY", spread_3m_vs_12m: "Spread", inflection_signal: "Signal"},
    format: {
      period_date: (value, i, rows) => formatPeriod(rows[i].date),
      value: (value) => formatNumber(value),
      sa_value: (value) => formatNumber(value),
      saar_3m: (value) => formatChange(value, changeSuffix),
      yoy_12m: (value) => formatChange(value, changeSuffix),
      spread_3m_vs_12m: (value) => formatChange(value, "pp"),
      inflection_signal: signalBadge
    },
    filename: "stat-canary-momentum"
  })}
</div>

The annualized rate is noisy. Treat one crossover as a prompt to look, and two or three months on the same side as a signal. A strike, a holiday shift, or a revision can produce a single crossing.

## Signal board

```js
const latestSignals = d3.sort([...latestBy(momentum, (row) => row.series_id).values()], (row) => -Math.abs(row.spread_3m_vs_12m ?? 0))
  .map((row) => ({...row, series_name: seriesNames.get(row.series_id), source: sourceName(row.source_api)}));
const boardInput = Inputs.search(latestSignals, {label: "Search signals", placeholder: "Indicator, signal, source"});
const boardRows = Generators.input(boardInput);
```

<div class="filters">${boardInput}</div>

<div class="card">
  <h2>Every series, latest month</h2>
  <h3>Largest gap between short-term and annual momentum first. Click a header to sort.</h3>
  <p class="reading"><strong>How to read.</strong> "Early downturn" means that the 3-month change is negative while the 12-month change is not; "Early recovery" is the opposite. For unemployment, labels invert polarity so a rising rate is labeled "Early worsening" or "Worsening" and a falling rate is "Early improvement" or "Improving".</p>
  ${dataTable(boardRows, {
    columns: ["series_name", "inflection_signal", "period_date", "saar_3m", "yoy_12m", "spread_3m_vs_12m", "value", "source"],
    header: {series_name: "Indicator", inflection_signal: "Signal", period_date: "Period", saar_3m: "3M SAAR", yoy_12m: "12M YoY", spread_3m_vs_12m: "Spread", value: "Latest", source: "Source"},
    format: {
      inflection_signal: signalBadge,
      period_date: (value, i, rows) => formatPeriod(rows[i].date),
      saar_3m: (value, i, rows) => formatChange(value, changeUnit(rows[i].unit)),
      yoy_12m: (value, i, rows) => formatChange(value, changeUnit(rows[i].unit)),
      spread_3m_vs_12m: (value) => formatChange(value, "pp"),
      value: (value, i, rows) => formatValue(value, rows[i].unit)
    }
  })}
</div>

## Trucks, ports, and factories

Freight is a fast check on the physical economy. Goods must move before anyone reports output or sales. **Heavy trucks (over 12 tonnes)** carry most factory inputs and finished goods, so their number reacts quickly to orders. **Port cargo** shows foreign trade and bulk goods such as fuel, coal, and grain, but a few large ships can swing one month. ${refLink("TranStat")} derives both from ${abbr("e-TOLL")} and vessel-tracking systems, and labels them experimental.

```js
const isIndustrialProduction = (row) => /ind.*prod|sold_prod/i.test(row.indicator_code) || /industrial production/i.test(row.indicator_name);
const realEconomy = momentum.filter((row) => row.source_api === "transtat" || isIndustrialProduction(row));
const realPalette = ["var(--canary)", "var(--blue)", "var(--aqua)"];
const realSeries = [...new Set(d3.sort(realEconomy, (row) => row.source_api !== "transtat", (row) => row.country_code !== "POL").map((row) => row.series_id))];
const realColors = new Map(realSeries.map((id, i) => [id, realPalette[i] ?? "var(--context)"]));
const realInput = Inputs.checkbox(realSeries, {label: "Series", value: realSeries.slice(0, 3), format: (id) => seriesNames.get(id)});
const realSelection = Generators.input(realInput);
```

<div class="filters">${realInput}</div>

```js
const adjusted = (row) => row.sa_value ?? row.value;
const realRows = realEconomy.filter((row) => realSelection.includes(row.series_id) && isNumber(adjusted(row)));
const commonStart = d3.max(d3.rollup(realRows, (rows) => d3.min(rows, (row) => row.date), (row) => row.series_id).values());
const indexed = d3.groups(d3.sort(realRows.filter((row) => row.date >= commonStart), (row) => row.date), (row) => row.series_id)
  .flatMap(([, rows]) => {
    const base = d3.mean(rows.slice(0, 12), adjusted);
    return rows.map((row) => ({...row, index: (adjusted(row) / base) * 100}));
  });
```

<div class="card">
  <h2>Physical activity, indexed</h2>
  <h3>Seasonally adjusted, first 12 common months = 100${commonStart ? `, starting ${formatPeriod(commonStart)}` : ""}</h3>
  <p class="reading"><strong>How to read.</strong> At 105, activity is 5% above the starting year. If trucks and output move together, the signal is solid. If trucks turn first, watch whether output follows in the next months.</p>
  ${resize((width) => trendChart(indexed, {
    width,
    height: 380,
    y: "index",
    series: (row) => row.series_id,
    name: (id) => seriesNames.get(id),
    color: (id) => realColors.get(id),
    reference: {value: 100, label: ""},
    channels: {"12M YoY": (row) => formatChange(row.yoy_12m)}
  }))}
  ${chartData(indexed, {
    columns: ["indicator_name", "period_date", "value", "index", "saar_3m", "yoy_12m"],
    header: {indicator_name: "Series", period_date: "Period", value: "Published", index: "Index", saar_3m: "3M SAAR", yoy_12m: "12M YoY"},
    format: {
      period_date: (value, i, rows) => formatPeriod(rows[i].date),
      value: (value, i, rows) => formatValue(value, rows[i].unit),
      index: (value) => formatNumber(value),
      saar_3m: (value) => formatChange(value),
      yoy_12m: (value) => formatChange(value)
    },
    filename: "stat-canary-real-economy"
  })}
</div>

${referencesSection(["SAAR", "YoY", "pp", "TranStat", "e-TOLL", "sts_inpr_m", "OECD"])}
