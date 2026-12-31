import * as d3 from "npm:d3@7";

const missing = "–";
const percentUnits = /pct|percent|%|^pp$/i;
const indexUnits = /index/i;
const shortUnits = new Map([
  ["thousands", "k"],
  ["tonnes_k", " kt"]
]);
const unitNames = new Map([
  ["pct", "%"],
  ["PLN", "PLN"],
  ["count", ""],
  ["thousands", "thousand"],
  ["tonnes_k", "thousand tonnes"]
]);

export function withDates(rows) {
  return rows.map((row) => ({...row, date: new Date(row.period_date)}));
}

export function formatPeriod(date, frequency = "M") {
  if (frequency === "A") return d3.utcFormat("%Y")(date);
  if (frequency === "Q") return `Q${Math.floor(date.getUTCMonth() / 3) + 1} ${date.getUTCFullYear()}`;
  return d3.utcFormat("%b %Y")(date);
}

export function formatPeriodText(period) {
  if (period == null) return missing;
  const month = /^(\d{4})-(\d{2})(-\d{2})?$/.exec(period);
  if (month) return formatPeriod(new Date(Date.UTC(month[1], month[2] - 1)));
  return String(period).replace(/^(\d{4})-?(Q\d)$/, "$2 $1");
}

export function formatValue(value, unit) {
  if (!isNumber(value)) return missing;
  if (percentUnits.test(unit)) return `${d3.format(",.1f")(value)}%`;
  if (indexUnits.test(unit)) return d3.format(",.1f")(value);
  const number = d3.format(Math.abs(value) >= 1000 || Number.isInteger(value) ? ",.0f" : ",.1f")(value);
  if (shortUnits.has(unit)) return `${number}${shortUnits.get(unit)}`;
  return [number, unitName(unit)].filter(Boolean).join(" ");
}

export function formatNumber(value, digits = 1) {
  return isNumber(value) ? d3.format(`,.${digits}f`)(value) : missing;
}

export function formatChange(value, suffix = "%", digits = 1) {
  if (!isNumber(value)) return missing;
  const separator = suffix === "%" || suffix === "" ? "" : " ";
  return `${d3.format(`+,.${digits}f`)(value)}${separator}${suffix}`;
}

export function changeUnit(unit) {
  return percentUnits.test(unit) ? "pp" : "%";
}

export function unitName(unit) {
  if (unitNames.has(unit)) return unitNames.get(unit);
  if (indexUnits.test(unit)) {
    const base = /(\d{4})_100$/.exec(unit);
    return base ? `index, ${base[1]} = 100` : "index";
  }
  return String(unit ?? "").replaceAll("_", " ");
}

export function isNumber(value) {
  return typeof value === "number" && Number.isFinite(value);
}

export function latestBy(rows, key) {
  return new Map(d3.rollups(rows, (group) => d3.greatest(group, (row) => row.date), key));
}
