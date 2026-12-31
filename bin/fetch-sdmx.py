#!/usr/bin/env python3
"""Fetch keyless Eurostat and OECD SDMX-CSV datasets into data/staging/sdmx/observations.csv.

Uses only the Python 3 standard library so CI and local runs need no Python packages.
"""

import csv
import io
import os
import sys
import urllib.request

OUTPUT_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "data",
    "staging",
    "sdmx",
    "observations.csv",
)

COUNTRY_NAMES = {
    "POL": "Poland",
    "USA": "United States",
    "CAN": "Canada",
    "GBR": "United Kingdom",
    "DEU": "Germany",
    "CHN": "China",
    "JPN": "Japan",
    "FRA": "France",
    "CZE": "Czechia",
    "SWE": "Sweden",
    "DNK": "Denmark",
    "NLD": "Netherlands",
    "EU27": "EU27",
    "OECD": "OECD",
    "G20": "G20",
}

EUROSTAT_TO_ISO3 = {
    "PL": "POL",
    "DE": "DEU",
    "FR": "FRA",
    "CZ": "CZE",
    "SE": "SWE",
    "DK": "DNK",
    "NL": "NLD",
    "US": "USA",
    "UK": "GBR",
    "EU27_2020": "EU27",
}

NACE2_SECTORS = {
    "J": ("knowledge_ai", "Information & Communication (J)"),
    "M": ("knowledge_ai", "Professional & Scientific (M)"),
    "K": ("knowledge_ai", "Finance & Insurance (K)"),
    "C": ("physical_industrial", "Manufacturing (C)"),
    "F": ("physical_industrial", "Construction (F)"),
    "B-S": ("total", "Business Economy Total (B-S)"),
}


def parse_period_date(period: str) -> tuple[str, str] | None:
    period = period.strip()
    if len(period) == 7 and period[4] == "-":
        if period[5] == "Q":
            q = int(period[6])
            month = (q - 1) * 3 + 1
            return "Q", f"{period[:4]}-{month:02d}-01"
        return "M", f"{period}-01"
    if len(period) == 4 and period.isdigit():
        return "A", f"{period}-01-01"
    return None


def fetch_csv(url: str) -> list[dict[str, str]]:
    req = urllib.request.Request(url, headers={"User-Agent": "stat-canary/1.0"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        text = resp.read().decode("utf-8-sig", "replace")
    return list(csv.DictReader(io.StringIO(text)))


def clean_field(value: str) -> str:
    return value.replace(",", ";").replace("\n", " ").replace("\r", " ").strip()


def collect_oecd_unemployment() -> list[list[str]]:
    url = (
        "https://sdmx.oecd.org/public/rest/data/"
        "OECD.SDD.TPS,DSD_LFS@DF_IALFS_UNE_M,1.0/"
        "POL+USA+CAN+GBR+DEU+JPN+OECD..._Z.Y._T.Y_GE15+Y15T24..M"
        "?startPeriod=2019-01&format=csvfile"
    )
    out = []
    for row in fetch_csv(url):
        val = row.get("OBS_VALUE", "").strip()
        if not val:
            continue
        parsed = parse_period_date(row.get("TIME_PERIOD", ""))
        if not parsed:
            continue
        freq, period_date = parsed
        iso3 = row["REF_AREA"].strip()
        age = row.get("AGE", "").strip()
        if age == "Y_GE15":
            ind_code, ind_name = "unemp_total", "Unemployment Rate (Total 15+)"
        elif age == "Y15T24":
            ind_code, ind_name = "unemp_youth", "Youth Unemployment Rate (15-24)"
        else:
            continue
        out.append([
            "oecd", "DSD_LFS@DF_IALFS_UNE_M", iso3, COUNTRY_NAMES.get(iso3, iso3),
            "labor_market", ind_code, ind_name, "TOTAL", "total", "Total Economy",
            freq, period_date, val, "pct", "true", "false",
        ])
    return out


def collect_oecd_cpi() -> list[list[str]]:
    url = (
        "https://sdmx.oecd.org/public/rest/data/"
        "OECD.SDD.TPS,DSD_PRICES@DF_PRICES_ALL,1.0/"
        "POL+USA+CAN+GBR+DEU+CHN+JPN+OECD.M.N.CPI.PA._T.N.GY"
        "?startPeriod=2019-01&format=csvfile"
    )
    out = []
    for row in fetch_csv(url):
        val = row.get("OBS_VALUE", "").strip()
        if not val:
            continue
        parsed = parse_period_date(row.get("TIME_PERIOD", ""))
        if not parsed:
            continue
        freq, period_date = parsed
        iso3 = row["REF_AREA"].strip()
        out.append([
            "oecd", "DSD_PRICES@DF_PRICES_ALL", iso3, COUNTRY_NAMES.get(iso3, iso3),
            "prices", "cpi_yoy", "CPI Inflation (YoY %)", "TOTAL", "total", "Total Economy",
            freq, period_date, val, "pct", "true", "false",
        ])
    return out


def collect_oecd_cli() -> list[list[str]]:
    url = (
        "https://sdmx.oecd.org/public/rest/data/"
        "OECD.SDD.STES,DSD_STES@DF_CLI,4.1/"
        "POL+USA+CAN+GBR+DEU+CHN+JPN+G20.M.LI...AA...H"
        "?startPeriod=2019-01&format=csvfile"
    )
    out = []
    for row in fetch_csv(url):
        val = row.get("OBS_VALUE", "").strip()
        if not val:
            continue
        parsed = parse_period_date(row.get("TIME_PERIOD", ""))
        if not parsed:
            continue
        freq, period_date = parsed
        iso3 = row["REF_AREA"].strip()
        out.append([
            "oecd", "DSD_STES@DF_CLI", iso3, COUNTRY_NAMES.get(iso3, iso3),
            "macro", "oecd_cli", "OECD Composite Leading Indicator (CLI)", "TOTAL", "total", "Total Economy",
            freq, period_date, val, "index_100", "true", "true",
        ])
    return out


def collect_oecd_gdp() -> list[list[str]]:
    url = (
        "https://sdmx.oecd.org/public/rest/data/"
        "OECD.SDD.NAD,DSD_NAMAIN1@DF_QNA_EXPENDITURE_GROWTH_OECD,1.1/"
        "Q..POL+USA+CAN+GBR+DEU+CHN+JPN+OECD.S1..B1GQ......GY."
        "?startPeriod=2019-Q1&format=csvfile"
    )
    out = []
    for row in fetch_csv(url):
        val = row.get("OBS_VALUE", "").strip()
        if not val:
            continue
        parsed = parse_period_date(row.get("TIME_PERIOD", ""))
        if not parsed:
            continue
        freq, period_date = parsed
        iso3 = row["REF_AREA"].strip()
        out.append([
            "oecd", "DSD_NAMAIN1@DF_QNA_EXPENDITURE_GROWTH_OECD", iso3, COUNTRY_NAMES.get(iso3, iso3),
            "macro", "gdp_yoy", "Real GDP Growth (YoY %)", "TOTAL", "total", "Total Economy",
            freq, period_date, val, "pct", "true", "true",
        ])
    return out


def collect_eurostat_unemployment() -> list[list[str]]:
    url = (
        "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/une_rt_m/"
        "M.SA.TOTAL+Y_LT25.PC_ACT.T.PL+DE+FR+CZ+SE+EU27_2020"
        "?startPeriod=2019-01&format=SDMX-CSV"
    )
    out = []
    for row in fetch_csv(url):
        val = row.get("OBS_VALUE", "").strip()
        if not val:
            continue
        parsed = parse_period_date(row.get("TIME_PERIOD", ""))
        if not parsed:
            continue
        freq, period_date = parsed
        geo = row["geo"].strip()
        iso3 = EUROSTAT_TO_ISO3.get(geo, geo)
        # Keep Eurostat for EU27/FR/CZ/SE (OECD covers PL/DE/US/CA/UK/JP)
        if iso3 in ("POL", "DEU"):
            continue
        age = row.get("age", "").strip()
        if age == "TOTAL":
            ind_code, ind_name = "unemp_total", "Unemployment Rate (Total 15+)"
        elif age == "Y_LT25":
            ind_code, ind_name = "unemp_youth", "Youth Unemployment Rate (<25)"
        else:
            continue
        out.append([
            "eurostat", "une_rt_m", iso3, COUNTRY_NAMES.get(iso3, iso3),
            "labor_market", ind_code, ind_name, "TOTAL", "total", "Total Economy",
            freq, period_date, val, "pct", "true", "false",
        ])
    return out


def collect_eurostat_ind_prod() -> list[list[str]]:
    url = (
        "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/sts_inpr_m/"
        "M.PRD.B-D.SCA.I21.PL+DE+FR+CZ+SE+EU27_2020"
        "?startPeriod=2019-01&format=SDMX-CSV"
    )
    out = []
    for row in fetch_csv(url):
        val = row.get("OBS_VALUE", "").strip()
        if not val:
            continue
        parsed = parse_period_date(row.get("TIME_PERIOD", ""))
        if not parsed:
            continue
        freq, period_date = parsed
        geo = row["geo"].strip()
        iso3 = EUROSTAT_TO_ISO3.get(geo, geo)
        out.append([
            "eurostat", "sts_inpr_m", iso3, COUNTRY_NAMES.get(iso3, iso3),
            "industry", "ind_prod", "Industrial Production Index (2021=100)", "B-D", "physical_industrial", "Industry (B-D)",
            freq, period_date, val, "index_2021_100", "false", "true",
        ])
    return out


def collect_eurostat_ai() -> list[list[str]]:
    url = (
        "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/isoc_eb_ai/"
        "A.GE10..E_AI_TANY.PC_ENT.PL+DE+FR+CZ+SE+DK+NL+EU27_2020"
        "?startPeriod=2021&format=SDMX-CSV"
    )
    out = []
    for row in fetch_csv(url):
        val = row.get("OBS_VALUE", "").strip()
        if not val:
            continue
        parsed = parse_period_date(row.get("TIME_PERIOD", ""))
        if not parsed:
            continue
        freq, period_date = parsed
        geo = row["geo"].strip()
        iso3 = EUROSTAT_TO_ISO3.get(geo, geo)
        out.append([
            "eurostat", "isoc_eb_ai", iso3, COUNTRY_NAMES.get(iso3, iso3),
            "ai", "ai_adoption", "Enterprises Using AI (10+ Employees)", "TOTAL", "total", "All Enterprises (10+)",
            freq, period_date, val, "pct", "true", "true",
        ])
    return out


def collect_eurostat_vacancies() -> list[list[str]]:
    url = (
        "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/jvs_q_nace2/"
        "Q.NSA.J+M+K+C+F+B-S.GE10.JVR.PL+DE+FR+CZ+SE+EU27_2020"
        "?startPeriod=2019-Q1&format=SDMX-CSV"
    )
    out = []
    for row in fetch_csv(url):
        val = row.get("OBS_VALUE", "").strip()
        if not val:
            continue
        parsed = parse_period_date(row.get("TIME_PERIOD", ""))
        if not parsed:
            continue
        freq, period_date = parsed
        geo = row["geo"].strip()
        iso3 = EUROSTAT_TO_ISO3.get(geo, geo)
        nace = row.get("nace_r2", "").strip()
        sector_group, sector_name = NACE2_SECTORS.get(nace, ("other", nace))
        out.append([
            "eurostat", "jvs_q_nace2", iso3, COUNTRY_NAMES.get(iso3, iso3),
            "labor_market", "vacancy_rate", "Job Vacancy Rate (NACE Rev. 2)", nace, sector_group, sector_name,
            freq, period_date, val, "pct", "true", "true",
        ])
    return out


def main() -> int:
    collectors = [
        ("OECD unemployment", collect_oecd_unemployment),
        ("OECD CPI YoY", collect_oecd_cpi),
        ("OECD CLI", collect_oecd_cli),
        ("OECD GDP YoY", collect_oecd_gdp),
        ("Eurostat unemployment", collect_eurostat_unemployment),
        ("Eurostat industrial production", collect_eurostat_ind_prod),
        ("Eurostat AI adoption", collect_eurostat_ai),
        ("Eurostat job vacancy rate", collect_eurostat_vacancies),
    ]
    all_rows: list[list[str]] = []
    failed = 0
    for label, fn in collectors:
        try:
            rows = fn()
            print(f"[sdmx] {label}: {len(rows)} rows", file=sys.stderr)
            all_rows.extend(rows)
        except Exception as exc:
            failed += 1
            print(f"[sdmx] WARN {label} failed: {exc}", file=sys.stderr)

    if not all_rows:
        print("[sdmx] ERROR: zero rows fetched from all SDMX feeds", file=sys.stderr)
        return 1

    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    with open(OUTPUT_PATH, "w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f)
        for row in all_rows:
            writer.writerow([clean_field(col) for col in row])
    print(f"[sdmx] Wrote {len(all_rows)} rows to {OUTPUT_PATH} ({failed} warnings)", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
