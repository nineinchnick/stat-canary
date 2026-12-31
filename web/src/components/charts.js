import * as Plot from "npm:@observablehq/plot@0.6";
import * as d3 from "npm:d3@7";
import {html} from "npm:htl";
import {formatChange, formatNumber, formatPeriod, isNumber} from "./format.js";
import {emptyState, legend} from "./ui.js";

const plotStyle = {fontFamily: "var(--sans-serif)", fontSize: "12px", overflow: "visible"};
const narrow = 420;
const halo = {fill: "currentColor", stroke: "var(--theme-background-alt)", strokeWidth: 4};
const watchThreshold = 1.5;
const breakoutThreshold = 2;

/**
 * Line chart with one line per series, a crosshair, and names at the line ends.
 * `series` returns the key of a row, while `name` and `color` map that key to its label and CSS color.
 * Lines break where periods are missing, unless `connectGaps` is set.
 */
export function trendChart(rows, options) {
  const {
    y = "value", series, name = String, color, width, height = 340, frequency = "M", formatY = (value) => formatNumber(value),
    yLabel = null, yDomain, reference, events = [], emptyHint, isFocus = () => true, isLabelled = () => true, showsLegend = true, connectGaps = false
  } = options;
  const points = d3.sort(rows.filter((row) => isNumber(row[y])), (row) => isFocus(series(row)), (row) => row.date);
  if (!points.length) return emptyState(undefined, emptyHint);

  const keys = [...new Set(points.map(series))];
  const periodCount = new Set(points.map((row) => +row.date)).size;
  const latest = [...d3.rollup(points, (group) => d3.greatest(group, (row) => row.date), series).values()];
  const labelled = width < narrow ? [] : latest.filter((row) => isLabelled(series(row)));
  const lastDate = d3.max(points, (row) => row.date);
  const labelWidth = (d3.max(labelled, (row) => name(series(row)).length) ?? 0) * 6.6;
  const stroke = {value: (row) => color(series(row)), scale: null};
  const strokeWidth = (row) => (isFocus(series(row)) ? 2.25 : 1.4);
  const showsMarkers = periodCount <= 8;

  const chart = Plot.plot({
    width,
    height,
    marginLeft: d3.max(points, (row) => Math.abs(row[y])) >= 100_000 ? 60 : 48,
    marginRight: labelled.length ? labelWidth + 34 : 24,
    marginTop: events.length ? 22 : 12,
    marginBottom: 36,
    style: plotStyle,
    x: {type: "utc", label: null, ticks: Math.min(periodCount, Math.max(3, Math.floor(width / 110)))},
    y: {label: yLabel, domain: yDomain, nice: true, ticks: 5, zero: false},
    marks: [
      Plot.gridY({stroke: "var(--grid)", strokeOpacity: 1, ticks: 5}),
      Plot.axisX({tickSize: 0, ...(periodCount <= 8 ? {ticks: distinctDates(points), tickFormat: (date) => formatPeriod(date, frequency)} : {})}),
      Plot.axisY({tickSize: 0, ticks: 5, label: yLabel}),
      reference == null ? null : referenceRule(reference, "y"),
      events.map((event) => eventLine(event)),
      periodCount > 1
        ? Plot.line(connectGaps ? points : breakAtGaps(points, y, series), {x: "date", y, z: series, stroke, strokeWidth, strokeLinejoin: "round", strokeLinecap: "round"})
        : null,
      Plot.dot(showsMarkers ? points : latest, {x: "date", y, fill: stroke, r: showsMarkers ? 3.5 : 4, stroke: "var(--theme-background-alt)", strokeWidth: 1.5}),
      reference == null ? null : referenceLabel(reference, "y"),
      Plot.dot(labelled, spreadLabels({x: () => lastDate, y, fill: stroke, r: 3, dx: 14, symbol: "square"})),
      Plot.text(labelled, spreadLabels({x: () => lastDate, y, text: (row) => name(series(row)), textAnchor: "start", dx: 21, fill: "currentColor"})),
      Plot.ruleX(points, Plot.pointerX({x: "date", stroke: "var(--theme-foreground-faint)"})),
      Plot.dot(points, Plot.pointer({x: "date", y, fill: stroke, r: 5, stroke: "var(--theme-background-alt)", strokeWidth: 2})),
      tooltip(points, {
        x: "date",
        y,
        channels: {
          Series: (row) => name(series(row)),
          Period: (row) => formatPeriod(row.date, row.frequency ?? frequency),
          Value: (row) => formatY(row[y], row),
          ...options.channels
        }
      })
    ]
  });
  const legendKeys = keys.filter(isLabelled);
  const needsLegend = showsLegend && legendKeys.length > 1 && !labelled.length;
  return html`<div class="chart">
    ${needsLegend ? legend(legendKeys.map((key) => ({name: name(key), color: color(key)}))) : null}
    ${chart}
    ${periodCount < 3 ? html`<p class="chart-note">Only ${periodCount} ${periodCount === 1 ? "period is" : "periods are"} loaded so far, so this is not a trend yet.</p>` : null}
  </div>`;
}

export function zScoreChart(rows, {width, name}) {
  const scored = d3.sort(rows.filter((row) => isNumber(row.z_score)), (row) => -row.z_score);
  if (!scored.length) return emptyState("No scored series in this slice", "A z-score needs a complete 2019-2024 baseline.");

  const names = new Map(scored.map((row) => [row.series_id, name(row)]));
  const limit = Math.min(8, Math.max(3, d3.max(scored, (row) => Math.abs(row.z_score))));
  const clampZ = (row) => Math.max(-limit, Math.min(limit, row.z_score));
  const fill = {value: (row) => statusColor(row.status), scale: null};
  const isNarrow = width < 640;
  const labelWidth = Math.min(width * 0.42, 330);
  return Plot.plot({
    width,
    height: scored.length * (isNarrow ? 40 : 24) + 60,
    marginLeft: isNarrow ? 8 : labelWidth,
    marginRight: 48,
    marginTop: 34,
    marginBottom: 20,
    style: plotStyle,
    x: {domain: [-limit, limit], label: null},
    y: {type: "band", domain: scored.map((row) => row.series_id), label: null, axis: isNarrow ? null : "left"},
    marks: [
      Plot.gridX({stroke: "var(--grid)", strokeOpacity: 1}),
      Plot.axisX({anchor: "top", tickSize: 0, ticks: 6, label: isNarrow ? "Z-score" : "Standard deviations from the 2019-2024 mean", labelAnchor: "center", labelArrow: "none"}),
      isNarrow ? null : Plot.axisY({tickSize: 0, tickFormat: (id) => names.get(id), lineWidth: labelWidth / 12.5, textOverflow: "ellipsis"}),
      Plot.ruleX([0], {stroke: "var(--reference)"}),
      Plot.ruleX([-breakoutThreshold, breakoutThreshold], {stroke: "var(--reference)", strokeDasharray: "6,4"}),
      Plot.ruleX([-watchThreshold, watchThreshold], {stroke: "var(--reference)", strokeOpacity: 0.45, strokeDasharray: "6,4"}),
      isNarrow ? Plot.text(scored, {y: "series_id", text: (row) => names.get(row.series_id), frameAnchor: "left", dy: -14, lineWidth: width / 13, textOverflow: "ellipsis", ...halo}) : null,
      Plot.ruleY(scored, {y: "series_id", x1: 0, x2: clampZ, stroke: fill, strokeWidth: 2}),
      Plot.dot(scored, {y: "series_id", x: clampZ, fill, r: 5, stroke: "var(--theme-background-alt)", strokeWidth: 1.5}),
      Plot.text(scored.filter((row) => row.status !== "NORMAL"), {
        y: "series_id",
        x: clampZ,
        text: (row) => formatChange(row.z_score, "", 1),
        textAnchor: "start",
        dx: 10,
        ...halo,
        filter: (row) => row.z_score > 0
      }),
      Plot.text(scored.filter((row) => row.status !== "NORMAL"), {
        y: "series_id",
        x: clampZ,
        text: (row) => formatChange(row.z_score, "", 1),
        textAnchor: "end",
        dx: -10,
        ...halo,
        filter: (row) => row.z_score <= 0
      }),
      Plot.tip(scored, Plot.pointerY({
        y: "series_id",
        x: clampZ,
        channels: {
          Series: (row) => names.get(row.series_id),
          "Z-score": (row) => formatChange(row.z_score, "", 2),
          "3-month YoY": (row) => formatNumber(row.yoy_3m),
          "Baseline mean": (row) => formatNumber(row.baseline_mean),
          "Baseline SD": (row) => formatNumber(row.baseline_sd)
        },
        format: {x: false, y: false}
      }))
    ]
  });
}

export function rankedBars(rows, {width, y, x, color, formatX, reference, channels}) {
  const ranked = d3.sort(rows.filter((row) => isNumber(row[x])), (row) => -row[x]);
  if (!ranked.length) return emptyState();

  const fill = {value: color, scale: null};
  const labelWidth = Math.min(width * 0.45, 300);
  const [lowest, highest] = d3.extent([0, ...ranked.map((row) => row[x])]);
  const plotWidth = Math.max(width - labelWidth - 52, 120);
  const valueLabelRoom = lowest < 0 ? ((highest - lowest) * 60) / (plotWidth - 60) : 0;
  return Plot.plot({
    width,
    height: ranked.length * 28 + 44,
    marginLeft: labelWidth,
    marginRight: 52,
    marginTop: 26,
    marginBottom: 6,
    style: plotStyle,
    x: {domain: [lowest - valueLabelRoom, highest], label: null, axis: null},
    y: {type: "band", domain: ranked.map((row) => row[y]), label: null, padding: 0.3},
    marks: [
      Plot.axisY({tickSize: 0, lineWidth: labelWidth / 13}),
      Plot.barX(ranked, {y, x, fill, rx2: 3, filter: (row) => row[x] >= 0}),
      Plot.barX(ranked, {y, x, fill, rx1: 3, filter: (row) => row[x] < 0}),
      Plot.ruleX([0], {stroke: "var(--reference)"}),
      reference && isNumber(reference.value) ? [referenceRule(reference, "x"), referenceLabel(reference, "x")] : null,
      Plot.text(ranked, {y, x, text: (row) => formatX(row[x]), textAnchor: "start", dx: 6, ...halo, filter: (row) => row[x] >= 0}),
      Plot.text(ranked, {y, x, text: (row) => formatX(row[x]), textAnchor: "end", dx: -6, ...halo, filter: (row) => row[x] < 0}),
      Plot.tip(ranked, Plot.pointerY({y, x, channels: {Name: y, Value: (row) => formatX(row[x]), ...channels}, format: {x: false, y: false}}))
    ]
  });
}

export function gapChart(rows, {width, name}) {
  if (!rows.length) return emptyState();
  const ranked = d3.sort(rows, (row) => -row.gap);
  return html`<div class="chart">
    ${legend([{name: "Total", color: "var(--reference)"}, {name: "Under 25", color: "var(--canary)"}])}
    ${Plot.plot({
      width,
      height: ranked.length * 34 + 40,
      marginLeft: Math.min(130, width * 0.32),
      marginRight: 60,
      marginTop: 24,
      marginBottom: 8,
      style: plotStyle,
      x: {label: null, domain: [0, d3.max(ranked, (row) => row.youth)], nice: true},
      y: {type: "band", domain: ranked.map((row) => row.country_code), label: null},
      marks: [
        Plot.gridX({stroke: "var(--grid)", strokeOpacity: 1, ticks: 5}),
        Plot.axisX({anchor: "top", tickSize: 0, ticks: 5, tickFormat: (value) => `${value}%`}),
        Plot.axisY({tickSize: 0, tickFormat: name}),
        Plot.ruleY(ranked, {y: "country_code", x1: "total", x2: "youth", stroke: "var(--context)", strokeWidth: 3}),
        Plot.dot(ranked, {y: "country_code", x: "total", fill: "var(--reference)", r: 5}),
        Plot.dot(ranked, {y: "country_code", x: "youth", fill: "var(--canary)", r: 5}),
        Plot.text(ranked, {y: "country_code", x: "youth", text: (row) => formatChange(row.gap, "pp"), textAnchor: "start", dx: 10}),
        Plot.tip(ranked, Plot.pointerY({
          y: "country_code",
          x: "youth",
          channels: {
            Country: (row) => name(row.country_code),
            Period: (row) => formatPeriod(row.date),
            Total: (row) => `${formatNumber(row.total)}%`,
            "Under 25": (row) => `${formatNumber(row.youth)}%`,
            Ratio: (row) => `${formatNumber(row.youth / row.total)}x`
          },
          format: {x: false, y: false}
        }))
      ]
    })}
  </div>`;
}

export function crossoverChart(rows, {width, height = 360}) {
  const points = d3.sort(rows.filter((row) => isNumber(row.saar_3m) && isNumber(row.yoy_12m)), (row) => row.date);
  if (points.length < 2) return emptyState("Not enough history for a crossover", "The 12-month rate needs at least 13 months of data.");

  const crossings = points.filter((row, i) => i && Math.sign(row.saar_3m - row.yoy_12m) !== Math.sign(points[i - 1].saar_3m - points[i - 1].yoy_12m));
  return html`<div class="chart">
    ${legend([{name: "3-month annualized rate (SAAR)", color: "var(--canary)"}, {name: "12-month rate (YoY)", color: "var(--reference)"}])}
    ${legend([{name: "Accelerating: 3M above 12M", color: "var(--high)"}, {name: "Decelerating: 3M below 12M", color: "var(--low)"}], {area: true})}
    ${Plot.plot({
      width,
      height,
      marginLeft: 48,
      marginRight: 20,
      marginBottom: 36,
      style: plotStyle,
      x: {type: "utc", label: null, ticks: Math.max(3, Math.floor(width / 110))},
      y: {label: null, nice: true},
      marks: [
        Plot.gridY({stroke: "var(--grid)", strokeOpacity: 1, ticks: 6}),
        Plot.axisX({tickSize: 0}),
        Plot.axisY({tickSize: 0, ticks: 6, tickFormat: (value) => `${value}%`}),
        Plot.ruleY([0], {stroke: "var(--reference)"}),
        Plot.differenceY(points, {x: "date", y1: "yoy_12m", y2: "saar_3m", positiveFill: "var(--high)", negativeFill: "var(--low)", fillOpacity: 0.18, stroke: "none"}),
        Plot.lineY(breakAtGaps(points, "yoy_12m"), {x: "date", y: "yoy_12m", stroke: "var(--reference)", strokeWidth: 2}),
        Plot.lineY(breakAtGaps(points, "saar_3m"), {x: "date", y: "saar_3m", stroke: "var(--canary)", strokeWidth: 2}),
        Plot.dot(crossings, {x: "date", y: "yoy_12m", fill: "var(--theme-background-alt)", stroke: "var(--reference)", strokeWidth: 1.5, r: 4}),
        Plot.ruleX(points, Plot.pointerX({x: "date", stroke: "var(--theme-foreground-faint)"})),
        Plot.tip(points, Plot.pointerX({
          x: "date",
          y: "saar_3m",
          channels: {
            Period: (row) => formatPeriod(row.date),
            "3M SAAR": (row) => formatChange(row.saar_3m),
            "12M YoY": (row) => formatChange(row.yoy_12m),
            Spread: (row) => formatChange(row.saar_3m - row.yoy_12m, "pp")
          },
          format: {x: false, y: false}
        }))
      ]
    })}
  </div>`;
}

export function sparkline(rows, {width = 150, height = 32, y = "value"} = {}) {
  const points = d3.sort(rows.filter((row) => isNumber(row[y])), (row) => row.date);
  if (points.length < 3) return null;
  return Plot.plot({
    width,
    height,
    margin: 5,
    axis: null,
    marks: [
      Plot.lineY(points, {x: "date", y, stroke: "var(--context)", strokeWidth: 1.5}),
      Plot.dot(points.slice(-1), {x: "date", y, fill: "var(--canary)", r: 4})
    ]
  });
}

function tooltip(points, options) {
  return Plot.tip(points, Plot.pointer({...options, format: {x: false, y: false}}));
}

function statusColor(status) {
  return {
    "BREAKOUT HIGH": "var(--high)",
    "WATCH HIGH": "var(--high-soft)",
    "WATCH LOW": "var(--low-soft)",
    "BREAKOUT LOW": "var(--low)"
  }[status] ?? "var(--neutral)";
}

function referenceRule({value}, axis) {
  const options = {stroke: "var(--reference)", strokeWidth: 1.5, strokeDasharray: "6,4"};
  return axis === "x" ? Plot.ruleX([value], options) : Plot.ruleY([value], options);
}

function referenceLabel({value, label}, axis) {
  if (axis === "x") return Plot.text([label], {x: value, frameAnchor: "top", dy: -16, text: String});
  return Plot.text([label], {y: value, frameAnchor: "left", textAnchor: "start", lineAnchor: "bottom", dx: 4, dy: -4, ...halo, text: String});
}

function eventLine({date, label}) {
  return [
    Plot.ruleX([date], {stroke: "var(--reference)", strokeWidth: 1.5, strokeDasharray: "6,4"}),
    Plot.text([label], {x: date, frameAnchor: "top", textAnchor: "end", dx: -6, dy: -2, text: String})
  ];
}

function distinctDates(rows) {
  return d3.sort(new Map(rows.map((row) => [+row.date, row.date])).values());
}

function breakAtGaps(rows, y, series = () => null) {
  return d3.groups(rows, series).flatMap(([, group]) => {
    const step = d3.median(d3.pairs(group), ([previous, next]) => next.date - previous.date);
    return group.flatMap((row, i) => {
      const previous = group[i - 1];
      if (!previous || row.date - previous.date <= step * 2.2) return [row];
      return [{...previous, date: new Date((+previous.date + +row.date) / 2), [y]: NaN}, row];
    });
  });
}

/** Pushes line-end labels apart vertically, so converging series stay readable. */
function spreadLabels(options) {
  const spacing = 14;
  return Plot.initializer(options, (data, facets, channels, scales, dimensions) => {
    const positions = Float64Array.from(channels.y.value, (value) => scales.y(value));
    const bottom = dimensions.height - dimensions.marginBottom;
    for (const index of facets) {
      const order = d3.sort(index, (i) => positions[i]);
      order.forEach((i, rank) => {
        if (rank) positions[i] = Math.max(positions[i], positions[order[rank - 1]] + spacing);
      });
      let limit = bottom;
      for (const i of order.reverse()) {
        positions[i] = Math.min(positions[i], limit);
        limit = positions[i] - spacing;
      }
    }
    return {data, facets, channels: {y: {value: positions}}};
  });
}
