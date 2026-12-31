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
const {aiLaborTakeaways, globalTakeaways, momentumTakeaways, radarTakeaways, regionTakeaways, zScoreExample} = await component("insights");
const {regionLabel, sectorLabel, uniqueSeriesLabels} = await component("labels");
const {latestPerCountry, unemploymentGaps} = await component("selectors");
const {countryColor, countryName} = await component("theme");

const regimes = data("regime_scanner");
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
const productionSeries = momentum.filter((row) => row.series_id === "eurostat:ind_prod:POL:B-D");
const unemploymentSeries = momentum.filter((row) => row.series_id === "oecd:unemp_youth:USA:TOTAL");

const charts = new Map([
  ["zScoreChart, sector parsed from series_id", (width) => zScores(withoutSectors, width)],
  ["zScoreChart, sector from the export", (width) => zScores(withSectors, width)],
  ["trendChart, leading indicator", (width) => trendChart(macro.filter((row) => row.indicator_code === "oecd_cli"), {width, series: (row) => row.country_code, name: countryName, color: countryColor, reference: {value: 100, label: "Trend = 100"}})],
  ["trendChart, wages by sector", (width) => trendChart(wages, {width, y: "yoy_pct", series: (row) => row.sector_code, name: (code) => sectorLabel(wages.find((row) => row.sector_code === code)), color: () => "gray"})],
  ["rankedBars, AI adoption", (width) => rankedBars(sectorAdoption, {width, y: "entity_name", x: "ai_pct", color: () => "gray", formatX: (value) => formatValue(value, "pct"), reference: {value: 17.8, label: "Overall 17.8%"}})],
  ["rankedBars, regional growth", (width) => rankedBars(latestRegions, {width, y: "region_name", x: "yoy_pct", color: () => "gray", formatX: (value) => formatChange(value)})],
  ["rankedBars, regional level", (width) => rankedBars(latestRegions, {width, y: "region_name", x: "value", color: () => "gray", formatX: (value) => formatValue(value, "PLN")})],
  ["gapChart", (width) => gapChart(latestPerCountry(unemploymentGaps(macro)), {width, name: countryName})],
  ["crossoverChart, percent", (width) => crossoverChart(productionSeries, {width})],
  ["crossoverChart, percentage points", (width) => crossoverChart(unemploymentSeries, {width, changeSuffix: "pp"})]
]);

for (const [name, render] of charts) {
  for (const width of [900, 375]) {
    const chart = render(width);
    const [xAxes, yAxes] = ["x", "y"].map((axis) => count(chart, `[aria-label="${axis}-axis tick label"]`));
    assert.ok(count(chart, "svg") || chart.localName === "svg", `${name} at ${width}px did not render`);
    assert.ok(xAxes <= 1, `${name} at ${width}px has ${xAxes} x-axes`);
    assert.ok(yAxes <= 1, `${name} at ${width}px has ${yAxes} y-axes`);
    assert.doesNotMatch(chart.textContent, /(eurostat|oecd|dbw|bdl|transtat):|undefined|NaN/, `${name} at ${width}px shows a raw value`);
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

const emptyPages = [radarTakeaways({regimes: [], adoption: [], labor: [], macro: []}), globalTakeaways([]), aiLaborTakeaways({adoption: [], labor: []}), momentumTakeaways([]), regionTakeaways([])];
assert.ok(emptyPages.flat().every((item) => item === null), "Takeaways must stay empty without data");
assert.equal(zScoreExample([]), null);
console.log("ok  takeaways without data");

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
