---
title: Concrete, Freight & Power
---

```js
import * as Plot from "npm:@observablehq/plot@0.6";
import {formatChange, formatNumber, formatValue, withDates} from "./components/format.js";
import {countryColor, countryName} from "./components/theme.js";
import {dataTable, emptyState, legend, provenance} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const phys = FileAttachment("data/physical_spillovers.json").json().then(withDates);
const coase = FileAttachment("data/coasean_firm.json").json().then(withDates);
```

```js
const bySection = (rows, name) => rows.filter((row) => row.report_section === name);
const permits = bySection(phys, "building_permits");
const freightAxis = bySection(phys, "freight_axis").sort((a, b) => a.date - b.date);
const freightRoads = bySection(phys, "freight_roads").sort((a, b) => b.metric_a - a.metric_a);
const portButterfly = bySection(phys, "port_butterfly").sort((a, b) => b.metric_a - a.metric_a);
const powerDec = bySection(phys, "power_decoupling");
const uaMig = bySection(phys, "ua_migration");
const f01Anatomy = bySection(coase, "f01_anatomy");
const mobility = bySection(coase, "mobility_exhaust").sort((a, b) => a.date - b.date);
const plotStyle = {fontFamily: "var(--sans-serif)", fontSize: "12px", overflow: "visible"};
```

# Physical-economy verdicts: concrete, freight, power, and firm anatomy

<p class="standfirst">Office developers, motorway gantries, maritime ports, electric grids, and corporate ledgers react to real demand with zero survey bias.</p>

${provenance(meta)}

## 1. Concrete vs. code: office vs. warehouse vs. housing permits (sts_cobp_q)

Because warehouses and housing face the same interest rates and construction wages as office towers, normalizing office permits against sheds and homes isolates pure white-collar footprint sentiment.

```js
const permitCountries = ["POL", "DEU", "CZE", "FRA", "SWE", "EU27"].filter((c) => permits.some((r) => r.entity_code === c));
const permitMax = Math.max(130, d3.max(permits, (r) => Math.max(r.metric_a, r.metric_b, r.metric_c)) ?? 130);
```

${legend([{name: "Offices (4Q avg)", color: "var(--canary)"}, {name: "Warehouses & industry (4Q avg)", color: "var(--blue)"}, {name: "Housing (4Q avg)", color: "var(--reference)"}])}

<div class="grid grid-cols-3">
  ${permitCountries.map((code) => {
    const rows = permits.filter((r) => r.entity_code === code).sort((a, b) => a.date - b.date);
    return html`<div class="card">
      <h2>${countryName(code)}</h2>
      <div class="chart">${resize((width) => rows.length ? Plot.plot({
        width,
        height: 220,
        marginLeft: 40,
        marginRight: 16,
        style: plotStyle,
        x: {type: "utc", label: null},
        y: {domain: [0, permitMax], label: "2021=100", grid: true},
        marks: [
          Plot.ruleY([100], {stroke: "var(--grid)"}),
          Plot.differenceY(rows, {x: "date", y1: "metric_b", y2: "metric_a", positiveFill: "var(--aqua)", negativeFill: "var(--canary)", fillOpacity: 0.18}),
          Plot.line(rows, {x: "date", y: "metric_c", stroke: "var(--reference)", strokeWidth: 1.4, strokeDasharray: "3,2"}),
          Plot.line(rows, {x: "date", y: "metric_b", stroke: "var(--blue)", strokeWidth: 2}),
          Plot.line(rows, {x: "date", y: "metric_a", stroke: "var(--canary)", strokeWidth: 2.3, tip: true, channels: {Quarter: "period_label", "Desk/Shed ratio": "metric_d"}})
        ]
      }) : emptyState())}</div>
    </div>`;
  })}
</div>

## 2. Autobahn-to-Baltic freight re-wiring (TranStat e-TOLL & ports)

```js
const portLong = portButterfly.flatMap((row) => [
  {port: row.entity_name, flow: "Exports (Mt)", value: -row.metric_b, ratio: row.metric_c},
  {port: row.entity_name, flow: "Imports (Mt)", value: row.metric_a, ratio: row.metric_c}
]);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Baltic North-South vs. German East-West unique trucks</h2>
    <h3>Indexed unique heavy vehicles (2022 = 100). Baltic = A1+S3+S7; German border = A2+A4+A18+A6.</h3>
    ${legend([{name: "Baltic North-South (A1+S3+S7)", color: "var(--canary)"}, {name: "German East-West (A2+A4+A18+A6)", color: "var(--blue)"}])}
    <div class="chart">${resize((width) => freightAxis.length ? Plot.plot({
      width,
      height: 290,
      marginLeft: 44,
      marginRight: 20,
      style: plotStyle,
      x: {type: "utc", label: null},
      y: {label: "Index (2022 = 100)", grid: true},
      marks: [
        Plot.ruleY([100], {stroke: "var(--grid)"}),
        Plot.differenceY(freightAxis, {x: "date", y1: "metric_b", y2: "metric_a", positiveFill: "var(--canary)", negativeFill: "var(--blue)", fillOpacity: 0.18}),
        Plot.line(freightAxis, {x: "date", y: "metric_b", stroke: "var(--blue)", strokeWidth: 2}),
        Plot.line(freightAxis, {x: "date", y: "metric_a", stroke: "var(--canary)", strokeWidth: 2.3, tip: true, channels: {Month: "period_label", "Axis spread": (d) => formatChange(d.metric_c, " pts")}})
      ]
    }) : emptyState())}</div>
  </div>
  <div class="card">
    <h2>Maritime port import/export butterfly (trailing 12M)</h2>
    <h3>Million tonnes (Mt). Gdańsk (5.1x) and Świnoujście (5.6x) act as heavy net maritime intake hubs.</h3>
    ${legend([{name: "Exports (left)", color: "var(--blue)"}, {name: "Imports (right)", color: "var(--canary)"}])}
    <div class="chart">${resize((width) => portButterfly.length ? Plot.plot({
      width,
      height: 290,
      marginLeft: 95,
      marginRight: 24,
      style: plotStyle,
      x: {label: "Exports (-Mt)  <->  Imports (+Mt)", grid: true},
      y: {domain: portButterfly.map((r) => r.entity_name), label: null},
      marks: [
        Plot.ruleX([0], {stroke: "var(--reference)"}),
        Plot.barX(portLong, {x: "value", y: "port", fill: (d) => (d.value >= 0 ? "var(--canary)" : "var(--blue)"), tip: true, channels: {"Import/Export ratio": (d) => `${d.ratio}x`}})
      ]
    }) : emptyState())}</div>
  </div>
</div>

<div class="card">
  <h2>Highway corridor utilization slack (${freightRoads[0]?.period_label ?? ""})</h2>
  <h3>Unique heavy vehicles YoY vs. e-TOLL transactions/vehicle YoY. Roads flagged "toll_expanded" reflect newly tolled GDDKiA sections.</h3>
  ${dataTable(freightRoads, {
    columns: ["entity_name", "category", "metric_a", "metric_b", "metric_c"],
    header: {entity_name: "Corridor", category: "Toll guard", metric_a: "Unique trucks YoY", metric_b: "Tx/truck YoY", metric_c: "Utilization slack"},
    format: {metric_a: (v) => formatChange(v), metric_b: (v) => formatChange(v), metric_c: (v) => formatChange(v, " pp")},
    height: 300
  })}
</div>

## 3. Electricity without factories (nrg_cb_em & nrg_cb_pem)

```js
const latestPower = [...d3.rollup(powerDec, (g) => d3.greatest(g, (r) => r.date), (r) => r.entity_code).values()].sort((a, b) => (b.metric_b - b.metric_a) - (a.metric_b - a.metric_a));
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Factories vs. megawatts phase plot (12M rolling, 2021=100)</h2>
    <h3>Above the dashed 45° line = electricity load detaching upward from manufacturing output. Dot marks latest quarter.</h3>
    <div class="chart">${resize((width) => {
      if (!powerDec.length) return emptyState();
      const lo = Math.min(82, d3.min(powerDec, (r) => Math.min(r.metric_a, r.metric_b)) ?? 82);
      const hi = Math.max(115, d3.max(powerDec, (r) => Math.max(r.metric_a, r.metric_b)) ?? 115);
      return Plot.plot({
        width,
        height: 310,
        marginLeft: 48,
        marginRight: 28,
        style: plotStyle,
        x: {label: "12M industrial output (2021=100)", domain: [lo, hi], grid: true},
        y: {label: "12M inland electricity load (2021=100)", domain: [lo, hi], grid: true},
        marks: [
          Plot.line([[lo, lo], [hi, hi]], {stroke: "var(--reference)", strokeDasharray: "4,3"}),
          Plot.line(powerDec, {x: "metric_a", y: "metric_b", z: "entity_code", stroke: (d) => countryColor(d.entity_code), strokeWidth: 2, sort: "date"}),
          Plot.dot(latestPower, {x: "metric_a", y: "metric_b", fill: (d) => countryColor(d.entity_code), r: 5.5, stroke: "var(--theme-background-a)", strokeWidth: 1.5, tip: true, channels: {"Net import %": "metric_c", "Clean gen %": "metric_d"}}),
          Plot.text(latestPower, {x: "metric_a", y: "metric_b", text: "entity_name", dy: -10, fontSize: 11, fill: "currentColor"})
        ]
      });
    })}</div>
  </div>
  <div class="card">
    <h2>Grid balance &amp; clean generation share (${latestPower[0]?.period_label ?? ""})</h2>
    <h3>12M rolling averages. Positive net import % = net power importer.</h3>
    ${dataTable(latestPower, {
      columns: ["entity_name", "metric_a", "metric_b", "metric_c", "metric_d"],
      header: {entity_name: "Country", metric_a: "Industry (2021=100)", metric_b: "Grid load (2021=100)", metric_c: "Net imports", metric_d: "Clean gen share"},
      format: {metric_a: (v) => formatNumber(v, 1), metric_b: (v) => formatNumber(v, 1), metric_c: (v) => formatChange(v, "%"), metric_d: (v) => formatValue(v, "pct")},
      height: 310
    })}
  </div>
</div>

<h2 id="migration-squeeze">4. Ukrainian cohort balance &amp; Coasean firm anatomy</h2>

```js
const uaCohorts = uaMig.filter((r) => !r.entity_code.endsWith(":TOTAL"));
const uaColors = new Map([["Under 18", "var(--context)"], ["Ages 18-34", "var(--canary)"], ["Ages 35-64", "var(--blue)"]]);
const mobColors = new Map([["HOTEL_FOR", "var(--canary)"], ["HOTEL_DOM", "var(--blue)"], ["COACHES_PL", "var(--aqua)"]]);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>12-month change in Ukrainian temporary protection (${uaCohorts[0]?.period_label ?? ""})</h2>
    <h3>Thousands of persons by age cohort (Eurostat migr_asytpsm). Pairs Poland's decline beside Germany's gain.</h3>
    ${legend([...uaColors.entries()].map(([name, color]) => ({name, color})))}
    <div class="chart">${resize((width) => uaCohorts.length ? Plot.plot({
      width,
      height: 290,
      marginLeft: 52,
      marginRight: 20,
      style: plotStyle,
      x: {label: null},
      y: {label: "12M net change (thousands)", grid: true},
      marks: [
        Plot.ruleY([0], {stroke: "var(--reference)"}),
        Plot.barY(uaCohorts, {x: "entity_name", y: "metric_a", fill: (d) => uaColors.get(d.category) ?? "var(--context)", tip: true, channels: {Cohort: "category", "Stock (k)": "metric_b", "YoY %": (d) => formatChange(d.metric_c)}})
      ]
    }) : emptyState())}</div>
  </div>
  <div class="card">
    <h2>Physical coordination mobility (Poland, YoY %)</h2>
    <h3>Foreign vs. domestic hotel nights (tour_occ_nim) alongside TranStat intercity coaches.</h3>
    ${legend([{name: "Foreign hotel nights", color: "var(--canary)"}, {name: "Domestic hotel nights", color: "var(--blue)"}, {name: "Intercity coaches", color: "var(--aqua)"}])}
    <div class="chart">${resize((width) => mobility.length ? Plot.plot({
      width,
      height: 290,
      marginLeft: 48,
      marginRight: 20,
      style: plotStyle,
      x: {type: "utc", label: null},
      y: {label: "YoY change (%)", grid: true},
      marks: [
        Plot.ruleY([0], {stroke: "var(--reference)", strokeDasharray: "3,3"}),
        Plot.line(mobility, {x: "date", y: "metric_a", z: "entity_code", stroke: (d) => mobColors.get(d.entity_code) ?? "var(--context)", strokeWidth: 2, tip: true, channels: {Series: "entity_name", Level: "metric_b"}})
      ]
    }) : emptyState())}</div>
  </div>
</div>

<div class="card">
  <h2>Moonshot: Coasean firm cost anatomy (GUS DBW F-01 ledgers)</h2>
  <h3>De-cumulated quarterly outlays for 50+ staff Polish firms: External services / Wages, Software share of Capex, Corporate business trips per 1,000 PLN revenue.</h3>
  ${f01Anatomy.length
    ? dataTable(f01Anatomy, {
        columns: ["entity_name", "period_label", "metric_a", "metric_b", "metric_c", "metric_d"],
        header: {entity_name: "Sector", period_label: "Quarter", metric_a: "Ext. services / Wages", metric_b: "Software % Capex", metric_c: "Trips / 1k rev", metric_d: "Mat+energy % rev"},
        format: {metric_a: (v) => `${formatNumber(v, 2)}x`, metric_b: (v) => formatValue(v, "pct"), metric_c: (v) => formatNumber(v, 2), metric_d: (v) => formatValue(v, "pct")},
        height: 320
      })
    : emptyState("F-01 corporate ledgers queued for backfill", "Priority 9 DBW targets (sections 710 and 1210) are seeded and will populate automatically over scheduled anonymous sync runs.")}
</div>
