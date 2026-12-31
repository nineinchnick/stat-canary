import * as d3 from "npm:d3@7";
import {changeUnit, formatChange, formatNumber, formatPeriod, formatPeriodText, formatValue, isNumber, latestBy} from "./format.js";
import {indicatorLabel, regionLabel, seriesLabel, uniqueSeriesLabels} from "./labels.js";
import {cyclePhase, headlineLeadingIndicator, isInformationTechnology, isTotalEntity, isTotalSector, latestYear, momentumCrossings, unemploymentGaps} from "./selectors.js";
import {countryName} from "./theme.js";

const anyAi = "Any AI technology";

const aggregates = new Set(["EU27", "OECD", "G20"]);

const phaseMeanings = new Map([
  ["Expansion", "above trend and rising, which usually precedes faster growth"],
  ["Downturn", "above trend but falling, which usually precedes a loss of pace from a strong position"],
  ["Slowdown", "below trend and still falling, which usually precedes weaker growth"],
  ["Recovery", "below trend but rising, which usually precedes a pickup"]
]);

export function radarTakeaways({regimes, adoption, labor, macro}) {
  return [breakoutTakeaway(regimes), adoptionTakeaway(adoption), informationTechnologyPayTakeaway(labor), leadingIndicatorTakeaway(macro)];
}

export function globalTakeaways(macro) {
  return [cyclePhasesTakeaway(macro), youthGapTakeaway(macro), pricesTakeaway(macro), growthTakeaway(macro)];
}

export function aiLaborTakeaways({adoption, labor}) {
  return [adoptionTakeaway(adoption), signatureTakeaway({adoption, labor}), europeanVacanciesTakeaway(labor), europeanAdoptionTakeaway(adoption)];
}

export function momentumTakeaways(momentum) {
  const latest = [...latestBy(momentum, (row) => row.series_id).values()];
  return [turningTakeaway(latest), polishIndustryTakeaway(momentum), freightTakeaway(latest), risingUnemploymentTakeaway(latest)];
}

export function regionTakeaways(rows) {
  const readings = rows.filter((row) => isNumber(row.value) && isNumber(row.yoy_pct));
  const months = d3.sort(new Set(readings.map((row) => +row.date)));
  if (!months.length) return [];

  const recent = readings.filter((row) => months.slice(-3).includes(+row.date));
  return [hubGrowthTakeaway(readings, recent, months), hubRankingTakeaway(recent), concentrationTakeaway(rows), regionalNoiseTakeaway(readings, months)];
}

/** Explains the most extreme dot in one sentence, so the reader can decode every other dot the same way. */
export function zScoreExample(regimes) {
  const top = strongest(regimes)[0];
  if (!top) return null;
  const unit = changeUnit(top.unit);
  const direction = top.z_score < 0 ? "below" : "above";
  const difference = Math.abs(top.yoy_latest - top.baseline_mean);
  return `${seriesLabel(top)} sits at ${formatChange(top.z_score, "", 1)}. In ${seriesPeriod(top)} it changed by ${formatChange(top.yoy_latest, unit, 2)} in a year, against a usual ${formatChange(top.baseline_mean, unit, 2)}. The difference is ${formatNumber(Math.abs(top.z_score))} times its normal swing of ${formatNumber(top.baseline_sd, 2)} ${unit}, ${direction} normal.${unit === "pp" && difference < 0.5 ? " The move is rare for this series, but small in absolute terms." : ""}`;
}

function breakoutTakeaway(regimes) {
  const scored = strongest(regimes);
  if (!scored.length) return null;
  const labels = uniqueSeriesLabels(regimes);
  const describe = (row) => `${labels.get(row.series_id)} (${formatChange(row.z_score, "", 1)}, ${seriesPeriod(row)})`;
  const breakouts = scored.filter((row) => row.status.startsWith("BREAKOUT"));
  const flagged = scored.filter((row) => row.status.startsWith("BREAKOUT") || row.status.startsWith("WATCH"));
  const staleCount = regimes.filter((row) => row.status === "STALE").length;
  const noBaselineCount = regimes.filter((row) => row.status === "NO BASELINE").length;
  const coverageNote = [
    noBaselineCount ? `${noBaselineCount} lack a multi-year baseline` : null,
    staleCount ? `${staleCount} stale series are excluded` : null
  ].filter(Boolean).join("; ");
  if (!breakouts.length) {
    return {
      lead: `No current series broke out of its trimmed baseline range.`,
      detail: `The closest of ${scored.length} active scored series is ${describe(scored[0])}.${coverageNote ? ` (${capitalize(coverageNote)}.)` : ""}`
    };
  }
  const watched = flagged.length - breakouts.length;
  return {
    lead: `${breakouts.length} of ${scored.length} active scored series broke out of their trimmed baseline.`,
    detail: [
      `${breakouts.length > 3 ? "The largest moves are" : "Moved most:"} ${listOf(breakouts.slice(0, 3).map(describe))}.`,
      watched ? `${watched} more ${watched === 1 ? "is" : "are"} on watch.` : null,
      commonPattern(flagged),
      stalenessNote(breakouts, regimes),
      coverageNote ? `${capitalize(coverageNote)}.` : null
    ].filter(Boolean).join(" ")
  };
}

function commonPattern(flagged) {
  if (flagged.length < 3) return null;
  const isSameIndicator = new Set(flagged.map((row) => row.indicator_code)).size === 1;
  const isSameDirection = new Set(flagged.map((row) => Math.sign(row.z_score))).size === 1;
  if (!isSameIndicator || !isSameDirection) return null;
  return `All ${flagged.length} flagged series are the same measure (${indicatorLabel(flagged[0]).toLowerCase()}), and all point ${flagged[0].z_score < 0 ? "down" : "up"}.`;
}

function stalenessNote(breakouts, regimes) {
  const newestBreakout = d3.max(breakouts, (row) => row.latest_period);
  const newest = d3.max(regimes, (row) => row.latest_period);
  if (d3.utcMonth.count(new Date(newestBreakout), new Date(newest)) <= 6) return null;
  return `The newest breakout is from ${seriesPeriod(breakouts.find((row) => row.latest_period === newestBreakout))}, while other series run to ${formatPeriodText(newest)}, so read it as history, not as news.`;
}

function adoptionTakeaway(adoption) {
  const sectors = latestPolishAdoption(adoption);
  const total = sectors.find(isTotalEntity);
  const technology = sectors.find((row) => row.entity_code === "K");
  if (!total || !technology) return null;
  const lowest = d3.least(sectors, (row) => row.ai_pct);
  return {
    lead: `AI use in Poland is concentrated: ${formatValue(technology.ai_pct, "pct")} of IT and telecoms firms, against ${formatValue(total.ai_pct, "pct")} of all firms.`,
    detail: `That is ${formatNumber(technology.ai_pct / total.ai_pct)} times the ${total.year} average. The lowest share is ${formatValue(lowest.ai_pct, "pct")}, in ${lowest.entity_name}. If AI changes hiring, IT should show it first.`
  };
}

function informationTechnologyPayTakeaway(labor) {
  const wage = latestPolishLabor(labor, "avg_gross_wage", isInformationTechnology);
  const totalWage = latestPolishLabor(labor, "avg_gross_wage", isTotalSector);
  if (!wage || !totalWage) return null;
  const employment = latestPolishLabor(labor, "employment", isInformationTechnology);
  const spread = wage.yoy_pct - totalWage.yoy_pct;
  return {
    lead: `Polish IT and communications pay is ${wage.yoy_pct >= 0 ? "up" : "down"} ${formatNumber(Math.abs(wage.yoy_pct))}% in a year.`,
    detail: `That is ${comparedWith(spread)} the enterprise average of ${formatChange(totalWage.yoy_pct)} (${formatPeriod(wage.date)}).${employment ? ` Employment in the sector changed by ${formatChange(employment.yoy_pct)}, so ${employment.yoy_pct < 0 && wage.yoy_pct > 0 ? "pay grows while headcount does not" : "pay and headcount move in the same direction"}.` : ""}`
  };
}

function leadingIndicatorTakeaway(macro) {
  const series = headlineLeadingIndicator(macro);
  const phase = cyclePhase(series);
  if (!phase) return null;
  const latest = series.at(-1);
  return {
    lead: `The ${countryName(latest.country_code)} leading indicator signals ${phase.toLowerCase()} at ${formatNumber(latest.value)}.`,
    detail: `It is ${phaseMeanings.get(phase)}. The OECD builds the indicator to lead turning points by 6-9 months, so it describes the period after ${formatPeriod(latest.date)}.`
  };
}

function cyclePhasesTakeaway(macro) {
  const series = d3.groups(d3.sort(macro.filter((row) => row.indicator_code === "oecd_cli" && !aggregates.has(row.country_code) && isNumber(row.value)), (row) => row.date), (row) => row.country_code);
  const countriesByPhase = d3.group(series.filter(([, rows]) => cyclePhase(rows)), ([, rows]) => cyclePhase(rows));
  if (!countriesByPhase.size) return null;
  const phases = [...phaseMeanings.keys()].filter((phase) => countriesByPhase.has(phase));
  const falling = ["Downturn", "Slowdown"].reduce((count, phase) => count + (countriesByPhase.get(phase)?.length ?? 0), 0);
  const total = d3.sum(countriesByPhase.values(), (group) => group.length);
  const has = (country) => series.some(([code]) => code === country);
  return {
    lead: `Leading indicators are falling in ${falling} of ${total} countries.`,
    detail: `${phases.map((phase) => `${phase}: ${countriesByPhase.get(phase).map(([code]) => countryName(code)).join(", ")}.`).join(" ")}${has("POL") || !has("DEU") ? "" : " There is no reading for Poland, so Germany, its largest trading partner, is the closest proxy."}`
  };
}

function youthGapTakeaway(macro) {
  const gaps = d3.groups(d3.sort(unemploymentGaps(macro.filter((row) => !aggregates.has(row.country_code))), (row) => row.date), (row) => row.country_code).map(([code, rows]) => {
    const latest = rows.at(-1);
    const yearEarlier = rows.find((row) => +row.date === +d3.utcYear.offset(latest.date, -1));
    return {code, gap: latest.gap, change: yearEarlier && latest.gap - yearEarlier.gap};
  });
  const changed = gaps.filter((row) => isNumber(row.change));
  if (!changed.length) return null;
  const widest = d3.greatest(changed, (row) => row.change);
  const narrowest = d3.least(changed, (row) => row.change);
  const poland = changed.find((row) => row.code === "POL");
  return {
    lead: `The youth unemployment gap widened in ${changed.filter((row) => row.change > 0.05).length} of ${changed.length} countries in a year.`,
    detail: `Largest increase: ${countryName(widest.code)} (${formatChange(widest.change, "pp")}). Largest decrease: ${countryName(narrowest.code)} (${formatChange(narrowest.change, "pp")}).${poland ? ` In Poland, the gap is ${formatNumber(poland.gap)} pp, a change of ${formatChange(poland.change, "pp")}.` : ""}`
  };
}

function pricesTakeaway(macro) {
  const {current, poland} = latestReadings(macro, "cpi_yoy");
  if (current.length < 2) return null;
  const [highest, lowest] = [d3.greatest(current, (row) => row.value), d3.least(current, (row) => row.value)];
  return {
    lead: `Inflation ranges from ${formatValue(lowest.value, "pct")} (${countryName(lowest.country_code)}) to ${formatValue(highest.value, "pct")} (${countryName(highest.country_code)}).`,
    detail: `${poland ? `Poland's last loaded reading is ${formatValue(poland.value, "pct")} for ${formatPeriod(poland.date)}.` : "There is no reading for Poland."} Wage growth below these rates is a pay cut in real terms.`
  };
}

function growthTakeaway(macro) {
  const {current, poland} = latestReadings(macro, "gdp_yoy");
  if (!poland || current.length < 2) return null;
  const ranked = d3.sort(current, (row) => -row.value);
  const shrinking = ranked.filter((row) => row.value < 0);
  const rank = ranked.findIndex((row) => row.country_code === "POL") + 1;
  return {
    lead: `Poland's real GDP changed by ${formatChange(poland.value)} in a year${rank ? `, number ${rank} of ${ranked.length} countries here` : ""}.`,
    detail: `${shrinking.length ? `Output is shrinking in ${listOf(shrinking.map((row) => countryName(row.country_code)))}.` : "No country on this page is shrinking."} ${shrinking.length ? "Weak hiring there can be ordinary cyclical weakness." : "Weak hiring in a growing economy is therefore harder to explain by a recession."}`
  };
}

function signatureTakeaway({adoption, labor}) {
  const sectors = latestPolishAdoption(adoption);
  const total = sectors.find(isTotalEntity);
  const technology = sectors.find((row) => row.entity_code === "K");
  const wage = latestPolishLabor(labor, "avg_gross_wage", isInformationTechnology);
  const totalWage = latestPolishLabor(labor, "avg_gross_wage", isTotalSector);
  const vacancy = latestVacancyRates(labor).find((row) => row.country_code === "POL");
  if (!total || !technology || !wage || !totalWage || !vacancy) return null;
  const parts = [
    {isPresent: technology.ai_pct > total.ai_pct * 2, text: `AI use is ${formatNumber(technology.ai_pct / total.ai_pct)} times the average`},
    {isPresent: vacancy.yoy_pct < 0, text: `the vacancy rate changed by ${formatChange(vacancy.yoy_pct, "pp")} to ${formatValue(vacancy.value, "pct")} (${formatPeriod(vacancy.date, "Q")})`},
    {isPresent: wage.yoy_pct >= totalWage.yoy_pct, text: `pay changed by ${formatChange(wage.yoy_pct)} against ${formatChange(totalWage.yoy_pct)} overall (${formatPeriod(wage.date)})`}
  ];
  const presentCount = parts.filter((part) => part.isPresent).length;
  const verdict = presentCount === 3
    ? "All three parts align, though averages cannot show who was hired or at what seniority."
    : vacancy.yoy_pct >= 0
      ? "Rising IT vacancies run counter to a simple AI headcount-displacement story."
      : "Only part of the pattern holds, so aggregate averages do not confirm displacement.";
  return {
    lead: `Polish IT shows ${presentCount} of the 3 parts of the AI-leverage signature.`,
    detail: `${capitalize(listOf(parts.map((part) => part.text)))}. ${newerVacancyCounts(labor)}${verdict}`
  };
}

/** The GUS counts use NACE Rev. 2.1 from 2026, so they extend the Eurostat rate in time but cannot be joined to it. */
function newerVacancyCounts(labor) {
  const counts = d3.sort(labor.filter((row) => row.source_api === "dbw" && row.indicator_code === "vacancies" && isInformationTechnology(row) && isNumber(row.value)), (row) => row.date);
  if (counts.length < 2) return "";
  const [first, last] = [counts[0], counts.at(-1)];
  return `Newer GUS counts show IT vacancies going from ${formatValue(first.value, first.unit)} in ${formatPeriod(first.date, "Q")} to ${formatValue(last.value, last.unit)} in ${formatPeriod(last.date, "Q")}. `;
}

function europeanVacanciesTakeaway(labor) {
  const rates = latestVacancyRates(labor);
  if (rates.length < 2) return null;
  const rising = rates.filter((row) => row.yoy_pct > 0);
  const falling = rates.filter((row) => row.yoy_pct < 0);
  const latestQuarter = formatPeriod(d3.max(rates, (row) => row.date), "Q");
  if (rising.length >= falling.length) {
    const largest = d3.greatest(rates, (row) => row.yoy_pct);
    return {
      lead: `IT vacancy rates rose in ${rising.length} of ${rates.length} European countries in a year.`,
      detail: `${rising.length ? `The largest rise is in ${countryName(largest.country_code)}: ${formatChange(largest.yoy_pct, "pp")}, to ${formatValue(largest.value, "pct")}.` : ""} Latest quarter: ${latestQuarter} (NACE Rev. 2.1, section K).`.trim()
    };
  }
  const steepest = d3.least(rates, (row) => row.yoy_pct);
  return {
    lead: `IT vacancy rates fell in ${falling.length} of ${rates.length} European countries in a year.`,
    detail: `${falling.length ? `The steepest fall is in ${countryName(steepest.country_code)}: ${formatChange(steepest.yoy_pct, "pp")}, to ${formatValue(steepest.value, "pct")}.` : ""} Latest quarter: ${latestQuarter} (NACE Rev. 2.1, section K).`.trim()
  };
}

function europeanAdoptionTakeaway(adoption) {
  const rows = adoption.filter((row) => row.scope === "eu_country" && row.ai_type === anyAi);
  const year = latestYear(rows);
  const find = (code) => rows.find((row) => row.entity_code === code && row.year === year);
  const [poland, union] = [find("POL"), find("EU27")];
  if (!poland || !union) return null;
  return {
    lead: `Poland ${poland.ai_pct < union.ai_pct ? "trails" : "leads"} the EU on AI use: ${formatValue(poland.ai_pct, "pct")} against ${formatValue(union.ai_pct, "pct")} in ${year}.`,
    detail: "This is Eurostat's harmonized survey. Do not subtract it from the newer national figure, because the source and the classification differ."
  };
}

function turningTakeaway(latest) {
  const compared = latest.filter((row) => row.inflection_signal !== "INSUFFICIENT HISTORY");
  if (!compared.length) return null;
  const withSignal = (signal) => compared.filter((row) => row.inflection_signal === signal && !isUnemployment(row));
  const [down, up] = [withSignal("EARLY DOWNTURN"), withSignal("EARLY RECOVERY")];
  const names = (rows) => (rows.length ? listOf(rows.map(seriesLabel)) : "none");
  return {
    lead: `${down.length} ${down.length === 1 ? "series shows" : "series show"} an early downturn, and ${up.length} ${up.length === 1 ? "shows" : "show"} an early recovery.`,
    detail: `Down: ${names(down)}. Up: ${names(up)}. In these series, the 3-month change already has the opposite sign to the 12-month change. Unemployment is counted separately below.`
  };
}

function polishIndustryTakeaway(momentum) {
  const rows = d3.sort(momentum.filter((row) => row.indicator_code === "ind_prod" && row.country_code === "POL" && isNumber(row.saar_3m) && isNumber(row.yoy_12m)), (row) => row.date);
  const latest = rows.at(-1);
  if (!latest) return null;
  const crossing = momentumCrossings(rows).at(-1);
  return {
    lead: `Polish industrial output is ${latest.saar_3m >= latest.yoy_12m ? "gaining" : "losing"} momentum.`,
    detail: `The 3-month annualized rate is ${formatChange(latest.saar_3m)}, against ${formatChange(latest.yoy_12m)} over 12 months (${formatPeriod(latest.date)}).${crossing ? ` The latest crossover was in ${formatPeriod(crossing.date)}.` : ""}`
  };
}

function freightTakeaway(latest) {
  const trucks = latest.find((row) => row.indicator_code === "trucks_over_12t");
  const cargo = latest.find((row) => row.indicator_code === "port_cargo_kt");
  if (!isNumber(trucks?.yoy_12m)) return null;
  const cargoText = isNumber(cargo?.yoy_12m) ? ` Port cargo changed by ${formatChange(cargo.yoy_12m)} (${formatPeriod(cargo.date)}).${Math.abs(cargo.saar_3m) > 50 ? " Single ships move that series, so ignore its annualized rate." : ""}` : "";
  return {
    lead: `Heavy-truck activity in Poland is ${trucks.yoy_12m >= 0 ? "up" : "down"} ${formatNumber(Math.abs(trucks.yoy_12m))}% in a year.`,
    detail: `The 3-month annualized rate is ${formatChange(trucks.saar_3m)} (${formatPeriod(trucks.date)}).${cargoText}`
  };
}

function risingUnemploymentTakeaway(latest) {
  const youth = latest.filter((row) => row.indicator_code === "unemp_youth" && !aggregates.has(row.country_code) && isNumber(row.saar_3m));
  if (!youth.length) return null;
  const rising = d3.sort(youth.filter((row) => row.saar_3m > 0), (row) => -row.saar_3m);
  return {
    lead: `Youth unemployment rose over the last 3 months in ${rising.length} of ${youth.length} countries.`,
    detail: `${rising.length ? `Fastest: ${listOf(rising.slice(0, 3).map((row) => `${countryName(row.country_code)} (${formatChange(row.saar_3m, "pp")} annualized)`))}. ` : ""}For unemployment, acceleration is bad news.`
  };
}

function hubGrowthTakeaway(readings, recent, months) {
  const gap = (rows) => meanGrowth(rows.filter((row) => row.is_tech_hub)) - meanGrowth(rows.filter((row) => !row.is_tech_hub));
  const recentGap = gap(recent);
  const earlierGap = gap(readings.filter((row) => months.slice(-15, -12).includes(+row.date)));
  if (!isNumber(recentGap)) return null;
  return {
    lead: `IT pay in the tech hubs grows ${Math.abs(recentGap) < 0.5 ? "about as fast as" : recentGap > 0 ? "faster than" : "more slowly than"} in the rest of Poland.`,
    detail: `Over the last 3 months, the hubs average ${formatChange(meanGrowth(recent.filter((row) => row.is_tech_hub)))} and the other regions ${formatChange(meanGrowth(recent.filter((row) => !row.is_tech_hub)))}. The gap is ${formatChange(recentGap, "pp")}${isNumber(earlierGap) ? `, against ${formatChange(earlierGap, "pp")} a year earlier` : ""}.`
  };
}

function hubRankingTakeaway(recent) {
  const hubs = d3.rollups(recent.filter((row) => row.is_tech_hub), meanGrowth, (row) => row.region_name);
  if (hubs.length < 2) return null;
  const [fastest, slowest] = [d3.greatest(hubs, ([, growth]) => growth), d3.least(hubs, ([, growth]) => growth)];
  return {
    lead: `${regionLabel(slowest[0])} is the weakest hub, and ${regionLabel(fastest[0])} is the strongest.`,
    detail: `Their 3-month average growth is ${formatChange(slowest[1])} and ${formatChange(fastest[1])}. A single weak hub suggests a local cause. All four weakening together would suggest a sector-wide one.`
  };
}

function concentrationTakeaway(rows) {
  const levels = rows.filter((row) => isNumber(row.value));
  const latest = d3.max(levels, (row) => row.date);
  const premium = (date) => {
    const month = levels.filter((row) => +row.date === +date);
    return (d3.mean(month.filter((row) => row.is_tech_hub), (row) => row.value) / d3.mean(month.filter((row) => !row.is_tech_hub), (row) => row.value) - 1) * 100;
  };
  const [current, earlier] = [premium(latest), premium(d3.utcYear.offset(latest, -1))];
  if (!isNumber(current) || !isNumber(earlier)) return null;
  return {
    lead: `IT jobs in the hubs pay ${formatNumber(current, 0)}% more than elsewhere.`,
    detail: `A year earlier, the premium was ${formatNumber(earlier, 0)}%, so high pay is ${Math.abs(current - earlier) < 1 ? "about as concentrated as before" : current > earlier ? "concentrating in the hubs" : "spreading beyond the hubs"} (${formatPeriod(latest)}, simple averages of regions).`
  };
}

function regionalNoiseTakeaway(readings, months) {
  const wildest = d3.greatest(readings.filter((row) => months.slice(-3).includes(+row.date)), (row) => Math.abs(row.yoy_pct));
  if (!wildest || Math.abs(wildest.yoy_pct) < 20) return null;
  return {
    lead: "Do not trust one month in a small region.",
    detail: `${regionLabel(wildest.region_name)} showed ${formatChange(wildest.yoy_pct)} in ${formatPeriod(wildest.date)}. Bonuses in a few firms can cause such a swing.`
  };
}

function strongest(regimes) {
  return d3.sort(regimes.filter((row) => isNumber(row.z_score) && row.status !== "STALE"), (row) => -Math.abs(row.z_score));
}

function seriesPeriod(row) {
  return row.frequency === "Q" ? formatPeriod(new Date(row.latest_period), "Q") : formatPeriodText(row.latest_period);
}

function latestPolishAdoption(adoption) {
  const rows = adoption.filter((row) => row.scope === "poland_sector" && row.ai_type === anyAi && isNumber(row.ai_pct));
  return rows.filter((row) => row.year === latestYear(rows));
}

function latestPolishLabor(labor, indicatorCode, matchesSector) {
  return d3.greatest(labor.filter((row) => row.source_api === "dbw" && row.country_code === "POL" && row.indicator_code === indicatorCode && matchesSector(row) && isNumber(row.yoy_pct)), (row) => row.date);
}

function latestVacancyRates(labor) {
  const rates = labor.filter((row) => row.indicator_code === "vacancy_rate" && isInformationTechnology(row) && isNumber(row.yoy_pct));
  return [...latestBy(rates, (row) => row.country_code).values()];
}

/** Drops countries whose last reading is more than half a year behind, so that rankings compare similar periods. */
function latestReadings(macro, indicatorCode) {
  const latest = [...latestBy(macro.filter((row) => row.indicator_code === indicatorCode && !aggregates.has(row.country_code) && isNumber(row.value)), (row) => row.country_code).values()];
  const newest = d3.max(latest, (row) => row.date);
  return {
    current: latest.filter((row) => d3.utcMonth.count(row.date, newest) <= 6),
    poland: latest.find((row) => row.country_code === "POL")
  };
}

function isUnemployment(row) {
  return row.indicator_code.startsWith("unemp");
}

function meanGrowth(rows) {
  return d3.mean(rows, (row) => row.yoy_pct);
}

function comparedWith(spread) {
  if (Math.abs(spread) < 0.5) return "close to";
  return spread > 0 ? "above" : "below";
}

function listOf(items) {
  return new Intl.ListFormat("en-US", {type: "conjunction"}).format(items);
}

function capitalize(text) {
  return text.charAt(0).toUpperCase() + text.slice(1);
}
