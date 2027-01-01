---
title: Software & Nearshoring
---

```js
import * as Plot from "npm:@observablehq/plot@0.6";
import {formatChange, formatNumber, isNumber, withDates} from "./components/format.js";
import {abbr, plainGuide, refLink, referencesSection} from "./components/glossary.js";
import {regionLabel} from "./components/labels.js";
import {countryColor, countryName} from "./components/theme.js";
import {dataTable, emptyState, legend, provenance} from "./components/ui.js";
```

```js
const meta = FileAttachment("data/meta.json").json();
const raw = FileAttachment("data/software_economics.json").json().then(withDates);
```

```js
const bySection = (name) => raw.filter((row) => row.report_section === name);
const prodDecomp = bySection("productivity_decomp").sort((a, b) => b.metric_a - a.metric_a);
const prodTrail = bySection("productivity_trail");
const modular = bySection("modular_scissors");
const regionalHurdle = bySection("regional_wage_hurdle").map((row) => ({...row, region: regionLabel(row.entity_name)})).sort((a, b) => b.metric_a - a.metric_a);
const bopMirror = bySection("bop_mirror").sort((a, b) => a.date - b.date);
const capRecruit = bySection("capital_vs_recruitment");
const cliHoldout = bySection("cli_holdout");
const plotStyle = {fontFamily: "var(--sans-serif)", fontSize: "12px", overflow: "visible"};
```

# Who captures the programming dividend?

<p class="standfirst">Tracks whether European computer programming (${abbr("J62")}) firms are getting more output per worker or just raising fees, whether Polish IT wages are outrunning billing prices, whether Germany is ${abbr("nearshoring")} more ${abbr("ICT")} work to Poland, and whether firms are buying software instead of hiring.</p>

${provenance(meta)}

${plainGuide("In plain English: key terms on this page", [
  {lead: "Real output vs. implicit price/mix:", text: "If a software firm's revenue per worker rises 10%, that can happen in two ways: each developer delivers more actual work (real output per worker), or the firm charges higher daily rates / shifts to pricier contracts (implicit price/mix). Comparing Eurostat's volume index (sts_sepr_m) with total sales (sts_setu_m) separates the two."},
  {lead: "Log points (lp):", text: "For small moves (under ~10%), log points behave just like percent changes, except parts add up cleanly: Real output per worker + Implicit price/mix = Total revenue per worker."},
  {lead: "Nearshoring & mirror trade:", text: "Nearshoring means Western European companies shifting IT work to nearby lower-cost countries like Poland. Mirror trade checks both sides of the same border — what Poland says it sold to Germany and what Germany says it bought from Poland."},
  {lead: "Holdout (out-of-sample) check:", text: "A rule found in past data can be coincidence. Fitting a relationship on 2021-2024 data and testing it on unseen 2025+ data checks whether it actually predicts anything."}
])}

## 1. Programming productivity decomposition (${abbr("4Q")} ${abbr("YoY")}, ${abbr("log_pts", "log points")})

When software revenue per worker grows, it splits cleanly into **real output per surveyed worker** (more actual work delivered) plus **implicit price/mix** (higher billing rates or pricier contracts). Joining Eurostat ${refLink("sts_sepr_m")}, ${refLink("sts_setu_m")}, and ${refLink("lfsq_egan22d")} reveals a sharp two-speed split: Germany raises real output while trimming headcount, whereas Poland adds workers without matching real output.

```js
const decompLong = prodDecomp.flatMap((row) => [
  {country: row.entity_name, component: "Real output / worker", value: row.metric_a, total: row.metric_c},
  {country: row.entity_name, component: "Implicit price / mix", value: row.metric_b, total: row.metric_c}
]);
const decompOrder = prodDecomp.map((row) => row.entity_name);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Volume vs. price/mix (${prodDecomp[0]?.period_label ?? ""})</h2>
    <h3>Annual ${abbr("log_pts", "log-point")} changes over trailing 4 quarters. Black diamond = total nominal revenue per worker.</h3>
    <p class="reading"><strong>How to read.</strong> Each bar splits revenue per worker into two pieces that add up to the black diamond. Amber shows real work output per person; blue shows fee increases or contract-mix shifts. A positive amber bar means each worker is producing more.</p>
    ${legend([{name: "Real output / worker", color: "var(--canary)"}, {name: "Implicit price / mix", color: "var(--blue)"}])}
    <div class="chart">${resize((width) => prodDecomp.length ? Plot.plot({
      width,
      height: 280,
      marginLeft: 90,
      marginRight: 28,
      style: plotStyle,
      x: {label: "Annual log-point change (4Q avg)", grid: true},
      y: {domain: decompOrder, label: null},
      color: {domain: ["Real output / worker", "Implicit price / mix"], range: ["var(--canary)", "var(--blue)"]},
      marks: [
        Plot.ruleX([0], {stroke: "var(--reference)"}),
        Plot.barX(decompLong, {x: "value", y: "country", fill: "component", tip: true}),
        Plot.dot(prodDecomp, {x: "metric_c", y: "entity_name", symbol: "diamond", r: 5, fill: "var(--theme-foreground)", stroke: "var(--theme-background-a)", strokeWidth: 1.5, tip: true})
      ]
    }) : emptyState())}</div>
  </div>
  <div class="card">
    <h2>8-quarter headcount vs. output trail</h2>
    <h3>Above the dashed 45° diagonal = rising output per worker. Dot marks the latest quarter.</h3>
    <p class="reading"><strong>How to read.</strong> Each line traces a country over the last 2 years toward its latest dot. Moving <strong>above</strong> the dashed diagonal means software output is growing faster than headcount (rising productivity); moving <strong>below</strong> means headcount grew faster than output.</p>
    <div class="chart">${resize((width) => {
      if (!prodTrail.length) return emptyState();
      const latestPts = [...d3.rollup(prodTrail, (g) => d3.greatest(g, (r) => r.date), (r) => r.entity_code).values()];
      const lo = Math.min(-10, d3.min(prodTrail, (r) => Math.min(r.metric_a, r.metric_b)) ?? -10);
      const hi = Math.max(15, d3.max(prodTrail, (r) => Math.max(r.metric_a, r.metric_b)) ?? 15);
      return Plot.plot({
        width,
        height: 280,
        marginLeft: 48,
        marginRight: 28,
        style: plotStyle,
        x: {label: "4Q headcount YoY (%)", grid: true, domain: [lo, hi]},
        y: {label: "4Q real output YoY (log pts)", grid: true, domain: [lo, hi]},
        marks: [
          Plot.line([[lo, lo], [hi, hi]], {stroke: "var(--reference)", strokeDasharray: "4,3"}),
          Plot.ruleX([0], {stroke: "var(--grid)"}),
          Plot.ruleY([0], {stroke: "var(--grid)"}),
          Plot.line(prodTrail, {x: "metric_a", y: "metric_b", z: "entity_code", stroke: (d) => countryColor(d.entity_code), strokeWidth: 2, sort: "date"}),
          Plot.dot(latestPts, {x: "metric_a", y: "metric_b", fill: (d) => countryColor(d.entity_code), r: 5, stroke: "var(--theme-background-a)", strokeWidth: 1.5, tip: true}),
          Plot.text(latestPts, {x: "metric_a", y: "metric_b", text: "entity_name", dy: -10, fill: "currentColor", fontSize: 11})
        ]
      });
    })}</div>
  </div>
</div>

## 2. Modular-work scissors & regional wage hurdle

Do "modular" desk industries (software, advertising, staffing — where work is easy to outsource or automate) face tighter pricing and volume pressure in Poland than regulated or physical services? And how fast must each Polish region boost productivity just to offset rising IT salaries?

```js
const cohortColors = new Map([
  ["modular_cognitive", {name: "Modular cognitive (J62, M73, N78)", color: "var(--canary)"}],
  ["compute_spine", {name: "Compute & hosting (J63)", color: "var(--aqua)"}],
  ["regulated_or_physical", {name: "Regulated SSC / physical (M69-70.2, M71, N82, H, I)", color: "var(--blue)"}]
]);
const nationalProdRef = regionalHurdle[0]?.metric_d;
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Volume vs. billing-rate scissors (${abbr("PL")} vs. ${abbr("DE")})</h2>
    <h3>9 service sectors (${modular[0]?.period_label ?? ""}). Bottom-left = Poland losing volume share to Germany with weak fee inflation.</h3>
    <p class="reading"><strong>How to read.</strong> Left of zero means Polish real output grew more slowly than Germany's; below zero means Polish billing prices fell ("implied billing deflator" = sales growth minus volume growth). The bottom-left corner is a double squeeze ("scissors"): losing share and pricing power at once. Hover a dot for full sector numbers.</p>
    ${legend([...cohortColors.values()])}
    <div class="chart">${resize((width) => modular.length ? Plot.plot({
      width,
      height: 330,
      marginLeft: 48,
      marginRight: 36,
      style: plotStyle,
      x: {label: "PL minus DE real output YoY (pp)", grid: true},
      y: {label: "PL implied billing deflator YoY (%)", grid: true},
      marks: [
        Plot.ruleX([0], {stroke: "var(--reference)", strokeDasharray: "3,3"}),
        Plot.ruleY([0], {stroke: "var(--reference)", strokeDasharray: "3,3"}),
        Plot.dot(modular, {x: "metric_a", y: "metric_b", fill: (d) => cohortColors.get(d.category)?.color ?? "var(--context)", r: 6, stroke: "var(--theme-background-a)", strokeWidth: 1.5, tip: true, channels: {Sector: "entity_name", "PL Output YoY": (d) => formatChange(d.metric_c), "DE Output YoY": (d) => formatChange(d.metric_d)}}),
        Plot.text(modular, {x: "metric_a", y: "metric_b", text: "entity_code", dy: -10, fontWeight: 600, fill: "currentColor", fontSize: 11})
      ]
    }) : emptyState())}</div>
  </div>
  <div class="card">
    <h2>Regional productivity hurdle (${regionalHurdle[0]?.period_label ?? ""})</h2>
    <h3>${abbr("IT")} wage growth (${abbr("3M")} avg) minus ${abbr("J62")} producer-price (${abbr("SPPI")}) growth (${formatChange(regionalHurdle[0]?.metric_c, " lp")}). Dashed line = national ${abbr("J62")} output/worker (${formatChange(nationalProdRef, " lp")}).</h3>
    <p class="reading"><strong>How to read.</strong> If local IT pay grows 8 points faster than software billing prices, firms need +8 points of extra output per worker just to keep margins steady. Regions to the <strong>right</strong> of the dashed red line (Poland's actual output/worker pace) face a margin squeeze. Amber = major tech hubs.</p>
    <div class="chart">${resize((width) => regionalHurdle.length ? Plot.plot({
      width,
      height: 360,
      marginLeft: 135,
      marginRight: 28,
      style: plotStyle,
      x: {label: "Required productivity growth (log pts)", grid: true},
      y: {domain: regionalHurdle.map((r) => r.region), label: null},
      marks: [
        Plot.ruleX([0], {stroke: "var(--grid)"}),
        isNumber(nationalProdRef) ? Plot.ruleX([nationalProdRef], {stroke: "var(--high)", strokeDasharray: "4,3"}) : null,
        Plot.ruleY(regionalHurdle, {x1: isNumber(nationalProdRef) ? nationalProdRef : 0, x2: "metric_a", y: "region", stroke: "var(--theme-foreground-faint)"}),
        Plot.dot(regionalHurdle, {x: "metric_a", y: "region", fill: (d) => (d.category === "tech_hub" ? "var(--canary)" : "var(--blue)"), r: 4.5, tip: true, channels: {"Wage YoY (lp)": "metric_b", "SPPI YoY (lp)": "metric_c"}})
      ]
    }) : emptyState())}</div>
  </div>
</div>

## 3. Bilateral German-Polish ${abbr("ICT")} trade, capital tilt & cyclicality holdout

```js
const bopLong = bopMirror.flatMap((row) => [
  {date: row.date, period_label: row.period_label, reporter: "Polish-reported exports / DE world imports", share: row.metric_b},
  {date: row.date, period_label: row.period_label, reporter: "German-reported imports from PL / DE world imports", share: row.metric_a}
]);
const trainR = cliHoldout.find((r) => r.category === "train_pre2025")?.metric_c;
const holdoutR = cliHoldout.find((r) => r.category === "holdout_2025plus")?.metric_c;
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Is Germany nearshoring ${abbr("ICT")} to Poland? (${refLink("bop_c6_q")})</h2>
    <h3>Poland's share of German ${abbr("ICT")} services imports (%). Both buyer and seller estimates must rise to confirm nearshoring.</h3>
    <p class="reading"><strong>How to read.</strong> International trade figures often disagree slightly between exporter and importer, so we plot both side by side. If German companies are shifting IT work to Poland, both the amber (Polish-reported) and blue (German-reported) lines should climb together.</p>
    ${legend([{name: "Polish-reported share", color: "var(--canary)"}, {name: "German-reported share", color: "var(--blue)"}])}
    <div class="chart">${resize((width) => bopMirror.length ? Plot.plot({
      width,
      height: 290,
      marginLeft: 44,
      marginRight: 20,
      style: plotStyle,
      x: {type: "utc", label: null},
      y: {label: "Share of DE ICT imports (%)", grid: true},
      marks: [
        Plot.areaY(bopMirror, {x: "date", y1: "metric_a", y2: "metric_b", fill: "var(--normal-band)", fillOpacity: 0.7}),
        Plot.line(bopLong, {x: "date", y: "share", stroke: (d) => (d.reporter.startsWith("Polish") ? "var(--canary)" : "var(--blue)"), strokeWidth: 2, tip: true}),
        Plot.dot(bopLong, {x: "date", y: "share", fill: (d) => (d.reporter.startsWith("Polish") ? "var(--canary)" : "var(--blue)"), r: 3})
      ]
    }) : emptyState())}</div>
  </div>
  <div class="card">
    <h2>Capital replacing recruitment? (${refLink("namq_10_an6")} × ${refLink("jvs_q_r21")})</h2>
    <h3>Last 4 quarters per country. Bottom-right quadrant = rising ${abbr("IP")} investment tilt with falling relative ${abbr("IT")} vacancies.</h3>
    <p class="reading"><strong>How to read.</strong> Moving right means companies are putting a bigger share of their capital spending into software, data, and ${abbr("IP")} rather than buildings or equipment. Moving down means IT job openings are falling relative to the rest of the economy. The <strong>bottom-right</strong> quadrant is the classic "tech spending replacing hiring" zone.</p>
    <div class="chart">${resize((width) => {
      if (!capRecruit.length) return emptyState();
      const latestCap = [...d3.rollup(capRecruit, (g) => d3.greatest(g, (r) => r.date), (r) => r.entity_code).values()];
      return Plot.plot({
        width,
        height: 290,
        marginLeft: 48,
        marginRight: 28,
        style: plotStyle,
        x: {label: "IP vs. total fixed investment tilt (log pts)", grid: true},
        y: {label: "Relative IT vacancy rate YoY (pp)", grid: true},
        marks: [
          Plot.ruleX([0], {stroke: "var(--reference)", strokeDasharray: "3,3"}),
          Plot.ruleY([0], {stroke: "var(--reference)", strokeDasharray: "3,3"}),
          Plot.line(capRecruit, {x: "metric_a", y: "metric_b", z: "entity_code", stroke: (d) => countryColor(d.entity_code), strokeWidth: 1.8, sort: "date"}),
          Plot.dot(latestCap, {x: "metric_a", y: "metric_b", fill: (d) => countryColor(d.entity_code), r: 5, stroke: "var(--theme-background-a)", strokeWidth: 1.5, tip: true}),
          Plot.text(latestCap, {x: "metric_a", y: "metric_b", text: "entity_name", dy: -10, fontSize: 11, fill: "currentColor"})
        ]
      });
    })}</div>
  </div>
</div>

<div class="card">
  <h2>Countercyclical software holdout check (${abbr("DE")} ${abbr("CLI")} vs. future ${abbr("PL")} ${abbr("J62")}/industry)</h2>
  <h3>Training 2021-2024: ${abbr("r", "r")} = ${formatNumber(trainR, 2)}. Holdout 2025+: ${abbr("r", "r")} = ${formatNumber(holdoutR, 2)} (${Math.abs(holdoutR ?? 0) < 0.2 ? "NO PREDICTIVE EDGE out of sample" : "active"}).</h3>
  <p class="reading"><strong>How to read.</strong> Tests a popular claim: when Germany's economic outlook (${abbr("CLI")}) weakens, do German firms outsource more software work to Poland so Polish programming beats Polish factories 3 months later? If the rule worked, dots would slope downward consistently. An out-of-sample correlation (${abbr("r", "r")}) near 0 in 2025+ means the old pattern does not reliably forecast new quarters.</p>
  ${legend([{name: "Training (2021-2024)", color: "var(--blue)"}, {name: "Holdout (2025+)", color: "var(--canary)"}])}
  <div class="chart">${resize((width) => cliHoldout.length ? Plot.plot({
    width,
    height: 280,
    marginLeft: 48,
    marginRight: 24,
    style: plotStyle,
    x: {label: "German OECD CLI 3M change", grid: true},
    y: {label: "Future 3M PL J62 vs. industry outperformance (log pts)", grid: true},
    color: {domain: ["train_pre2025", "holdout_2025plus"], range: ["var(--blue)", "var(--canary)"]},
    marks: [
      Plot.ruleX([0], {stroke: "var(--grid)"}),
      Plot.ruleY([0], {stroke: "var(--grid)"}),
      Plot.dot(cliHoldout, {x: "metric_a", y: "metric_b", fill: "category", r: 4, fillOpacity: 0.75, tip: true}),
      Plot.linearRegressionY(cliHoldout, {x: "metric_a", y: "metric_b", stroke: "category", ci: 0})
    ]
  }) : emptyState())}</div>
</div>

${dataTable(prodDecomp, {
  columns: ["entity_name", "period_label", "metric_a", "metric_b", "metric_c", "metric_d"],
  header: {entity_name: "Country", period_label: "4Q Ending", metric_a: "Real output/worker", metric_b: "Price/mix", metric_c: "Nominal rev/worker", metric_d: "Headcount (lp)"},
  format: {metric_a: (v) => formatChange(v, ""), metric_b: (v) => formatChange(v, ""), metric_c: (v) => formatChange(v, ""), metric_d: (v) => formatChange(v, "")},
  height: 240
})}

${referencesSection(["sts_sepr_m", "sts_setu_m", "sts_sepp_q", "lfsq_egan22d", "bop_c6_q", "namq_10_an6", "jvs_q_r21", "BDL", "CLI", "J62", "log_pts"])}
