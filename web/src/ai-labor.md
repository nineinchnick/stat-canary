---
title: AI & Labor Shift
---

```js
import {rankedBars, trendChart} from "./components/charts.js";
import {changeUnit, formatChange, formatNumber, formatPeriod, formatValue, isNumber, unitName, withDates} from "./components/format.js";
import {abbr, plainGuide, refLink, referencesSection} from "./components/glossary.js";
import {aiLaborTakeaways} from "./components/insights.js";
import {sectorLabel} from "./components/labels.js";
import {aiTypes, isInformationTechnology, isManufacturing, isTotalEntity, isTotalSector, latestYear} from "./components/selectors.js";
import {countryName, sectorGroups, sourceName} from "./components/theme.js";
import {chartData, dataTable, legend, provenance, takeaways} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const adoption = FileAttachment("data/ai_adoption.json").json();
const labor = FileAttachment("data/labor_sectors.json").json().then(withDates);
```

# Who uses AI, and does hiring change there first?

<p class="standfirst">Enterprise AI adoption depth, individual ${abbr("GenAI")} uptake, ${abbr("B2B")} contractor headcount, ${abbr("div_62", "division-62")} programming wage skew, and European ${abbr("IT")} job vacancies side by side.</p>

${provenance(meta)}

<div>${takeaways("Key takeaways", aiLaborTakeaways({adoption, labor}))}</div>

${plainGuide("In plain English: why these five views belong together", [
  {lead: "Shallow vs. deep AI use:", text: "Buying one chatbot license counts as 'Any AI'. Tracking firms using 3+ AI technologies (isoc_e_aits) separates real production deployment from casual trials."},
  {lead: "Why LFS vs. GUS payroll matters in Poland:", text: "Poland's monthly enterprise payroll survey only counts employees at companies with 10+ staff, missing tens of thousands of solo B2B software contractors. The household Labour Force Survey (LFS) counts everyone, including B2B contractors."},
  {lead: "Mean vs. median wages:", text: "If AI slows junior hiring while senior engineers keep getting raises, the average (mean) wage pulls further above the middle worker's paycheck (median)."},
  {lead: "Vacancy rate:", text: "The share of all jobs (filled + open) that are currently unfilled and actively advertised. A falling IT vacancy rate alongside flat overall vacancies would signal cooling tech hiring."}
])}

<h2 id="ai-depth">AI adoption depth &amp; individual ${abbr("GenAI")} use</h2>

Headline "any AI" surveys bundle a single chatbot license with multi-system production deployment. Eurostat ${refLink("isoc_e_aits")} separates firms using 1, 2+, and 3+ AI technologies under ${refLink("NACE", "NACE Rev. 2.1")}, while ${refLink("isoc_ai_iaiu")} tracks individual generative AI adoption (including at work).

```js
const depthRows = adoption.filter((row) => row.scope === "eu_ai_depth");
const depthYear = latestYear(depthRows);
const depthTierInput = Inputs.radio(
  ["Any AI (NACE 2.1)", "2+ AI technologies", "3+ AI technologies"],
  {label: "Enterprise AI tier", value: "3+ AI technologies"}
);
const genaiRows = adoption.filter((row) => row.scope === "eu_genai_users");
const genaiYear = latestYear(genaiRows);
const genaiKindInput = Inputs.radio(
  ["GenAI users (all individuals)", "GenAI users (at work)"],
  {label: "Individual GenAI scope", value: "GenAI users (all individuals)"}
);
const depthTier = Generators.input(depthTierInput);
const genaiKind = Generators.input(genaiKindInput);
```

<div class="filters">${depthTierInput}${genaiKindInput}</div>

```js
const depthSlice = depthRows.filter((row) => row.year === depthYear && row.ai_type === depthTier);
const depthEu = depthSlice.find((row) => row.entity_code === "EU27");
const genaiSlice = genaiRows.filter((row) => row.year === genaiYear && row.ai_type === genaiKind);
const genaiEu = genaiSlice.find((row) => row.entity_code === "EU27");
const adoptionColumns = {
  columns: ["entity_name", "entity_code", "year", "ai_pct", "ai_type", "source_api"],
  header: {entity_name: "Name", entity_code: "Code", year: "Year", ai_pct: "Share", ai_type: "Measure", source_api: "Source"},
  format: {year: String, ai_pct: (value) => formatValue(value, "pct"), source_api: sourceName}
};
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>${depthTier}, ${depthYear}</h2>
    <h3>Share of enterprises (10+ staff) in Europe. Source: Eurostat ${refLink("isoc_e_aits")}.</h3>
    <p class="reading"><strong>How to read.</strong> Longer bars mean a higher share of companies using that tier of AI tools. Compare Poland (amber) against the dashed ${abbr("EU27")} benchmark line.</p>
    <div class="chart">${resize((width) => rankedBars(depthSlice, {
      width,
      y: "entity_name",
      x: "ai_pct",
      color: (row) => (row.entity_code === "POL" ? "var(--canary)" : row.entity_code === "EU27" ? "var(--reference)" : "var(--blue)"),
      formatX: (value) => formatValue(value, "pct"),
      reference: depthEu && {value: depthEu.ai_pct, label: `EU27 ${formatValue(depthEu.ai_pct, "pct")}`}
    }))}</div>
    ${chartData(depthSlice, {...adoptionColumns, filename: "stat-canary-ai-depth"})}
  </div>
  <div class="card">
    <h2>${genaiKind}, ${genaiYear}</h2>
    <h3>Share of individuals aged 16-74. Source: Eurostat ${refLink("isoc_ai_iaiu")}.</h3>
    <p class="reading"><strong>How to read.</strong> Toggle above between all personal/school/work use and workplace-only use to see where individuals try AI on their own versus on the job.</p>
    <div class="chart">${resize((width) => rankedBars(genaiSlice, {
      width,
      y: "entity_name",
      x: "ai_pct",
      color: (row) => (row.entity_code === "POL" ? "var(--canary)" : row.entity_code === "EU27" ? "var(--reference)" : "var(--aqua)"),
      formatX: (value) => formatValue(value, "pct"),
      reference: genaiEu && {value: genaiEu.ai_pct, label: `EU27 ${formatValue(genaiEu.ai_pct, "pct")}`}
    }))}</div>
    ${chartData(genaiSlice, {...adoptionColumns, filename: "stat-canary-genai-users"})}
  </div>
</div>

<h2 id="contractor-shift">Poland's contractor shift &amp; ${abbr("IT")} firm formation</h2>

${abbr("GUS")} enterprise payroll covers firms with 10+ employees and misses Poland's large ${abbr("B2B")} software contractor base. Pairing Eurostat's Labour Force Survey (${refLink("lfsq_egan22d")}, division ${abbr("J62")}) with ${abbr("GUS")} enterprise payroll (${abbr("sec_j", "section J")}) and quarterly IT business registrations (${refLink("sts_rb_q")}) exposes both sides.

```js
const contractorCompare = [
  ...labor
    .filter((row) => row.source_api === "eurostat" && row.country_code === "POL" && row.indicator_code === "lfs_emp_nace2d" && row.sector_code === "J62" && isNumber(row.value))
    .map((row) => ({...row, line_key: "LFS J62 total (incl. B2B)"})),
  ...labor
    .filter((row) => row.source_api === "dbw" && row.country_code === "POL" && row.indicator_code === "employment" && row.sector_code === "J" && isNumber(row.value))
    .map((row) => ({...row, line_key: "GUS payroll (section J, 10+ firms)"}))
];
const firmBirths = labor.filter((row) => row.source_api === "eurostat" && row.indicator_code === "firm_registrations" && row.sector_code === "J" && ["POL", "DEU", "EU27"].includes(row.country_code) && isNumber(row.value));
const birthColors = new Map([["POL", "var(--canary)"], ["EU27", "var(--reference)"], ["DEU", "var(--blue)"]]);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Poland ${abbr("IT")} headcount: ${abbr("LFS")} ${abbr("J62")} vs ${abbr("GUS")} payroll</h2>
    <h3>Thousands of workers. ${abbr("LFS")} covers self-employed and ${abbr("B2B")} contractors; payroll covers 10+ employee firms only.</h3>
    <p class="reading"><strong>How to read.</strong> If the amber ${abbr("LFS")} line rises while the blue payroll line stays flat, IT work is shifting toward solo ${abbr("B2B")} contracts or small studios rather than vanishing.</p>
    ${resize((width) => trendChart(contractorCompare, {
      width,
      height: 320,
      y: "value",
      series: (row) => row.line_key,
      name: (key) => key,
      color: (key) => (key.startsWith("LFS") ? "var(--canary)" : "var(--blue)"),
      isFocus: () => true,
      frequency: "Q",
      formatY: (value) => `${formatNumber(value, 0)}k`
    }))}
  </div>
  <div class="card">
    <h2>New ${abbr("IT")} firm registrations (${abbr("sec_j", "section J")})</h2>
    <h3>Seasonally adjusted index, 2021 = 100. Source: Eurostat ${refLink("sts_rb_q")}.</h3>
    <p class="reading"><strong>How to read.</strong> Above 100 means more new IT companies (including solo B2B businesses) are registering each quarter than in 2021; below 100 means fewer.</p>
    ${resize((width) => trendChart(firmBirths, {
      width,
      height: 320,
      y: "value",
      series: (row) => row.country_code,
      name: countryName,
      color: (code) => birthColors.get(code) ?? "var(--context)",
      isFocus: () => true,
      reference: {value: 100, label: "2021 = 100"},
      frequency: "Q",
      formatY: (value) => formatNumber(value, 0)
    }))}
  </div>
</div>

<h2 id="div62-pay-skew">Programming pay skew: mean vs median wages (${abbr("PKD", "PKD 2025")})</h2>

If AI reduces junior payroll hiring while rewarding senior staff, average (**mean**) wages pull further above the middle worker's paycheck (**median**). ${refLink("DBW", "GUS DBW")} publishes monthly national-economy mean (`1713`) and median (`1714`) wages by ${abbr("NACE", "NACE Rev. 2.1")} division across all firms.

```js
const divMeans = labor.filter((row) => row.source_api === "dbw" && row.indicator_code === "nat_mean_wage" && isNumber(row.value));
const divMeds = labor.filter((row) => row.source_api === "dbw" && row.indicator_code === "nat_median_wage" && isNumber(row.value));
const latestDivDate = d3.max(divMeans, (row) => row.date);
const medBySector = new Map(divMeds.filter((row) => +row.date === +latestDivDate).map((row) => [row.sector_code, row.value]));
const divSkewRows = divMeans
  .filter((row) => +row.date === +latestDivDate && isNumber(medBySector.get(row.sector_code)))
  .map((row) => {
    const median = medBySector.get(row.sector_code);
    const ratio = row.value / median;
    return {
      sector_code: row.sector_code,
      sector_name: row.sector_name,
      mean_pln: row.value,
      median_pln: median,
      ratio,
      skew_pct: (ratio - 1) * 100
    };
  })
  .sort((a, b) => b.skew_pct - a.skew_pct);
const totalSkew = divSkewRows.find((row) => row.sector_code === "TOTAL");
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Mean-above-median pay skew${latestDivDate ? `, ${formatPeriod(latestDivDate)}` : ""}</h2>
    <h3>Percent by which mean gross wage exceeds median gross wage (${abbr("NACE", "NACE Rev. 2.1")} divisions).</h3>
    <p class="reading"><strong>How to read.</strong> A larger bar means pay is more top-heavy (senior earners or bonuses pull the average further above the middle paycheck). Compare Computer Programming (amber) against the whole-economy dashed benchmark.</p>
    <div class="chart">${resize((width) => rankedBars(divSkewRows, {
      width,
      y: "sector_name",
      x: "skew_pct",
      color: (row) => (row.sector_code === "62" ? "var(--canary)" : row.sector_code === "TOTAL" ? "var(--reference)" : "var(--blue)"),
      formatX: (value) => `+${formatNumber(value, 1)}%`,
      reference: totalSkew && {value: totalSkew.skew_pct, label: `Economy +${formatNumber(totalSkew.skew_pct, 1)}%`}
    }))}</div>
  </div>
  <div class="card">
    <h2>Division wage levels${latestDivDate ? `, ${formatPeriod(latestDivDate)}` : ""}</h2>
    <h3>Monthly gross wages across all firms in Poland (${refLink("DBW", "GUS DBW")} 1713 &amp; 1714, in ${abbr("PLN")}).</h3>
    ${dataTable(divSkewRows, {
      columns: ["sector_name", "mean_pln", "median_pln", "ratio"],
      header: {sector_name: "Division", mean_pln: "Mean (PLN)", median_pln: "Median (PLN)", ratio: "Mean / Median"},
      format: {
        mean_pln: (v) => formatValue(v, "PLN"),
        median_pln: (v) => formatValue(v, "PLN"),
        ratio: (v) => `${formatNumber(v, 2)}x`
      },
      height: 340
    })}
  </div>
</div>

## Enterprise AI adoption by Polish sector

```js
const sectorAndEuAdoption = adoption.filter((row) => row.scope === "poland_sector" || row.scope === "eu_country");
const types = aiTypes(sectorAndEuAdoption);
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
const adoptionOfType = sectorAndEuAdoption.filter((row) => row.ai_type === type);
const allSectorRows = adoptionOfType.filter((row) => row.scope === "poland_sector");
const sectorYear = latestYear(allSectorRows);
const sectorRows = allSectorRows.filter((row) => row.year === sectorYear);
const overall = sectorRows.find(isTotalEntity);
const europe = adoptionOfType
  .filter((row) => row.scope === "eu_country")
  .map((row) => ({...row, date: new Date(Date.UTC(row.year, 0)), frequency: "A"}));
const europeNames = new Map(europe.map((row) => [row.entity_code, row.entity_name]));
const europeFocus = new Map([["POL", "var(--canary)"], [compared, "var(--blue)"]]);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Poland by sector${sectorRows.length ? `, ${sectorYear}` : ""}</h2>
    <h3>Share of enterprises using AI, percent. Sections follow ${abbr("NACE", "NACE Rev. 2.1")}. Source: ${refLink("DBW", "GUS DBW")}.</h3>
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
    <h2>EU trajectory (${abbr("NACE", "NACE Rev. 2")})</h2>
    <h3>Share of enterprises using AI, percent. Source: Eurostat ${refLink("isoc_eb_ai")} (2021-2025).</h3>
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

<div class="callout"><p><strong>Section letters changed in 2026.</strong> Vacancy, AI, and national-economy division wage tables moved from NACE Rev. 2 to Rev. 2.1. IT and telecoms moved from J to K, finance from K to L, and professional services from M to N. Section J now covers only publishing and broadcasting. See the <a href="./methodology#nace-rev-2-to-rev-2-1">mapping</a>.</p></div>

<h2 id="european-vacancies">Job vacancy rates across Europe</h2>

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

Quarterly job vacancy rate from Eurostat ${refLink("jvs_q_r21")} (${abbr("NACE", "NACE Rev. 2.1")}): unfilled job openings as a percent of all posts (filled plus open). All panels share one vertical scale, so heights compare directly across countries.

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

${referencesSection(["isoc_e_aits", "isoc_ai_iaiu", "isoc_eb_ai", "lfsq_egan22d", "sts_rb_q", "jvs_q_r21", "DBW", "NACE", "PKD", "B2B", "mean_median"])}
