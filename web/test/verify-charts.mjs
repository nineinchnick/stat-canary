import assert from "node:assert/strict";
import {readdirSync, readFileSync} from "node:fs";
import {JSDOM} from "jsdom";

const dist = new URL("../dist/_import/components/", import.meta.url);
const {window} = new JSDOM("<!doctype html><body></body>", {pretendToBeVisual: true});
for (const name of ["window", "document", "Node", "Element", "HTMLElement", "SVGElement", "Event", "NodeFilter", "MutationObserver", "NodeList", "HTMLCollection"]) {
  globalThis[name] = name === "window" ? window : window[name];
}

const {crossoverChart, gapChart, rankedBars, trendChart, zScoreChart} = await component("charts");
const {formatChange, formatValue, withDates} = await component("format");
const {abbr, annotateText, glossaryEntries, glossaryTables, plainGuide, refLink, referencesSection} = await component("glossary");
const {aiLaborTakeaways, globalTakeaways, momentumTakeaways, radarTakeaways, regionTakeaways, zScoreExample} = await component("insights");
const {regionLabel, sectorLabel, uniqueSeriesLabels} = await component("labels");
const {latestPerCountry, latestYear, unemploymentGaps} = await component("selectors");
const {countryColor, countryName} = await component("theme");
const {canaryCard, takeaways} = await component("ui");

const regimes = data("regime_scanner");
const divergences = data("divergences");
const withoutSectors = regimes.map(({sector_code, sector_name, ...row}) => row);
const withSectors = withoutSectors.map((row) => ({...row, sector_code: row.series_id.split(":").at(-1), sector_name: "Name from the export"}));
const adoption = data("ai_adoption");
const labor = withDates(data("labor_sectors"));
const macro = withDates(data("global_macro"));
const momentum = withDates(data("momentum"));
const regions = withDates(data("regions")).map((row) => ({...row, region_name: regionLabel(row.region_name)}));
const wages = labor.filter((row) => row.indicator_code === "avg_gross_wage");
const latestRegions = regions.filter((row) => row.period_date === regions.at(-1).period_date);
const sectorAdoption = adoption.filter((row) => row.scope === "poland_sector" && row.ai_type === "Any AI technology");
const aiDepthAll = adoption.filter((row) => row.scope === "eu_ai_depth" && row.ai_type === "3+ AI technologies");
const aiDepthGe3 = aiDepthAll.filter((row) => row.year === latestYear(aiDepthAll));
const contractorCompare = [
  ...labor.filter((row) => row.source_api === "eurostat" && row.country_code === "POL" && row.indicator_code === "lfs_emp_nace2d" && row.sector_code === "J62").map((row) => ({...row, line_key: "LFS J62"})),
  ...labor.filter((row) => row.source_api === "dbw" && row.country_code === "POL" && row.indicator_code === "employment" && row.sector_code === "J").map((row) => ({...row, line_key: "GUS Payroll J"}))
];
const productionSeries = momentum.filter((row) => row.series_id === "eurostat:ind_prod:POL:B-D");
const unemploymentSeries = momentum.filter((row) => row.series_id === "oecd:unemp_youth:USA:TOTAL");

const charts = new Map([
  ["zScoreChart, sector parsed from series_id", {rows: withoutSectors, render: (width) => zScores(withoutSectors, width)}],
  ["zScoreChart, sector from the export", {rows: withSectors, render: (width) => zScores(withSectors, width)}],
  ["trendChart, leading indicator", {rows: macro.filter((row) => row.indicator_code === "oecd_cli"), render: (width) => trendChart(macro.filter((row) => row.indicator_code === "oecd_cli"), {width, series: (row) => row.country_code, name: countryName, color: countryColor, reference: {value: 100, label: "Trend = 100"}})}],
  ["trendChart, wages by sector", {rows: wages, render: (width) => trendChart(wages, {width, y: "yoy_pct", series: (row) => row.sector_code, name: (code) => sectorLabel(wages.find((row) => row.sector_code === code)), color: () => "gray"})}],
  ["rankedBars, AI adoption", {rows: sectorAdoption, render: (width) => rankedBars(sectorAdoption, {width, y: "entity_name", x: "ai_pct", color: () => "gray", formatX: (value) => formatValue(value, "pct"), reference: {value: 17.8, label: "Overall 17.8%"}})}],
  ["rankedBars, AI depth >=3", {rows: aiDepthGe3, allowEmpty: true, render: (width) => rankedBars(aiDepthGe3, {width, y: "entity_name", x: "ai_pct", color: () => "gray", formatX: (value) => formatValue(value, "pct")})}],
  ["trendChart, contractor shift", {rows: contractorCompare, allowEmpty: true, render: (width) => trendChart(contractorCompare, {width, y: "value", series: (row) => row.line_key, name: (key) => key, color: () => "gray", frequency: "Q"})}],
  ["rankedBars, regional growth", {rows: latestRegions, render: (width) => rankedBars(latestRegions, {width, y: "region_name", x: "yoy_pct", color: () => "gray", formatX: (value) => formatChange(value)})}],
  ["rankedBars, regional level", {rows: latestRegions, render: (width) => rankedBars(latestRegions, {width, y: "region_name", x: "value", color: () => "gray", formatX: (value) => formatValue(value, "PLN")})}],
  ["gapChart", {rows: latestPerCountry(unemploymentGaps(macro)), render: (width) => gapChart(latestPerCountry(unemploymentGaps(macro)), {width, name: countryName})}],
  ["crossoverChart, percent", {rows: productionSeries, render: (width) => crossoverChart(productionSeries, {width})}],
  ["crossoverChart, percentage points", {rows: unemploymentSeries, render: (width) => crossoverChart(unemploymentSeries, {width, changeSuffix: "pp"})}]
]);

for (const [name, {rows, allowEmpty = false, render}] of charts) {
  for (const width of [900, 375]) {
    const chart = render(width);
    const isEmptyPlaceholder = Boolean(chart.classList?.contains("empty") || count(chart, ".empty"));
    if (allowEmpty && rows.length === 0) {
      assert.ok(isEmptyPlaceholder, `${name} at ${width}px should render an empty state when slice has no rows`);
      assert.doesNotMatch(chart.textContent, /undefined|NaN/, `${name} at ${width}px empty state shows a raw value`);
      console.log(`ok  ${name} at ${width}px: empty state (feed not synced yet)`);
      continue;
    }
    const [xAxes, yAxes] = ["x", "y"].map((axis) => count(chart, `[aria-label="${axis}-axis tick label"]`));
    assert.ok(count(chart, "svg") || chart.localName === "svg", `${name} at ${width}px did not render`);
    assert.ok(xAxes <= 1, `${name} at ${width}px has ${xAxes} x-axes`);
    assert.ok(yAxes <= 1, `${name} at ${width}px has ${yAxes} y-axes`);
    assert.doesNotMatch(chart.textContent, /(eurostat|oecd|dbw|bdl|transtat|ecb|nbp|pse|bls|ons|worldbank|treasury|dane):|undefined|NaN/, `${name} at ${width}px shows a raw value`);
    if (name.startsWith("zScoreChart")) assertUniqueLabels(chart, name, width);
    console.log(`ok  ${name} at ${width}px: ${xAxes} x-axis, ${yAxes} y-axis`);
  }
}

const pages = {
  radar: radarTakeaways({regimes, adoption, labor, macro}),
  global: globalTakeaways(macro),
  "ai-labor": aiLaborTakeaways({adoption, labor}),
  momentum: momentumTakeaways(momentum),
  regions: regionTakeaways(regions)
};
for (const [page, items] of Object.entries(pages)) {
  for (const {lead, detail} of items.filter(Boolean)) {
    assert.doesNotMatch(`${lead} ${detail}`, /undefined|NaN|null|–/, `${page}: ${lead}`);
    console.log(`ok  ${page}: ${lead} ${detail}`);
  }
}
console.log(`ok  example: ${zScoreExample(regimes)}`);

assert.ok(Array.isArray(divergences) && divergences.length >= 1, `Expected at least 1 divergence card, got ${divergences.length}`);
for (const card of divergences) {
  const combined = `${card.title} ${card.primary_value} ${card.comparison_value} ${card.spread_label} ${card.summary} ${card.counterevidence}`;
  assert.doesNotMatch(combined, /\bundefined\b|\bNaN\b|\dE[+-]?\d/, `divergence card ${card.id}: ${combined}`);
  console.log(`ok  divergence[${card.id}]: ${card.verdict} — ${card.title}`);
}

for (const name of ["software_economics", "labor_micro", "physical_spillovers", "coasean_firm"]) {
  const rows = data(name);
  assert.ok(Array.isArray(rows), `${name}.json must be an array`);
  const sections = [...new Set(rows.map((r) => r.report_section))];
  for (const row of rows) {
    assert.ok(typeof row.report_section === "string" && row.report_section.length > 0, `${name} missing report_section`);
    assert.doesNotMatch(`${row.entity_name} ${row.period_label}`, /\bundefined\b|\bNaN\b/, `${name}: bad label`);
  }
  console.log(`ok  ${name}.json: ${rows.length} rows across ${sections.length} section(s) (${sections.join(", ") || "empty"})`);
}

const emptyPages = [radarTakeaways({regimes: [], adoption: [], labor: [], macro: []}), globalTakeaways([]), aiLaborTakeaways({adoption: [], labor: []}), momentumTakeaways([]), regionTakeaways([])];
assert.ok(emptyPages.flat().every((item) => item === null), "Takeaways must stay empty without data");
assert.equal(zScoreExample([]), null);
console.log("ok  takeaways without data");

// Verify glossary tooltips, references, and plain-English explainers
for (const entry of glossaryEntries) {
  assert.ok(entry.short && entry.short.length >= 10, `glossary[${entry.key}] missing short definition`);
  assert.ok(entry.plain && entry.plain.length >= 15, `glossary[${entry.key}] missing plain explanation`);
}
const yoyAbbr = abbr("YoY");
assert.equal(yoyAbbr.tagName, "ABBR");
assert.match(yoyAbbr.getAttribute("title"), /year-on-year/i);
const ref = refLink("sts_sepr_m");
assert.equal(ref.tagName, "A");
assert.match(ref.getAttribute("href"), /eurostat\/databrowser\/view\/sts_sepr_m/);
assert.ok(ref.getAttribute("title")?.length > 10);
const annotated = annotateText("PL J62 output (+2.1 log pts, 4Q YoY) vs DE CLI and u*");
assert.ok(Array.isArray(annotated) && annotated.some((node) => node?.tagName === "ABBR" && node.textContent === "J62"));
assert.ok(annotated.some((node) => node?.tagName === "ABBR" && node.textContent === "u*"));
for (const card of divergences) {
  const rendered = canaryCard(card);
  assert.equal(count(rendered, "a a"), 0, `canaryCard[${card.id}] must not nest anchors`);
  assert.doesNotMatch(rendered.textContent, /\bundefined\b|\bNaN\b/, `canaryCard[${card.id}] rendered raw value`);
}
const renderedTakeaways = takeaways("Checks", radarTakeaways({regimes, adoption, labor, macro}));
assert.doesNotMatch(renderedTakeaways.textContent, /\bundefined\b|\bNaN\b/);
const guide = plainGuide("Plain guide", [{lead: "YoY:", text: "Change vs last year in pp."}]);
assert.ok(count(guide, "abbr[title]") >= 2, "plainGuide should annotate acronyms");
const refs = referencesSection(["sts_sepr_m", "CLI", "coasean"]);
assert.equal(count(refs, "li"), 3, "referencesSection should render all requested entries");
const tables = glossaryTables();
assert.ok(count(tables, "tbody tr") === glossaryEntries.length, "glossaryTables should include every glossary entry");
console.log(`ok  glossary (${glossaryEntries.length} terms, tooltips, references, and explainers)`);

function component(name) {
  return import(new URL(readdirSync(dist).find((file) => file.startsWith(`${name}.`)), dist));
}

function data(name) {
  return JSON.parse(readFileSync(new URL(`../src/data/${name}.json`, import.meta.url), "utf8"));
}

function zScores(rows, width) {
  const labels = uniqueSeriesLabels(rows);
  return zScoreChart(rows, {width, name: (row) => labels.get(row.series_id)});
}

function count(root, selector) {
  return root.querySelectorAll(selector).length;
}

function assertUniqueLabels(chart, name, width) {
  const texts = [...chart.querySelectorAll("text")].map((node) => node.textContent).filter((text) => text.includes(" · "));
  const scoredCount = regimes.filter((row) => typeof row.z_score === "number").length;
  assert.equal(texts.length, scoredCount, `${name} at ${width}px misses labels`);
  assert.equal(new Set(texts).size, scoredCount, `${name} at ${width}px repeats a label`);
}
