import {countryName} from "./theme.js";

const indicators = new Map([
  ["vacancy_rate", "Vacancy rate"],
  ["vacancies", "Vacancies"],
  ["avg_gross_wage", "Wages"],
  ["employment", "Employment"],
  ["nat_mean_wage", "Mean wage (all firms)"],
  ["nat_median_wage", "Median wage (all firms)"],
  ["nat_employment", "Employment (all firms)"],
  ["lfs_emp_nace2d", "LFS employment (incl. B2B)"],
  ["firm_registrations", "New firm registrations"],
  ["firm_bankruptcies", "Firm bankruptcies"],
  ["services_prod", "Services output"],
  ["services_turnover", "Services turnover"],
  ["services_ppi", "Services producer prices"],
  ["job_finding_rate", "Job-finding rate"],
  ["job_separation_rate", "Job-separation rate"],
  ["building_permits_sqm", "Building permits (m²)"],
  ["fixed_investment", "Fixed investment"],
  ["electricity_balance", "Electricity balance"],
  ["unemp_total", "Unemployment (15+)"],
  ["unemp_youth", "Youth unemp. (<25)"],
  ["ind_prod", "Industrial output"],
  ["cpi_yoy", "CPI inflation"],
  ["gdp_yoy", "Real GDP growth"],
  ["oecd_cli", "OECD leading indicator"],
  ["port_cargo_kt", "Port cargo"],
  ["trucks_over_12t", "Heavy trucks (>12t)"]
]);

const indicatorsBySector = new Set([
  "vacancy_rate", "vacancies", "avg_gross_wage", "employment",
  "nat_mean_wage", "nat_median_wage", "nat_employment",
  "lfs_emp_nace2d", "firm_registrations", "firm_bankruptcies",
  "services_prod", "services_turnover", "services_ppi",
  "building_permits_sqm", "fixed_investment", "electricity_balance"
]);

const wholeEconomyCodes = new Set(["TOTAL", "_T", ""]);

const sharedSectors = [
  ["A", "Agriculture"],
  ["B", "Mining"],
  ["C", "Manufacturing"],
  ["D", "Energy"],
  ["E", "Water & waste"],
  ["F", "Construction"],
  ["G", "Trade"],
  ["H", "Transport"],
  ["I", "Hospitality"]
];

const sectors = new Map([
  ...sharedSectors,
  ["B-S", "All business"],
  ["B-D", "Industry"],
  ["J", "IT & comms"],
  ["J62", "Computer programming"],
  ["J63", "Info services"],
  ["K", "Finance"],
  ["L", "Real estate"],
  ["M", "Professional"],
  ["M69", "Legal & accounting"],
  ["M702", "Management consultancy"],
  ["M69_M702", "Legal, accounting & mgmt"],
  ["M71", "Architecture & engineering"],
  ["M73", "Advertising & research"],
  ["N", "Admin services"],
  ["N78", "Staffing agencies"],
  ["N82", "Office admin & BPO"],
  ["CPA_F410023", "Offices"],
  ["CPA_F41002_X_410023", "Warehouses & industry"],
  ["CPA_F41001", "Housing"],
  ["N117G", "IP products"],
  ["N11G", "Total fixed assets"],
  ["AIM", "Inland demand"],
  ["IMP", "Imports"],
  ["EXP", "Exports"],
  ["O", "Public admin"],
  ["P", "Education"],
  ["Q", "Health"],
  ["R", "Arts & leisure"],
  ["S", "Other services"]
]);

const sectorsRev21 = new Map([
  ...sharedSectors,
  ["B-T", "All business"],
  ["J", "Publishing & media"],
  ["K", "IT & telecoms"],
  ["62", "Computer programming"],
  ["63", "Computing & data"],
  ["L", "Finance"],
  ["M", "Real estate"],
  ["N", "Professional"],
  ["69", "Legal & accounting"],
  ["70", "Management consultancy"],
  ["73", "Advertising & research"],
  ["O", "Admin services"],
  ["P", "Public admin"],
  ["Q", "Education"],
  ["R", "Health"],
  ["S", "Arts & leisure"],
  ["T", "Other services"]
]);

/** Maps each series_id to a short label. Falls back to the source or the full id when two series would share a label. */
export function uniqueSeriesLabels(rows) {
  const seriesRows = [...new Map(rows.map((row) => [row.series_id, row])).values()];
  const candidates = [seriesLabel, (row) => `${seriesLabel(row)} · ${row.source_api}`, (row) => `${seriesLabel(row)} · ${row.series_id}`];
  const labels = new Map();
  let unresolved = seriesRows;
  for (const candidate of candidates) {
    const counts = new Map();
    for (const row of unresolved) counts.set(candidate(row), (counts.get(candidate(row)) ?? 0) + 1);
    for (const row of unresolved) if (counts.get(candidate(row)) === 1) labels.set(row.series_id, candidate(row));
    unresolved = unresolved.filter((row) => !labels.has(row.series_id));
  }
  return labels;
}

export function seriesLabel(row) {
  return [indicatorLabel(row), sectorOfSeries(row), countryName(row.country_code)].filter(Boolean).join(" · ");
}

export function indicatorLabel(row) {
  return indicators.get(row.indicator_code) ?? row.indicator_name;
}

/** Returns null for indicators that are not published by sector, such as GDP or truck counts. */
export function sectorOfSeries(row) {
  if (indicators.has(row.indicator_code) && !indicatorsBySector.has(row.indicator_code)) return null;
  const isWholeEconomy = wholeEconomyCodes.has(sectorCode(row));
  if (isWholeEconomy && !indicatorsBySector.has(row.indicator_code)) return null;
  return sectorLabel(row);
}

export function sectorLabel(row) {
  const code = sectorCode(row);
  if (wholeEconomyCodes.has(code)) return "All sectors";
  const name = (usesRev21(row) ? sectorsRev21 : sectors).get(code);
  return name ? `${name} (${code})` : row.sector_name ?? code;
}

export function regionLabel(name) {
  return name.toLocaleLowerCase("pl").replace(/(^|[\s-])(\p{L})/gu, (match, separator, letter) => separator + letter.toLocaleUpperCase("pl"));
}

function sectorCode(row) {
  return row.sector_code ?? String(row.series_id ?? "").split(":").at(-1);
}

/** Only the GUS vacancy tables moved to NACE Rev. 2.1 among the scanned series, and scanner rows carry no classification. */
function usesRev21(row) {
  if (row.classification_version) return row.classification_version === "NACE_2_1";
  return /NACE 2\.1/.test(row.sector_name) || /:r21:/.test(row.series_id) || (row.source_api === "dbw" && row.indicator_code === "vacancies");
}
