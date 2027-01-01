const countries = new Map([
  ["POL", {name: "Poland", color: "var(--canary)"}],
  ["USA", {name: "United States", color: "var(--blue)"}],
  ["CAN", {name: "Canada", color: "var(--green)"}],
  ["GBR", {name: "United Kingdom", color: "var(--magenta)"}],
  ["DEU", {name: "Germany", color: "var(--violet)"}],
  ["CHN", {name: "China", color: "var(--red)"}],
  ["JPN", {name: "Japan", color: "var(--aqua)"}],
  ["EU27", {name: "EU27", color: "var(--reference)"}],
  ["OECD", {name: "OECD", color: "var(--benchmark)"}],
  ["G20", {name: "G20", color: "var(--benchmark)"}],
  ["FRA", {name: "France", color: "var(--context)"}],
  ["CZE", {name: "Czechia", color: "var(--context)"}],
  ["SWE", {name: "Sweden", color: "var(--context)"}],
  ["DNK", {name: "Denmark", color: "var(--context)"}],
  ["NLD", {name: "Netherlands", color: "var(--context)"}],
  ["EA", {name: "Euro Area", color: "var(--reference)"}],
  ["CHE", {name: "Switzerland", color: "var(--context)"}]
]);

const domains = new Map([
  ["labor_market", "Labor market"],
  ["wages", "Wages"],
  ["prices", "Prices"],
  ["industry", "Industry"],
  ["transport", "Transport"],
  ["macro", "Macro"],
  ["ai", "AI"],
  ["business_demography", "Business demography"],
  ["services", "Services"],
  ["construction", "Construction"],
  ["energy", "Energy"],
  ["demographics", "Demographics"],
  ["trade", "Trade"],
  ["finance", "Finance & credit"]
]);

const sources = new Map([
  ["dbw", "GUS DBW"],
  ["bdl", "GUS BDL"],
  ["transtat", "GUS TranStat"],
  ["eurostat", "Eurostat"],
  ["oecd", "OECD"],
  ["ecb", "ECB"],
  ["nbp", "NBP"],
  ["pse", "PSE"],
  ["bls", "US BLS"],
  ["ons", "UK ONS"],
  ["worldbank", "World Bank"],
  ["treasury", "US Treasury"],
  ["dane", "dane.gov.pl"]
]);

export const sectorGroups = new Map([
  ["total", {name: "Total", color: "var(--reference)"}],
  ["knowledge_ai", {name: "Knowledge / AI-exposed", color: "var(--canary)"}],
  ["physical_industrial", {name: "Physical / industrial", color: "var(--blue)"}],
  ["trade_hospitality", {name: "Trade / hospitality", color: "var(--aqua)"}],
  ["other", {name: "Other", color: "var(--context)"}]
]);

export const countryCodes = [...countries.keys()];

export const countryName = (code) => countries.get(code)?.name ?? code;

export const countryColor = (code) => countries.get(code)?.color ?? "var(--context)";

export const domainName = (domain) => domains.get(domain) ?? humanize(domain);

export const sourceName = (source) => sources.get(source) ?? source;

export function humanize(code) {
  const words = String(code ?? "").replaceAll("_", " ").toLowerCase();
  return words.charAt(0).toUpperCase() + words.slice(1);
}
