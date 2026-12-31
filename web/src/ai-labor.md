---
title: AI & Labor Shift
---

```js
import {rankedBars, trendChart} from "./components/charts.js";
import {changeUnit, formatChange, formatPeriod, formatValue, isNumber, unitName, withDates} from "./components/format.js";
import {aiLaborTakeaways} from "./components/insights.js";
import {sectorLabel} from "./components/labels.js";
import {aiTypes, isInformationTechnology, isManufacturing, isTotalEntity, isTotalSector, latestYear} from "./components/selectors.js";
import {countryName, sectorGroups, sourceName} from "./components/theme.js";
import {chartData, legend, provenance, takeaways} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const adoption = FileAttachment("data/ai_adoption.json").json();
const labor = FileAttachment("data/labor_sectors.json").json().then(withDates);
```

# Who uses AI, and does hiring change there first?

<p class="standfirst">AI adoption by sector, next to wages and vacancies in the same parts of the economy. The page shows both sides and leaves the causal claim to you.</p>

${provenance(meta)}

<div>${takeaways("Key takeaways", aiLaborTakeaways({adoption, labor}))}</div>

## The pattern to look for

The **AI-leverage signature**, also called seniorization, has three parts in the same sector:

1. **Heavy AI adoption.** Many firms in the sector use AI.
2. **Falling vacancies.** Firms post fewer jobs, and junior roles go first.
3. **Resilient wages.** Pay holds up, because firms keep and reward senior staff who direct the AI.

One part alone means little. In an ordinary downturn, vacancies and wage growth both weaken. In a boom, both rise. Falling vacancies with firm wages are the unusual combination. Average pay also rises when junior jobs disappear, so a higher average does not prove that anyone got a raise.

## Enterprise AI adoption

```js
const types = aiTypes(adoption);
const typeInput = Inputs.select(types, {label: "AI technology"});
const comparedInput = Inputs.select(
  [...new Map(adoption.filter((row) => row.scope === "eu_country" && row.entity_code !== "POL").map((row) => [row.entity_code, row.entity_name]))]
    .sort(([, a], [, b]) => a.localeCompare(b))
    .map(([code]) => code),
  {label: "Compare Poland with", value: "EU27", format: (code) => adoption.find((row) => row.entity_code === code && row.scope === "eu_country").entity_name}
);
const type = Generators.input(typeInput);
const compared = Generators.input(comparedInput);
```

<div class="filters">${typeInput}${comparedInput}</div>

```js
const adoptionOfType = adoption.filter((row) => row.ai_type === type);
const allSectorRows = adoptionOfType.filter((row) => row.scope === "poland_sector");
const sectorYear = latestYear(allSectorRows);
const sectorRows = allSectorRows.filter((row) => row.year === sectorYear);
const overall = sectorRows.find(isTotalEntity);
const europe = adoptionOfType
  .filter((row) => row.scope === "eu_country")
  .map((row) => ({...row, date: new Date(Date.UTC(row.year, 0)), frequency: "A"}));
const europeNames = new Map(europe.map((row) => [row.entity_code, row.entity_name]));
const europeFocus = new Map([["POL", "var(--canary)"], [compared, "var(--blue)"]]);
const adoptionColumns = {
  columns: ["entity_name", "entity_code", "year", "ai_pct", "ai_type", "source_api"],
  header: {entity_name: "Name", entity_code: "Code", year: "Year", ai_pct: "Share", ai_type: "Technology", source_api: "Source"},
  format: {year: String, ai_pct: (value) => formatValue(value, "pct"), source_api: sourceName}
};
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Poland by sector${sectorRows.length ? `, ${sectorYear}` : ""}</h2>
    <h3>Share of enterprises using AI, percent. Sections follow NACE Rev. 2.1. Source: GUS DBW.</h3>
    <p class="reading"><strong>How to read.</strong> Bars beyond the dashed line use AI more than the average firm. In this 2026 classification, K means IT and telecoms. In older data, K means finance and J means IT, so match names, not letters.</p>
    <div class="chart">${resize((width) => rankedBars(sectorRows, {
      width,
      y: "entity_name",
      x: "ai_pct",
      color: (row) => (isTotalEntity(row) ? "var(--reference)" : "var(--canary)"),
      formatX: (value) => formatValue(value, "pct"),
      reference: overall && {value: overall.ai_pct, label: `Overall ${formatValue(overall.ai_pct, "pct")}`},
      channels: {Section: "entity_code"}
    }))}</div>
    ${chartData(sectorRows, {...adoptionColumns, filename: "stat-canary-ai-poland-sectors"})}
  </div>
  <div class="card">
    <h2>EU trajectory</h2>
    <h3>Share of enterprises using AI, percent. Gray lines are the other EU countries. Source: Eurostat isoc_eb_ai.</h3>
    <p class="reading"><strong>How to read.</strong> A steeper line means faster adoption. If the distance between two lines grows, the country behind is falling further behind.</p>
    ${resize((width) => trendChart(europe, {
      width,
      height: 420,
      y: "ai_pct",
      series: (row) => row.entity_code,
      name: (code) => europeNames.get(code),
      color: (code) => europeFocus.get(code) ?? "var(--context)",
      isFocus: (code) => europeFocus.has(code),
      isLabelled: (code) => europeFocus.has(code),
      frequency: "A",
      connectGaps: true,
      formatY: (value) => formatValue(value, "pct")
    }))}
    ${chartData(europe, {...adoptionColumns, filename: "stat-canary-ai-eu"})}
  </div>
</div>

<div class="callout"><p>Do not chain the two charts. The sector chart uses the national release and NACE Rev. 2.1, while the EU chart uses Eurostat's harmonized survey. A jump between the last Eurostat year and the national figure can come from the source change.</p></div>

## Wages and vacancies in Poland

```js
const nationalLabor = labor.filter((row) => row.source_api === "dbw" && row.country_code === "POL");
const nationalIndicators = new Map(d3.sort(nationalLabor, (row) => row.indicator_code).map((row) => [row.indicator_code, row.indicator_name]));
const nationalInput = Inputs.radio([...nationalIndicators.keys()], {label: "Indicator", value: nationalIndicators.has("avg_gross_wage") ? "avg_gross_wage" : [...nationalIndicators.keys()][0], format: (code) => nationalIndicators.get(code)});
const measureInput = Inputs.radio(new Map([["Change in a year", "yoy_pct"], ["Level", "value"]]), {label: "Measure", value: "yoy_pct"});
const groupsInput = Inputs.checkbox([...sectorGroups.keys()], {label: "Sector groups", value: ["total", "knowledge_ai", "physical_industrial"], format: (group) => sectorGroups.get(group).name});
const nationalIndicator = Generators.input(nationalInput);
const measure = Generators.input(measureInput);
const groups = Generators.input(groupsInput);
```

<div class="filters">${nationalInput}${measureInput}${groupsInput}</div>

```js
const nationalRows = nationalLabor.filter((row) => row.indicator_code === nationalIndicator && groups.includes(row.sector_group));
const sectorKey = (row) => (isTotalSector(row) ? "total" : `${row.classification_version}:${row.sector_code}`);
const sectorsByKey = new Map(nationalRows.map((row) => [sectorKey(row), row]));
const lastPeriod = d3.max(nationalRows, (row) => row.date);
const currentSectors = new Set(nationalRows.filter((row) => +row.date === +lastPeriod).map(sectorKey));
const isRelettered = new Set(nationalRows.map((row) => row.classification_version)).size > 1;
```

<div class="card">
  <h2>${nationalIndicators.get(nationalIndicator) ?? "Wages and vacancies"} by sector</h2>
  <h3>${measure === "value" ? `Level, ${unitName(nationalRows[0]?.unit)}` : "Percent change on the same period a year earlier"}. Color shows the sector group.</h3>
  <p class="reading"><strong>How to read.</strong> Compare the thick lines with the total. If knowledge sectors keep wage growth above the total while their employment or vacancies fall, that is the signature. Switch the indicator above to check each part.</p>
  ${legend(groups.map((group) => sectorGroups.get(group)))}
  ${resize((width) => trendChart(nationalRows, {
    width,
    height: 440,
    y: measure,
    series: sectorKey,
    name: (key) => sectorLabel(sectorsByKey.get(key)),
    color: (key) => sectorGroups.get(sectorsByKey.get(key).sector_group).color,
    isFocus: (key) => ["knowledge_ai", "total"].includes(sectorsByKey.get(key).sector_group),
    isLabelled: (key) => currentSectors.has(key),
    showsLegend: false,
    emptyHint: measure === "value" ? undefined : "Growth needs the same period a year earlier, which may not be loaded yet. Try the Level measure.",
    frequency: nationalRows[0]?.frequency,
    events: isRelettered ? [{date: new Date("2026-01-01"), label: "NACE 2.1 starts"}] : [],
    formatY: (value, row) => (measure === "value" ? formatValue(value, row.unit) : formatChange(value, changeUnit(row.unit))),
    channels: {Section: (row) => `${row.sector_code} (${row.classification_version === "NACE_2_1" ? "Rev. 2.1" : "Rev. 2"})`}
  }))}
  ${chartData(nationalRows, {
    columns: ["sector_name", "sector_code", "classification_version", "period_date", "value", "yoy_pct"],
    header: {sector_name: "Sector", sector_code: "Section", classification_version: "Classification", period_date: "Period", value: "Value", yoy_pct: "Change in a year"},
    format: {
      period_date: (value, i, rows) => formatPeriod(rows[i].date, rows[i].frequency),
      value: (value, i, rows) => formatValue(value, rows[i].unit),
      yoy_pct: (value) => formatChange(value)
    },
    filename: `stat-canary-${nationalIndicator}`
  })}
</div>

<div class="callout"><p><strong>Section letters changed in 2026.</strong> Vacancy and AI tables moved from NACE Rev. 2 to Rev. 2.1. IT and telecoms moved from J to K, finance from K to L, and professional services from M to N. Section J now covers only publishing and broadcasting. The chart breaks lines at the change instead of joining letters that mean different things. See the <a href="./methodology#nace-rev-2-to-rev-2-1">mapping</a>.</p></div>

## Job vacancy rates across Europe

```js
const comparisonSectors = new Map([
  ["it", {name: "IT and telecoms (K)", color: "var(--canary)", matches: isInformationTechnology}],
  ["manufacturing", {name: "Manufacturing (C)", color: "var(--blue)", matches: isManufacturing}],
  ["total", {name: "Total business (B-T)", color: "var(--reference)", matches: isTotalSector}]
]);
const vacancyRates = labor
  .filter((row) => row.source_api === "eurostat" && row.indicator_code === "vacancy_rate" && isNumber(row.value))
  .map((row) => ({...row, comparison: [...comparisonSectors].find(([, sector]) => sector.matches(row))?.[0]}))
  .filter((row) => row.comparison);
const vacancyCountries = [...new Set(vacancyRates.map((row) => row.country_code))];
const vacancyInput = Inputs.checkbox(
  [...["POL", "DEU", "FRA", "CZE", "SWE", "EU27"].filter((code) => vacancyCountries.includes(code)), ...vacancyCountries.filter((code) => !["POL", "DEU", "FRA", "CZE", "SWE", "EU27"].includes(code))],
  {label: "Countries", value: vacancyCountries, format: countryName}
);
const vacancySelection = Generators.input(vacancyInput);
```

<div class="filters">${vacancyInput}</div>

```js
const vacancyDomain = [0, d3.max(vacancyRates, (row) => row.value) ?? 1];
const selectedRates = vacancyRates.filter((row) => vacancySelection.includes(row.country_code));
```

Quarterly job vacancy rate from Eurostat `jvs_q_r21` (NACE Rev. 2.1): vacancies as a percent of all posts, filled and vacant. All panels share one scale, so heights compare across countries.

<p class="reading"><strong>How to read.</strong> When all lines fall together, the whole economy is cooling. When the IT line falls faster than the total, demand for IT staff is weakening on its own.</p>

${legend([...comparisonSectors.values()])}

<div class="grid grid-cols-3">
  ${vacancySelection.map((code) => html`<div class="card">
    <h2>${countryName(code)}</h2>
    ${resize((width) => trendChart(selectedRates.filter((row) => row.country_code === code), {
      width,
      height: 230,
      series: (row) => row.comparison,
      name: (key) => comparisonSectors.get(key).name,
      color: (key) => comparisonSectors.get(key).color,
      isLabelled: () => false,
      yDomain: vacancyDomain,
      frequency: "Q",
      formatY: (value) => formatValue(value, "pct")
    }))}
  </div>`)}
</div>

${chartData(selectedRates, {
  columns: ["country_name", "sector_name", "sector_code", "period_date", "value", "yoy_pct"],
  header: {country_name: "Country", sector_name: "Sector", sector_code: "Section", period_date: "Period", value: "Vacancy rate", yoy_pct: "Change in a year"},
  format: {period_date: (value, i, rows) => formatPeriod(rows[i].date, "Q"), value: (value) => formatValue(value, "pct"), yoy_pct: (value) => formatChange(value, "pp")},
  filename: "stat-canary-vacancy-rates"
})}
