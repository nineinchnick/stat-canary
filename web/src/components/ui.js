import * as Inputs from "npm:@observablehq/inputs";
import * as d3 from "npm:d3@7";
import {html} from "npm:htl";
import {formatNumber, formatPeriodText, isNumber} from "./format.js";
import {annotateText} from "./glossary.js";
import {humanize} from "./theme.js";

export function provenance([meta]) {
  if (!meta) return emptyState("No export metadata", "meta.json is empty, so the data vintage is unknown.");
  const isSample = /sample/i.test(meta.sources);
  const builtAt = d3.utcFormat("%-d %b %Y, %H:%M UTC")(new Date(meta.generated_at));
  return html`<div>
    <div class="provenance">
      <span>Data through <strong>${formatPeriodText(meta.latest_period)}</strong></span>
      <span>Exported ${builtAt}</span>
      <span>${annotateText(meta.sources)}</span>
      <span>Hover dotted acronyms for definitions · <a href="./methodology#glossary">Glossary</a></span>
    </div>
    ${isSample ? html`<div class="callout"><p><strong>Sample data.</strong> This build uses synthetic fixtures. Do not cite any number on this page.</p></div>` : null}
  </div>`;
}

export function tile({label, value, note, chart}) {
  return html`<div class="tile">
    <span class="tile-label">${label}</span>
    <span class="tile-value">${value}</span>
    ${chart ?? null}
    <span class="tile-note">${note}</span>
  </div>`;
}

export function canaryCard(card) {
  return html`<article class=${`canary-card canary-tone-${card.tone ?? "neutral"}`}>
    <div class="canary-head">
      <span class=${`badge canary-verdict canary-verdict-${card.tone ?? "neutral"}`}>${card.verdict}</span>
      <span class="period">${card.period_label}</span>
    </div>
    <h3><a href=${card.page_link}>${annotateText(card.title)}</a></h3>
    <div class="canary-metrics">
      <div>
        <span class="tile-label">${annotateText(card.primary_label)}</span>
        <strong class="canary-metric-val">${annotateText(card.primary_value)}</strong>
      </div>
      <div>
        <span class="tile-label">${annotateText(card.comparison_label)}</span>
        <strong class="canary-metric-val">${annotateText(card.comparison_value)}</strong>
      </div>
    </div>
    <p class="canary-spread">${annotateText(card.spread_label)}</p>
    <p class="canary-summary">${annotateText(card.summary)}</p>
    <p class="canary-caveat"><strong>Check:</strong> ${annotateText(card.counterevidence)}</p>
    <a class="canary-link" href=${card.page_link}>Inspect underlying series →</a>
  </article>`;
}

export function coverageStrip([meta]) {
  if (!meta) return html`<span></span>`;
  return html`<div class="coverage-strip">
    <span><strong>Warehouse coverage:</strong> ${formatNumber(meta.series_count, 0)} series</span>
    <span>${formatNumber(meta.observation_count, 0)} observations</span>
    <span>${formatNumber(meta.country_count, 0)} countries</span>
    <span>Latest observation: ${formatPeriodText(meta.latest_period)}</span>
  </div>`;
}

export function takeaways(title, items) {
  const known = items.filter(Boolean);
  if (!known.length) return html`<span></span>`;
  return html`<section class="takeaways">
    <h2>${title}</h2>
    <ul>${known.map(({lead, detail}) => html`<li><strong>${annotateText(lead)}</strong> ${annotateText(detail)}</li>`)}</ul>
  </section>`;
}

export function emptyState(title = "No observations match", hint = "Widen the filters. If the slice is still empty, the backfill has not reached it yet.") {
  return html`<div class="empty"><p><strong>${title}</strong></p><p>${hint}</p></div>`;
}

export function legend(items, {area = false} = {}) {
  return html`<div class="legend">${items.map(
    ({name, color}) => html`<span><i class=${area ? "area" : ""} style=${{background: color}}></i>${annotateText(name)}</span>`
  )}</div>`;
}

export function missingNote(names, subject) {
  return names.length ? html`<p class="chart-note">No ${subject} data for ${names.join(", ")}.</p>` : html`<span></span>`;
}

export function dataTable(rows, {columns, header, format, align, width, sort, reverse, height = 520}) {
  if (!rows.length) return emptyState();
  const table = Inputs.table(rows, {
    columns, header, format, align, width, sort, reverse,
    rows: 40,
    maxHeight: height,
    select: false,
    layout: "auto"
  });
  return html`<div class="table-wrap">${table}</div>`;
}

export function chartData(rows, {filename, ...options}) {
  const details = html`<details class="chart-data"><summary>Data table (${rows.length.toLocaleString("en-US")} rows)</summary></details>`;
  const showTable = () => {
    if (!details.open || details.childElementCount > 1) return;
    details.append(downloadLink(rows, options.columns, filename), dataTable(rows, options));
  };
  details.addEventListener("toggle", showTable);
  return details;
}

export function statusBadge(status) {
  const normalized = String(status ?? "");
  if (normalized === "STALE") return html`<span class="badge badge-normal">Stale</span>`;
  if (normalized === "NO BASELINE") return html`<span class="badge badge-normal">No baseline</span>`;
  const [level, direction] = normalized.split(" ");
  if (!direction) return html`<span class="badge badge-normal">Normal</span>`;
  const isHigh = direction === "HIGH";
  return html`<span class=${`badge badge-${level.toLowerCase()} badge-${isHigh ? "up" : "down"}`}>${isHigh ? "▲" : "▼"} ${humanize(status)}</span>`;
}

export function signalBadge(signal) {
  const tone = signalTone(signal);
  const icon = {up: "▲ ", down: "▼ ", flat: ""}[tone];
  return html`<span class=${`badge badge-text badge-${tone}`}>${icon}${humanize(signal).replace("(yoy", "(YoY")}</span>`;
}

export function zScoreCell(z) {
  if (!isNumber(z)) return html`<span class="period">no baseline</span>`;
  const reach = Math.min(Math.abs(z) / 4, 1) * 50;
  const isStrong = Math.abs(z) >= 1.5;
  const color = z > 0 ? (isStrong ? "var(--high)" : "var(--high-soft)") : isStrong ? "var(--low)" : "var(--low-soft)";
  const bar = {left: `${z > 0 ? 50 : 50 - reach}%`, width: `${reach}%`, background: color};
  return html`<span class="z-cell"><span class="z-track"><span class="z-bar" style=${bar}></span></span><span>${z > 0 ? "+" : ""}${formatNumber(z, 2)}</span></span>`;
}

function signalTone(signal) {
  if (/downturn|contraction|decelerat|worsen/i.test(signal)) return "down";
  if (/upturn|recovery|accelerat|improv/i.test(signal)) return "up";
  return "flat";
}

function downloadLink(rows, columns, filename) {
  const link = html`<a href="#" download=${`${filename}.csv`}>Download CSV</a>`;
  link.addEventListener("click", () => {
    const url = URL.createObjectURL(new Blob([d3.csvFormat(rows, columns)], {type: "text/csv"}));
    link.href = url;
    setTimeout(() => URL.revokeObjectURL(url), 10_000);
  });
  return link;
}
