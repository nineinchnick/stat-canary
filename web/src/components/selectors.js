import {isNumber, latestBy} from "./format.js";

const anyAi = "Any AI technology";

export const isTotalSector = (row) => row.sector_group === "total";

export const isManufacturing = (row) => row.sector_code === "C";

/** Information and communication is section J in NACE Rev. 2, while IT and telecoms are section K in Rev. 2.1. */
export function isInformationTechnology(row) {
  return row.sector_code === (row.classification_version === "NACE_2_1" ? "K" : "J");
}

export function isTotalEntity(row) {
  return /^(_?T|TOTAL|B-[ST].*)$/i.test(row.entity_code) || /^(total|overall|all )/i.test(row.entity_name);
}

export function aiTypes(rows) {
  return [...new Set(rows.map((row) => row.ai_type))].sort((a, b) => (b === anyAi) - (a === anyAi) || a.localeCompare(b));
}

export function latestYear(rows) {
  return rows.reduce((latest, row) => Math.max(latest, row.year), -Infinity);
}

export function polandAiAdoption(rows) {
  const totals = rows.filter((row) => row.scope === "poland_sector" && row.ai_type === anyAi && isTotalEntity(row));
  return totals.find((row) => row.year === latestYear(totals));
}

/** Prefers the OECD aggregate and falls back to G20, because OECD does not publish the indicator for every aggregate. */
export function headlineLeadingIndicator(rows) {
  const series = rows.filter((row) => row.indicator_code === "oecd_cli" && isNumber(row.value));
  const code = ["OECD", "G20", "USA"].find((candidate) => series.some((row) => row.country_code === candidate));
  return series.filter((row) => row.country_code === code).sort((a, b) => a.date - b.date);
}

/** Names the OECD cycle phase from the level against 100 and the change over the last three periods. */
export function cyclePhase(series) {
  const latest = series.at(-1)?.value;
  const earlier = series.at(-4)?.value;
  if (!isNumber(latest) || !isNumber(earlier)) return null;
  const isRising = latest >= earlier;
  if (latest >= 100) return isRising ? "Expansion" : "Downturn";
  return isRising ? "Recovery" : "Slowdown";
}

export function unemploymentGaps(rows) {
  const totals = new Map(rows.filter((row) => row.indicator_code === "unemp_total").map((row) => [gapKey(row), row.value]));
  return rows
    .filter((row) => row.indicator_code === "unemp_youth" && isNumber(row.value) && isNumber(totals.get(gapKey(row))))
    .map((row) => {
      const total = totals.get(gapKey(row));
      return {
        country_code: row.country_code,
        country_name: row.country_name,
        frequency: row.frequency,
        period_date: row.period_date,
        date: row.date,
        youth: row.value,
        total,
        gap: row.value - total
      };
    });
}

/** Returns the periods in which the 3-month rate moved to the other side of the 12-month rate. */
export function momentumCrossings(points) {
  const isAbove = (row) => row.saar_3m > row.yoy_12m;
  return points.filter((row, i) => i && isAbove(row) !== isAbove(points[i - 1]));
}

export function latestPerCountry(rows) {
  return [...latestBy(rows, (row) => row.country_code).values()];
}

const gapKey = (row) => `${row.country_code} ${row.period_date}`;
