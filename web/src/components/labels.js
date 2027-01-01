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
  ["oecd_bci", "OECD business confidence"],
  ["oecd_cci", "OECD consumer confidence"],
  ["esi_sentiment", "Economic sentiment (ESI)"],
  ["confidence_balance", "Confidence balance"],
  ["retail_volume", "Retail trade volume"],
  ["construction_prod", "Construction output"],
  ["industrial_ppi", "Industrial PPI"],
  ["house_price_index", "House price index"],
  ["hicp_yoy", "HICP inflation"],
  ["cpi_index_gus", "CPI index (GUS)"],
  ["ppi_index_gus", "Industrial PPI (GUS)"],
  ["dwellings_completed", "Dwellings completed"],
  ["port_cargo_kt", "Port cargo"],
  ["port_ships", "Ships in seaports"],
  ["port_co2_t", "Seaport CO2 emissions"],
  ["trucks_over_12t", "Heavy trucks (>12t)"],
  ["etoll_tx_over_12t", "e-TOLL heavy truck tx"],
  ["fx_per_eur", "FX rate per EUR (ECB)"],
  ["ecb_deposit_rate", "ECB deposit rate"],
  ["ecb_mrr_rate", "ECB main refinancing rate"],
  ["bank_loans_idx", "Bank loans index (ECB)"],
  ["bank_lending_rate", "Bank lending rate (ECB)"],
  ["negotiated_wages_yoy", "Negotiated wage growth (EA)"],
  ["nbp_fx_pln", "NBP exchange rate (PLN)"],
  ["nbp_gold_pln", "NBP gold price (PLN/g)"],
  ["pse_grid_demand_mw", "Polish grid demand (PSE)"],
  ["pse_renewables_mw", "Polish wind + PV (PSE)"],
  ["pse_thermal_mw", "Polish thermal power (PSE)"],
  ["pse_rce_price_pln", "Polish wholesale power RCE"],
  ["us_payroll_emp", "US payroll employment (BLS)"],
  ["us_avg_hourly_earnings", "US avg hourly earnings (BLS)"],
  ["us_jolts_openings", "US JOLTS openings (BLS)"],
  ["us_jolts_hires", "US JOLTS hires (BLS)"],
  ["us_jolts_quits", "US JOLTS quits (BLS)"],
  ["us_jolts_layoffs", "US JOLTS layoffs (BLS)"],
  ["us_cpi_index", "US CPI index (BLS)"],
  ["us_cpi_core_index", "US Core CPI index (BLS)"],
  ["uk_monthly_gdp", "UK monthly GDP (ONS)"],
  ["uk_cpih_index", "UK CPIH index (ONS)"],
  ["us_treasury_avg_rate", "US Treasury avg rate"],
  ["us_public_debt", "US public debt"],
  ["us_federal_receipts", "US federal receipts"],
  ["us_federal_outlays", "US federal outlays"],
  ["us_federal_deficit", "US federal deficit"],
  ["pl_used_car_imports", "Used car imports (MF)"],
  ["pl_used_car_import_value", "Used car import value (MF)"]
]);

const indicatorsBySector = new Set([
  "vacancy_rate", "vacancies", "avg_gross_wage", "employment",
  "nat_mean_wage", "nat_median_wage", "nat_employment",
  "lfs_emp_nace2d", "firm_registrations", "firm_bankruptcies",
  "services_prod", "services_turnover", "services_ppi",
  "building_permits_sqm", "fixed_investment", "electricity_balance",
  "confidence_balance", "hicp_yoy", "fx_per_eur", "nbp_fx_pln",
  "bank_loans_idx", "bank_lending_rate", "us_payroll_emp",
  "uk_monthly_gdp", "uk_cpih_index", "us_treasury_avg_rate", "us_public_debt"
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
  ["INDUSTRY", "Industry"],
  ["SERVICES", "Services"],
  ["RETAIL", "Retail"],
  ["CONSTRUCTION", "Construction"],
  ["CONSUMER", "Consumer"],
  ["CORE", "Core"],
  ["ENERGY", "Energy"],
  ["FOOD", "Food"],
  ["HOUSING_ENERGY", "Housing & energy"],
  ["NFC", "Corporates (NFC)"],
  ["HH", "Households"],
  ["MORTGAGE", "Mortgages"],
  ["T_BILLS", "Treasury bills"],
  ["T_NOTES", "Treasury notes"],
  ["T_BONDS", "Treasury bonds"],
  ["HELD_PUBLIC", "Held by public"],
  ["B-E", "Production (B-E)"],
  ["B-E36", "Industry (B-E36)"],
  ["G-T", "Services (G-T)"],
  ["G47", "Retail trade"],
  ["DEMAND", "Grid demand"],
  ["RENEWABLES", "Wind & solar"],
  ["THERMAL", "Thermal power"],
  ["PLN", "PLN"], ["EUR", "EUR"], ["USD", "USD"], ["GBP", "GBP"], ["CHF", "CHF"],
  ["CZK", "CZK"], ["SEK", "SEK"], ["JPY", "JPY"], ["CNY", "CNY"], ["AUD", "AUD"],
  ["BGN", "BGN"], ["BRL", "BRL"], ["CAD", "CAD"], ["CLP", "CLP"], ["DKK", "DKK"],
  ["HKD", "HKD"], ["HUF", "HUF"], ["IDR", "IDR"], ["ILS", "ILS"], ["INR", "INR"],
  ["ISK", "ISK"], ["KRW", "KRW"], ["MXN", "MXN"], ["MYR", "MYR"], ["NOK", "NOK"],
  ["NZD", "NZD"], ["PHP", "PHP"], ["RON", "RON"], ["SGD", "SGD"], ["THB", "THB"],
  ["TRY", "TRY"], ["UAH", "UAH"], ["XDR", "SDR"], ["ZAR", "ZAR"],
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
