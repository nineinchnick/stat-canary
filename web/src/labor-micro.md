---
title: Labor Flows & Cohorts
---

```js
import * as Plot from "npm:@observablehq/plot@0.6";
import {formatChange, formatNumber, formatValue, isNumber, withDates} from "./components/format.js";
import {countryColor, countryName} from "./components/theme.js";
import {dataTable, emptyState, legend, provenance} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const raw = FileAttachment("data/labor_micro.json").json().then(withDates);
```

```js
const bySection = (name) => raw.filter((row) => row.report_section === name);
const flows = bySection("labor_flows");
const unempEdu = bySection("unemp_education");
const genaiDivide = bySection("genai_divide");
const firstRung = bySection("first_rung_wedge");
const j62Demo = bySection("j62_demographics");
const payGeo = bySection("pay_geometry");
const plotStyle = {fontFamily: "var(--sans-serif)", fontSize: "12px", overflow: "visible"};
```

# Hiring freezes, AI class divides, and the vanishing first rung

<p class="standfirst">Aggregate unemployment hides whether workers are being fired or simply not hired, which cohorts convert GenAI into work use, and where entry-level desk jobs are thinning.</p>

${provenance(meta)}

## 1. Hiring freeze, not layoffs (lfsi_long_q & lfsq_urgaed)

```js
const flowCountries = [...new Set(flows.map((r) => r.entity_code))];
const flowCountryInput = Inputs.radio(flowCountries, {label: "Country", value: flowCountries.includes("POL") ? "POL" : flowCountries[0], format: countryName});
const flowCountry = Generators.input(flowCountryInput);
```

<div class="filters">${flowCountryInput}</div>

```js
const countryFlows = flows.filter((r) => r.entity_code === flowCountry).sort((a, b) => a.date - b.date);
const countryEdu = unempEdu.filter((r) => r.entity_code === flowCountry).sort((a, b) => a.date - b.date);
const eduLabels = new Map([["ED5-8", "Tertiary (ED5-8)"], ["ED3_4", "Upper secondary (ED3-4)"], ["ED35_45", "Vocational (ED35-45)"]]);
const eduColors = new Map([["ED5-8", "var(--canary)"], ["ED3_4", "var(--blue)"], ["ED35_45", "var(--aqua)"]]);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Job-finding vs. separation rate (${countryName(flowCountry)})</h2>
    <h3>Quarterly transitions (%). Left panel tracks re-hiring speed; separations stay near 0.3-0.7% in a pure hiring freeze.</h3>
    ${legend([{name: "Job-finding rate (Unemp -> Emp, %)", color: "var(--canary)"}, {name: "Implied steady-state u* (%)", color: "var(--reference)"}])}
    <div class="chart">${resize((width) => countryFlows.length ? Plot.plot({
      width,
      height: 290,
      marginLeft: 44,
      marginRight: 20,
      style: plotStyle,
      x: {type: "utc", label: null},
      y: {label: "Rate (%)", grid: true},
      marks: [
        Plot.line(countryFlows, {x: "date", y: "metric_a", stroke: "var(--canary)", strokeWidth: 2.2, tip: true, channels: {"Separation rate (%)": "metric_b", "Steady-state u* (%)": "metric_c"}}),
        Plot.dot(countryFlows.slice(-1), {x: "date", y: "metric_a", fill: "var(--canary)", r: 4.5}),
        Plot.line(countryFlows, {x: "date", y: "metric_c", stroke: "var(--reference)", strokeWidth: 1.6, strokeDasharray: "4,3"}),
        Plot.line(countryFlows, {x: "date", y: "metric_b", stroke: "var(--high)", strokeWidth: 1.8})
      ]
    }) : emptyState())}</div>
  </div>
  <div class="card">
    <h2>Unemployment by education (${countryName(flowCountry)}, ages 25-64)</h2>
    <h3>Quarterly LFS rate (%). Source: Eurostat lfsq_urgaed.</h3>
    ${legend([...eduLabels.entries()].map(([k, name]) => ({name, color: eduColors.get(k)})))}
    <div class="chart">${resize((width) => countryEdu.length ? Plot.plot({
      width,
      height: 290,
      marginLeft: 44,
      marginRight: 20,
      style: plotStyle,
      x: {type: "utc", label: null},
      y: {label: "Unemployment rate (%)", grid: true},
      marks: [
        Plot.line(countryEdu, {x: "date", y: "metric_a", z: "category", stroke: (d) => eduColors.get(d.category) ?? "var(--context)", strokeWidth: 2, tip: true, channels: {Education: (d) => eduLabels.get(d.category) ?? d.category}})
      ]
    }) : emptyState())}</div>
  </div>
</div>

<h2 id="genai-divide">2. The GenAI class divide: Poland's AI gap is outside tech</h2>

Polish ICT professionals already outpace the EU27 on workplace generative AI (`73.1%` vs. `71.4%`), while medium-educated workers and youth convert personal GenAI use into workplace use at a fraction of the EU rate.

```js
const genaiSorted = d3.sort(genaiDivide, (r) => -(genaiDivide.find((p) => p.category === "POL" && p.entity_name === r.entity_name)?.metric_b ?? 0));
const cohortOrder = [...new Set(genaiSorted.map((r) => r.entity_name))];
```

<div class="card">
  <h2>Any GenAI use vs. workplace GenAI use (${genaiDivide[0]?.period_label ?? ""})</h2>
  <h3>Solid dot = workplace use (`I_IUAIWP`); hollow dot = any personal/work use (`I_IUAI`). Source: Eurostat isoc_ai_iaiu.</h3>
  ${legend([{name: "Poland", color: "var(--canary)"}, {name: "EU27", color: "var(--blue)"}])}
  <div class="chart">${resize((width) => genaiDivide.length ? Plot.plot({
    width,
    height: cohortOrder.length * 32 + 60,
    marginLeft: 165,
    marginRight: 30,
    style: plotStyle,
    x: {label: "Share of individuals (%)", domain: [0, 100], grid: true},
    y: {domain: cohortOrder, label: null},
    marks: [
      Plot.ruleY(genaiDivide, {x1: "metric_b", x2: "metric_a", y: "entity_name", stroke: (d) => (d.category === "POL" ? "var(--canary)" : "var(--blue)"), strokeWidth: 2, dy: (d) => (d.category === "POL" ? -4 : 4)}),
      Plot.dot(genaiDivide, {x: "metric_a", y: "entity_name", stroke: (d) => (d.category === "POL" ? "var(--canary)" : "var(--blue)"), fill: "var(--theme-background-a)", strokeWidth: 2, r: 4.5, dy: (d) => (d.category === "POL" ? -4 : 4), tip: true, channels: {Country: "category", "Work conversion %": "metric_c"}}),
      Plot.dot(genaiDivide, {x: "metric_b", y: "entity_name", fill: (d) => (d.category === "POL" ? "var(--canary)" : "var(--blue)"), r: 5, dy: (d) => (d.category === "POL" ? -4 : 4), tip: true, channels: {Country: "category", "Work conversion %": "metric_c"}})
    ]
  }) : emptyState())}</div>
</div>

## 3. The vanishing first rung (ISCO-08 occupation × age & J62 demographics)

```js
const occCountryInput = Inputs.radio(["EU27", "DEU", "POL"], {label: "Occupation wedge country", value: "EU27", format: countryName});
const occCountry = Generators.input(occCountryInput);
```

<div class="filters">${occCountryInput}</div>

```js
const occSlice = firstRung.filter((r) => r.category === occCountry).sort((a, b) => a.metric_a - b.metric_a);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Entry-level occupation wedge (${countryName(occCountry)}, ${occSlice[0]?.period_label ?? ""})</h2>
    <h3>Excess 4Q YoY drop for ages 15-24 vs. 15-64 (net of whole-economy youth trend, pp). Amber = AI-exposed desk jobs (OC2/OC4).</h3>
    <div class="chart">${resize((width) => occSlice.length ? Plot.plot({
      width,
      height: 310,
      marginLeft: 165,
      marginRight: 28,
      style: plotStyle,
      x: {label: "Youth-minus-all excess wedge (pp)", grid: true},
      y: {domain: occSlice.map((r) => r.entity_name), label: null},
      marks: [
        Plot.ruleX([0], {stroke: "var(--reference)"}),
        Plot.barX(occSlice, {x: "metric_a", y: "entity_name", fill: (d) => (d.note === "ai_exposed_desk" ? "var(--canary)" : "var(--blue)"), tip: true, channels: {"Youth 15-24 YoY %": "metric_b", "All 15-64 YoY %": "metric_c"}})
      ]
    }) : emptyState())}</div>
  </div>
  <div class="card">
    <h2>J62 Programming: under-40 YoY growth &amp; female share</h2>
    <h3>4Q average headcount YoY for under-40 workers (lfsq_egan22d).</h3>
    ${legend([{name: "Poland", color: "var(--canary)"}, {name: "Germany", color: "var(--violet)"}, {name: "EU27", color: "var(--reference)"}])}
    <div class="chart">${resize((width) => j62Demo.length ? Plot.plot({
      width,
      height: 310,
      marginLeft: 48,
      marginRight: 24,
      style: plotStyle,
      x: {type: "utc", label: null},
      y: {label: "Under-40 headcount 4Q YoY (%)", grid: true},
      marks: [
        Plot.ruleY([0], {stroke: "var(--reference)", strokeDasharray: "3,3"}),
        Plot.line(j62Demo, {x: "date", y: "metric_a", z: "entity_code", stroke: (d) => countryColor(d.entity_code), strokeWidth: 2.2, tip: true, channels: {"40-64 YoY %": "metric_b", "Female share %": "metric_c", "Total delta (k)": "metric_d"}})
      ]
    }) : emptyState())}</div>
  </div>
</div>

<h2 id="pay-geometry">4. Pay geometry: bonus-month spikes &amp; top-tail gender wedge</h2>

Dots above the dashed 45° line have a larger mean gender pay gap than median gender pay gap, meaning the gap concentrates in the top decile. Source: GUS DBW `1713` & `1714` (`section 2729`, 2026).

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Median vs. mean gender pay gap by division</h2>
    <h3>Dots above y = x carry their pay gap in the top tail. Dot size = peak mean/median ratio.</h3>
    <div class="chart">${resize((width) => {
      if (!payGeo.length) return emptyState();
      const lo = Math.min(-5, d3.min(payGeo, (r) => Math.min(r.metric_a, r.metric_b)) ?? -5);
      const hi = Math.max(30, d3.max(payGeo, (r) => Math.max(r.metric_a, r.metric_b)) ?? 30);
      return Plot.plot({
        width,
        height: 320,
        marginLeft: 48,
        marginRight: 28,
        style: plotStyle,
        x: {label: "Median gender pay gap (%)", domain: [lo, hi], grid: true},
        y: {label: "Mean gender pay gap (%)", domain: [lo, hi], grid: true},
        marks: [
          Plot.line([[lo, lo], [hi, hi]], {stroke: "var(--reference)", strokeDasharray: "4,3"}),
          Plot.dot(payGeo, {x: "metric_a", y: "metric_b", r: (d) => Math.max(4, (d.metric_c - 1) * 14), fill: (d) => (d.category === "knowledge_ai" ? "var(--canary)" : "var(--blue)"), fillOpacity: 0.85, stroke: "var(--theme-background-a)", strokeWidth: 1.5, tip: true, channels: {Division: "entity_name", "Peak mean/median": (d) => `${d.metric_c}x`, "Bonus amplitude": "metric_d"}}),
          Plot.text(payGeo, {x: "metric_a", y: "metric_b", text: "entity_code", dy: -10, fontSize: 11, fontWeight: 600, fill: "currentColor"})
        ]
      });
    })}</div>
  </div>
  <div class="card">
    <h2>Bonus-month skew amplitude by division (2026)</h2>
    <h3>Peak mean/median ratio and max-minus-min monthly amplitude across 2026 months loaded so far.</h3>
    ${dataTable(d3.sort(payGeo, (r) => -r.metric_c), {
      columns: ["entity_name", "metric_c", "metric_d", "metric_a", "metric_b"],
      header: {entity_name: "Division", metric_c: "Peak mean/med", metric_d: "Amplitude", metric_a: "Med. sex gap", metric_b: "Mean sex gap"},
      format: {metric_c: (v) => `${formatNumber(v, 2)}x`, metric_d: (v) => `+${formatNumber(v, 2)}`, metric_a: (v) => formatValue(v, "pct"), metric_b: (v) => formatValue(v, "pct")},
      height: 320
    })}
  </div>
</div>
