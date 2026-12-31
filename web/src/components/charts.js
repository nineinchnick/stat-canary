import * as Plot from "npm:@observablehq/plot@0.6";
import * as d3 from "npm:d3@7";
import {html} from "npm:htl";
import {changeUnit, formatChange, formatNumber, formatPeriod, isNumber} from "./format.js";
import {momentumCrossings} from "./selectors.js";
import {emptyState, legend} from "./ui.js";

const plotStyle = {fontFamily: "var(--sans-serif)", fontSize: "12px", overflow: "visible"};
const narrow = 420;
const halo = {fill: "currentColor", stroke: "var(--theme-background-alt)", strokeWidth: 4};
const wideHalo = {...halo, strokeWidth: 8};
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
  const labelCandidates = latest.filter((row) => isLabelled(series(row)));
  const labelWidth = textWidth(labelCandidates.map((row) => name(series(row))));
  const labelled = width < narrow || labelWidth + 34 > width * 0.4 ? [] : labelCandidates;
  const lastDate = d3.max(points, (row) => row.date);
  const stroke = {value: (row) => color(series(row)), scale: null};
  const strokeWidth = (row) => (isFocus(series(row)) ? 2.25 : 1.4);
  const showsMarkers = periodCount <= 8;
  const marginLeft = d3.max(points, (row) => Math.abs(row[y])) >= 100_000 ? 60 : 48;
  const marginRight = labelled.length ? labelWidth + 34 : 28;
  const formatTick = (date) => formatPeriod(date, frequency);
  const periodTicks = thinTicks(distinctDates(points), width - marginLeft - marginRight, formatTick);

  const chart = Plot.plot({
    width,
    height,
    marginLeft,
    marginRight,
    marginTop: events.length ? 22 : 12,
    marginBottom: 36,
    style: plotStyle,
    x: {type: "utc", axis: null, label: null},
    y: {axis: null, label: yLabel, domain: yDomain, nice: true, zero: false},
    marks: [
      Plot.gridY({stroke: "var(--grid)", strokeOpacity: 1, ticks: 5}),
      Plot.axisX({tickSize: 0, label: null, ...(showsMarkers ? {ticks: periodTicks, tickFormat: formatTick} : {ticks: timeTickCount(width)})}),
      Plot.axisY({tickSize: 0, ticks: 5, label: yLabel}),
      reference == null ? null : referenceRule(reference, "y"),
      events.map((event) => eventLine(event, d3.extent(points, (row) => row.date))),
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
  const labelWidth = textWidth([...names.values()]) + 20;
  const isNarrow = width < 640 || labelWidth > width * 0.5;
  const marginLeft = isNarrow ? 8 : labelWidth;
  const marginRight = isNarrow ? 8 : 16;
  const plotWidth = width - marginLeft - marginRight;
  const valueLabelRoom = 46;
  const reach = (limit * plotWidth) / (plotWidth - 2 * valueLabelRoom);
  const flagged = scored.filter((row) => row.status !== "NORMAL");
  const valueLabel = {y: "series_id", x: clampZ, text: (row) => formatChange(row.z_score, "", 1), fontWeight: 600, ...wideHalo};
  const heading = {frameAnchor: "top", lineAnchor: "bottom", dy: -26};
  return Plot.plot({
    width,
    height: scored.length * (isNarrow ? 40 : 24) + 72,
    marginLeft,
    marginRight,
    marginTop: 52,
    marginBottom: 20,
    style: plotStyle,
    x: {domain: [-reach, reach], axis: null, label: null},
    y: {type: "band", domain: scored.map((row) => row.series_id), axis: null, label: null},
    marks: [
      Plot.rect([0], {x1: () => -watchThreshold, x2: () => watchThreshold, fill: "var(--normal-band)"}),
      Plot.axisX({anchor: "top", tickSize: 0, ticks: d3.ticks(-limit, limit, 6), tickFormat: (z) => formatChange(z, "", 0).replace("+0", "0"), label: null}),
      isNarrow ? null : Plot.axisY({tickSize: 0, label: null, tickFormat: (id) => names.get(id)}),
      Plot.text([isNarrow ? "← Slower / lower" : "← Slower / lower than 2019-24"], {...heading, frameAnchor: "top-left", text: String, fill: "var(--low)", fontWeight: 600}),
      Plot.text([isNarrow ? "Normal" : "Normal range"], {...heading, x: () => 0, text: String, fill: "var(--reference)"}),
      Plot.text([isNarrow ? "Faster / higher →" : "Faster / higher than 2019-24 →"], {...heading, frameAnchor: "top-right", text: String, fill: "var(--high)", fontWeight: 600}),
      Plot.ruleX([0], {stroke: "var(--reference)"}),
      Plot.ruleX([-breakoutThreshold, breakoutThreshold], {stroke: "var(--reference)", strokeDasharray: "6,4"}),
      isNarrow ? Plot.text(scored, {y: "series_id", text: (row) => names.get(row.series_id), frameAnchor: "left", dy: -14, ...wideHalo}) : null,
      Plot.ruleY(scored, {y: "series_id", x1: 0, x2: clampZ, stroke: fill, strokeWidth: 2}),
      Plot.dot(scored, {y: "series_id", x: clampZ, fill, r: 5, stroke: "var(--theme-background-alt)", strokeWidth: 1.5}),
      Plot.text(flagged, {...valueLabel, textAnchor: "start", dx: 10, filter: (row) => row.z_score > 0}),
      Plot.text(flagged, {...valueLabel, textAnchor: "end", dx: -10, filter: (row) => row.z_score <= 0}),
      Plot.tip(scored, Plot.pointerY({
        y: "series_id",
        x: clampZ,
        channels: {
          Series: (row) => names.get(row.series_id),
          "Z-score": (row) => formatChange(row.z_score, "", 2),
          "Latest YoY": (row) => formatChange(row.yoy_latest, changeUnit(row.unit), 2),
          "Usual YoY": (row) => formatChange(row.baseline_mean, changeUnit(row.unit), 2),
          "Usual swing (SD)": (row) => `${formatNumber(row.baseline_sd, 2)} ${changeUnit(row.unit)}`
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
  const labelWidth = Math.min(width * 0.45, textWidth(ranked.map((row) => row[y])) + 20);
  const marginRight = textWidth(ranked.map((row) => formatX(row[x]))) + 14;
  const [lowest, highest] = d3.extent([0, ...ranked.map((row) => row[x])]);
  const plotWidth = Math.max(width - labelWidth - marginRight, 120);
  const valueLabelRoom = lowest < 0 ? ((highest - lowest) * 60) / (plotWidth - 60) : 0;
  const referencePosition = (reference?.value - lowest) / (highest - lowest);
  return Plot.plot({
    width,
    height: ranked.length * 28 + 44,
    marginLeft: labelWidth,
    marginRight,
    marginTop: 26,
    marginBottom: 6,
    style: plotStyle,
    x: {domain: [lowest - valueLabelRoom, highest], label: null, axis: null},
    y: {type: "band", domain: ranked.map((row) => row[y]), axis: null, label: null, padding: 0.3},
    marks: [
      Plot.axisY({tickSize: 0, label: null, lineWidth: labelWidth / 13}),
      Plot.barX(ranked, {y, x, fill, rx2: 3, filter: (row) => row[x] >= 0}),
      Plot.barX(ranked, {y, x, fill, rx1: 3, filter: (row) => row[x] < 0}),
      Plot.ruleX([0], {stroke: "var(--reference)"}),
      reference && isNumber(reference.value) ? [referenceRule(reference, "x"), referenceLabel(reference, "x", anchorNearEdge(referencePosition))] : null,
      Plot.text(ranked, {y, x, text: (row) => formatX(row[x]), textAnchor: "start", dx: 6, ...wideHalo, filter: (row) => row[x] >= 0}),
      Plot.text(ranked, {y, x, text: (row) => formatX(row[x]), textAnchor: "end", dx: -6, ...wideHalo, filter: (row) => row[x] < 0}),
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
      marginLeft: textWidth(ranked.map((row) => name(row.country_code))) + 20,
      marginRight: 72,
      marginTop: 24,
      marginBottom: 8,
      style: plotStyle,
      x: {axis: null, label: null, domain: [0, d3.max(ranked, (row) => row.youth)], nice: true},
      y: {type: "band", axis: null, domain: ranked.map((row) => row.country_code), label: null},
      marks: [
        Plot.gridX({stroke: "var(--grid)", strokeOpacity: 1, ticks: 5}),
        Plot.axisX({anchor: "top", tickSize: 0, ticks: 5, label: null, tickFormat: (value) => `${value}%`}),
        Plot.axisY({tickSize: 0, label: null, tickFormat: name}),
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

export function crossoverChart(rows, {width, height = 360, changeSuffix = "%"}) {
  const points = d3.sort(rows.filter((row) => isNumber(row.saar_3m) && isNumber(row.yoy_12m)), (row) => row.date);
  if (points.length < 2) return emptyState("Not enough history for a crossover", "The 12-month rate needs at least 13 months of data.");

  const crossings = momentumCrossings(points);
  return html`<div class="chart">
    ${legend([{name: "3-month annualized change (SAAR)", color: "var(--canary)"}, {name: "12-month change (YoY)", color: "var(--reference)"}])}
    ${legend([{name: "Accelerating: 3M above 12M", color: "var(--high)"}, {name: "Decelerating: 3M below 12M", color: "var(--low)"}], {area: true})}
    ${Plot.plot({
      width,
      height,
      marginLeft: changeSuffix === "%" ? 48 : 58,
      marginRight: 28,
      marginBottom: 36,
      style: plotStyle,
      x: {type: "utc", axis: null, label: null},
      y: {axis: null, label: null, nice: true},
      marks: [
        Plot.gridY({stroke: "var(--grid)", strokeOpacity: 1, ticks: 6}),
        Plot.axisX({tickSize: 0, label: null, ticks: timeTickCount(width)}),
        Plot.axisY({tickSize: 0, label: null, ticks: 6, tickFormat: (value) => (changeSuffix === "%" ? `${value}%` : `${value} ${changeSuffix}`)}),
        Plot.ruleY([0], {stroke: "var(--reference)"}),
        Plot.differenceY(points, {x: "date", y1: "yoy_12m", y2: "saar_3m", positiveFill: "var(--high)", negativeFill: "var(--low)", fillOpacity: 0.18, stroke: "none"}),
        Plot.lineY(breakAtGaps(points, "yoy_12m"), {x: "date", y: "yoy_12m", stroke: "var(--reference)", strokeWidth: 2}),
        Plot.lineY(breakAtGaps(points, "saar_3m"), {x: "date", y: "saar_3m", stroke: "var(--canary)", strokeWidth: 2}),
        Plot.dot(crossings, {x: "date", y: "yoy_12m", fill: {value: (row) => (row.saar_3m > row.yoy_12m ? "var(--high)" : "var(--low)"), scale: null}, stroke: "var(--theme-background-alt)", strokeWidth: 1.5, r: 5}),
        Plot.ruleX(points, Plot.pointerX({x: "date", stroke: "var(--theme-foreground-faint)"})),
        Plot.tip(points, Plot.pointerX({
          x: "date",
          y: "saar_3m",
          channels: {
            Period: (row) => formatPeriod(row.date),
            "3M SAAR": (row) => formatChange(row.saar_3m, changeSuffix),
            "12M YoY": (row) => formatChange(row.yoy_12m, changeSuffix),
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

function referenceLabel({value, label}, axis, textAnchor = "middle") {
  if (axis === "x") return Plot.text([label], {x: () => value, frameAnchor: "top", textAnchor, dy: -16, text: String});
  return Plot.text([label], {y: () => value, frameAnchor: "left", textAnchor: "start", lineAnchor: "bottom", dx: 4, dy: -4, ...halo, text: String});
}

function eventLine({date, label}, [first, last]) {
  const isEarly = date - first < (last - first) / 3;
  return [
    Plot.ruleX([date], {stroke: "var(--reference)", strokeWidth: 1.5, strokeDasharray: "6,4"}),
    Plot.text([label], {x: () => date, frameAnchor: "top", textAnchor: isEarly ? "start" : "end", dx: isEarly ? 6 : -6, dy: -2, text: String})
  ];
}

function anchorNearEdge(position) {
  if (position < 0.3) return "start";
  return position > 0.7 ? "end" : "middle";
}

/** Upper estimate for the 12px interface font, because SVG text cannot be measured before it is rendered. */
function textWidth(labels) {
  return (d3.max(labels, (label) => String(label).length) ?? 0) * 6.7;
}

function timeTickCount(width) {
  return Math.max(3, Math.floor(width / 110));
}

function thinTicks(dates, plotWidth, formatTick) {
  const step = Math.ceil((dates.length * (textWidth(dates.map(formatTick)) + 12)) / plotWidth);
  return dates.filter((date, i) => (dates.length - 1 - i) % step === 0);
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
