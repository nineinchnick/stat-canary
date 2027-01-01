import {html} from "npm:htl";

const eurostatUrl = (code) => `https://ec.europa.eu/eurostat/databrowser/view/${code}/default/table?lang=en`;

const oecdCliUrl = "https://www.oecd.org/en/topics/policy-issues/leading-indicators-and-tendency-surveys/composite-leading-indicators-cli.html";
const naceUrl = "https://ec.europa.eu/eurostat/web/nace";
const iscoUrl = "https://ilostat.ilo.org/methods/classifications/isco/";
const coaseUrl = "https://doi.org/10.1111/j.1468-0335.1937.tb00002.x";
const dbwUrl = "https://dbw.stat.gov.pl/";
const bdlUrl = "https://bdl.stat.gov.pl/";
const transtatUrl = "https://api-transtat.stat.gov.pl/apidocs/index.html";
const oecdDataUrl = "https://data-explorer.oecd.org/";

export const glossaryCategories = [
  "Statistical & chart terms",
  "Economic & labor terms",
  "Industry, occupation & education codes",
  "Data sources & agencies",
  "Eurostat datasets"
];

export const glossaryEntries = [
  // Statistical & chart terms
  {
    key: "YoY",
    label: "YoY",
    category: "Statistical & chart terms",
    short: "Year-on-year: change compared with the same month or quarter one year earlier.",
    plain: "Compares a reading with the same month or quarter a year ago (for example, March 2026 vs. March 2025). This removes predictable seasonal patterns such as holiday hiring or summer slowdowns."
  },
  {
    key: "pp",
    label: "pp",
    category: "Statistical & chart terms",
    short: "Percentage points: the simple difference between two percentages (e.g., 5% to 7% is +2 pp).",
    plain: "Used when comparing two rates or shares so the direction stays unambiguous. Moving from 4% unemployment to 6% is an increase of +2 percentage points (not +2%)."
  },
  {
    key: "SAAR",
    label: "SAAR",
    aliases: ["3M SAAR", "SAAR"],
    category: "Statistical & chart terms",
    short: "Seasonally adjusted annual rate: recent 3-month pace scaled up to a full-year equivalent.",
    plain: "Takes the change over the latest 3 months (after removing normal seasonal swings) and scales it to show what annual growth would look like if that pace continued for 12 months. Useful for spotting turning points earlier than YoY, though noisier."
  },
  {
    key: "4Q",
    label: "4Q",
    category: "Statistical & chart terms",
    short: "Trailing 4 quarters: a rolling 12-month average that smooths out single-quarter noise.",
    plain: "Averages the latest four quarters together before computing growth. This prevents one unusually noisy quarter (such as a single large office tower permit) from distorting the trend."
  },
  {
    key: "3M",
    label: "3M",
    category: "Statistical & chart terms",
    short: "3-month window or rolling 3-month average.",
    plain: "Looks at the latest three months together to capture recent momentum while smoothing single-month blips."
  },
  {
    key: "12M",
    label: "12M",
    category: "Statistical & chart terms",
    short: "12-month window or rolling 12-month average.",
    plain: "Covers a full year of monthly readings, balancing out winter and summer seasonality."
  },
  {
    key: "log_pts",
    label: "log pts (lp)",
    aliases: ["log points", "log pts", "lp"],
    category: "Statistical & chart terms",
    short: "Log points: similar to percent changes for small moves, but additive so parts sum cleanly to the total.",
    plain: "Computed as 100 × ln(new / old). For small changes (under ~10%), log points are almost identical to percent changes, with one big advantage: real output per worker plus price/mix adds up exactly to total revenue per worker."
  },
  {
    key: "z_score",
    label: "Z-score",
    aliases: ["Z-scores", "z-scores", "Z-score", "z-score"],
    category: "Statistical & chart terms",
    short: "How many typical swings away from normal a reading sits; beyond ±1.5 is Watch, beyond ±2 is Breakout.",
    plain: "Measures how unusual the latest reading is relative to its own history. 0 means right on its usual pace, -1.5 to +1.5 is normal variation, and anything past -2 or +2 is a rare move worth checking."
  },
  {
    key: "MAD",
    label: "MAD",
    category: "Statistical & chart terms",
    short: "Median Absolute Deviation: a measure of normal ups and downs that ignores extreme outlier years.",
    plain: "The median distance of past readings from their typical (median) level. Scaled by 1.4826 to match a standard deviation, it stops one extreme shock (like lockdowns) from inflating what counts as normal."
  },
  {
    key: "SD",
    label: "SD",
    category: "Statistical & chart terms",
    short: "Standard deviation: the typical size of a series's normal ups and downs.",
    plain: "Describes how widely a series usually fluctuates around its typical pace. In the regime-shift scanner, normal swing is estimated robustly using scaled MAD."
  },
  {
    key: "u_star",
    label: "u*",
    aliases: ["u*"],
    category: "Statistical & chart terms",
    short: "Implied steady-state unemployment rate: where unemployment heads if current hiring and firing rates persist.",
    plain: "Calculated as separation rate / (separation rate + job-finding rate). Even if headline unemployment still looks low today, a rising u* warns that slower re-hiring will push unemployment higher over coming quarters."
  },
  {
    key: "r",
    label: "r (correlation)",
    auto: false,
    category: "Statistical & chart terms",
    short: "Pearson correlation from -1 to +1: 0 means no linear link, while values near ±1 mean two series move together.",
    plain: "Summarizes how tightly two variables move in a straight line. A value close to 0 in a holdout test means the pattern did not predict new data."
  },
  {
    key: "YTD",
    label: "YTD",
    category: "Statistical & chart terms",
    short: "Year-to-date: cumulative total from January through the reported month or quarter.",
    plain: "Running total since the start of the calendar year. To see activity in a single quarter, we subtract the previous quarter's YTD total."
  },
  {
    key: "mean_median",
    label: "Mean vs. median",
    auto: false,
    category: "Statistical & chart terms",
    short: "Mean is the average (pulled up by top earners); median is the middle worker's paycheck.",
    plain: "Half of workers earn above the median and half below. When the mean sits far above the median, high salaries or top-tier bonuses are pulling the average upward."
  },
  {
    key: "holdout",
    label: "Holdout (out-of-sample)",
    auto: false,
    category: "Statistical & chart terms",
    short: "Testing a rule on newer data it was never fit on, to see if it actually predicts the future.",
    plain: "Patterns found in past data often disappear afterward. Splitting data into a Training window (2021-2024) and an unseen Holdout window (2025+) checks whether a forecasting signal is real or coincidence."
  },

  // Economic & labor terms
  {
    key: "GDP",
    label: "GDP",
    category: "Economic & labor terms",
    short: "Gross Domestic Product: total value of goods and services produced in an economy (real GDP removes inflation).",
    plain: "The broadest measure of economic size. Real GDP adjusts for price increases so growth reflects more goods and services produced, not just higher prices."
  },
  {
    key: "CPI",
    label: "CPI",
    category: "Economic & labor terms",
    short: "Consumer Price Index: measures how fast everyday household prices are rising (inflation).",
    plain: "Tracks the cost of a typical basket of consumer goods and services. Subtracting CPI inflation from nominal wage growth shows whether workers' purchasing power actually grew."
  },
  {
    key: "CLI",
    label: "CLI",
    aliases: ["OECD CLI", "CLI"],
    category: "Economic & labor terms",
    short: "Composite Leading Indicator: OECD index built to flag economic turning points 6-9 months ahead of GDP.",
    plain: "Combines early business surveys, orders, and financial signals into an index centered on 100 (the long-term trend). Rising vs. falling direction matters more than the exact level.",
    url: oecdCliUrl,
    sourceLabel: "OECD CLI methodology"
  },
  {
    key: "SPPI",
    label: "SPPI",
    category: "Economic & labor terms",
    short: "Services Producer Price Index: tracks the billing prices service companies charge business clients.",
    plain: "Measures business-to-business fee inflation (for example, what software consultancies charge corporate clients). Comparing IT wage growth against J62 SPPI shows whether firms can pass higher salaries on to clients.",
    url: eurostatUrl("sts_sepp_q"),
    sourceLabel: "Eurostat sts_sepp_q"
  },
  {
    key: "IP",
    label: "IP",
    category: "Economic & labor terms",
    short: "Intellectual Property products: business investment in software, databases, and R&D.",
    plain: "In national accounts (asset code N117G), covers company spending on software, data, and research rather than buildings or machinery. Comparing IP investment against total fixed investment shows whether firms are tilting capital toward technology.",
    url: eurostatUrl("namq_10_an6"),
    sourceLabel: "Eurostat namq_10_an6"
  },
  {
    key: "Capex",
    label: "Capex",
    category: "Economic & labor terms",
    short: "Capital expenditure: money firms spend on long-term assets such as software, machinery, and buildings.",
    plain: "Long-lived business investment rather than day-to-day operating costs. Tracking software's share of Capex shows whether technology is absorbing a larger slice of corporate budgets."
  },
  {
    key: "ICT",
    label: "ICT",
    category: "Economic & labor terms",
    short: "Information and Communications Technology: software, IT services, telecoms, and computing.",
    plain: "Umbrella term used by Eurostat and trade statistics for computer programming, IT consulting, hosting, telecoms, and related digital services."
  },
  {
    key: "IT",
    label: "IT",
    category: "Economic & labor terms",
    short: "Information Technology: software engineering, computer systems, and tech services.",
    plain: "Refers to computing and software industries and occupations."
  },
  {
    key: "GenAI",
    label: "GenAI",
    category: "Economic & labor terms",
    short: "Generative AI: tools that create text, code, or images (such as ChatGPT, Claude, or GitHub Copilot).",
    plain: "Modern AI systems that draft text, write code, or synthesize data from prompts. Eurostat tracks both personal and workplace GenAI adoption separately."
  },
  {
    key: "B2B",
    label: "B2B",
    category: "Economic & labor terms",
    short: "Business-to-business: in Poland, often solo IT contractors invoicing companies instead of holding payroll jobs.",
    plain: "Many Polish software engineers operate as one-person companies on B2B contracts rather than standard employment contracts. Because national payroll surveys only count employees at 10+ staff firms, B2B contractors appear in the household LFS instead."
  },
  {
    key: "BPO",
    label: "BPO",
    category: "Economic & labor terms",
    short: "Business Process Outsourcing: back-office tasks (support, billing, admin) run by external service firms.",
    plain: "Companies hired by other firms to handle standardized office workflows, customer operations, or back-office processing."
  },
  {
    key: "SSC",
    label: "SSC",
    category: "Economic & labor terms",
    short: "Shared Services Center: a company's centralized hub handling finance, HR, legal, or IT for multiple branches.",
    plain: "Large multinationals often run European shared services centers in Polish cities such as Kraków, Warsaw, Wrocław, and Gdańsk."
  },
  {
    key: "PLN",
    label: "PLN",
    category: "Economic & labor terms",
    short: "Polish zloty, Poland's national currency.",
    plain: "Gross monthly wage levels in Poland are reported in Polish zloty (PLN) before taxes and social contributions."
  },
  {
    key: "Mt",
    label: "Mt",
    category: "Economic & labor terms",
    short: "Million metric tonnes (cargo weight handled at seaports).",
    plain: "One million metric tonnes (1,000 kilotonnes). Used to summarize annual seaport import and export volumes."
  },
  {
    key: "m2",
    label: "m²",
    aliases: ["m²", "m2"],
    category: "Economic & labor terms",
    short: "Square meters of permitted building floor area.",
    plain: "Building permit indexes track total useful floor space approved for construction, rather than just the count of buildings."
  },
  {
    key: "coasean",
    label: "Coasean firm",
    auto: false,
    category: "Economic & labor terms",
    short: "Economist Ronald Coase's 1937 idea explaining what work firms keep on payroll vs. buy from outside vendors.",
    plain: "In 'The Nature of the Firm' (1937), Nobel laureate Ronald Coase asked why companies exist instead of buying every task on the open market. If AI lowers the cost of coordinating outside vendors and software tools, firms may shrink internal payroll while buying more external services.",
    url: coaseUrl,
    sourceLabel: "Coase (1937), Economica"
  },
  {
    key: "nearshoring",
    label: "Nearshoring",
    auto: false,
    category: "Economic & labor terms",
    short: "Moving software or office work to a nearby country in a similar time zone (such as Germany hiring in Poland).",
    plain: "Instead of outsourcing far away, Western European companies often open teams or buy IT services in Poland to save costs while staying in the same EU legal area and time zone."
  },
  {
    key: "voivodeship",
    label: "Voivodeship",
    auto: false,
    category: "Economic & labor terms",
    short: "One of Poland's 16 administrative provinces (regions).",
    plain: "Poland is divided into 16 voivodeships (województwa). Four contain Poland's major IT hubs: Mazowieckie (Warsaw), Małopolskie (Kraków), Dolnośląskie (Wrocław), and Pomorskie (Gdańsk/Tricity)."
  },

  // Industry, occupation & education codes
  {
    key: "NACE",
    label: "NACE Rev. 2 / 2.1",
    aliases: ["NACE Rev. 2.1", "NACE Rev. 2", "NACE 2.1", "NACE 2", "NACE"],
    category: "Industry, occupation & education codes",
    short: "EU standard industry classification; Rev. 2.1 (adopted in 2026) relettered several service sectors.",
    plain: "The European Union's system for categorizing every business by what it produces. In 2026, Rev. 2.1 split publishing (new Section J) from IT and telecoms (new Section K), shifting finance, real estate, and professional services down by one letter.",
    url: naceUrl,
    sourceLabel: "Eurostat NACE overview"
  },
  {
    key: "PKD",
    label: "PKD 2025",
    aliases: ["PKD 2025", "PKD"],
    category: "Industry, occupation & education codes",
    short: "Poland's national version of the EU NACE industry classification (PKD 2025 matches NACE Rev. 2.1).",
    plain: "Polska Klasyfikacja Działalności. Statistics Poland adopted PKD 2025 for newer vacancy, AI, and national-economy wage tables."
  },
  {
    key: "J62",
    label: "J62",
    category: "Industry, occupation & education codes",
    short: "NACE code J62: Computer programming, software consultancy, and related IT services.",
    plain: "The statistical industry bucket for software development firms, IT consultancies, and systems integrators. Under NACE Rev. 2.1, the same division number (62) sits inside Section K."
  },
  {
    key: "J63",
    label: "J63",
    category: "Industry, occupation & education codes",
    short: "NACE code J63: Information services (data processing, cloud hosting, and web portals).",
    plain: "Covers computing infrastructure, data hosting, and online information platforms."
  },
  {
    key: "div_62",
    label: "Div. 62",
    aliases: ["Division 62", "division 62", "Div. 62"],
    category: "Industry, occupation & education codes",
    short: "NACE Rev. 2.1 Division 62: Computer programming and IT consultancy (same scope as J62).",
    plain: "Polish national-economy wage and headcount statistics report Computer Programming under Division 62 (PKD 2025 / NACE Rev. 2.1)."
  },
  {
    key: "sec_j",
    label: "Section J",
    aliases: ["Section J", "section J", "Sec. J"],
    category: "Industry, occupation & education codes",
    short: "NACE Section J: Information & Communication in Rev. 2, narrowed to Publishing & Media in Rev. 2.1 (2026+).",
    plain: "Watch the classification version: in older NACE Rev. 2 tables Section J includes IT, telecoms, and media; in live NACE Rev. 2.1 tables Section J is Publishing & Media only while IT moved to Section K."
  },
  {
    key: "M69",
    label: "M69 / M70.2",
    aliases: ["M69-70.2", "M70.2", "M702", "M69"],
    category: "Industry, occupation & education codes",
    short: "NACE M69 = Legal & accounting services; M70.2 = Management consultancy.",
    plain: "Regulated or relationship-heavy professional services used as a comparison benchmark against modular software and staffing work."
  },
  {
    key: "M71",
    label: "M71",
    category: "Industry, occupation & education codes",
    short: "NACE code M71: Architectural, engineering, and technical testing services.",
    plain: "Physical-world engineering and architecture services tied to construction and industrial projects."
  },
  {
    key: "M73",
    label: "M73",
    category: "Industry, occupation & education codes",
    short: "NACE code M73: Advertising and market research.",
    plain: "Marketing, creative, and market-research agencies — a white-collar sector heavily exposed to generative AI."
  },
  {
    key: "N78",
    label: "N78",
    category: "Industry, occupation & education codes",
    short: "NACE code N78: Employment and staffing agency activities.",
    plain: "Temporary staffing and recruitment firms, which respond quickly when companies freeze hiring."
  },
  {
    key: "N82",
    label: "N82",
    category: "Industry, occupation & education codes",
    short: "NACE code N82: Office administrative, office support, and BPO services.",
    plain: "Call centers, back-office processing, and business support services."
  },
  {
    key: "ISCO-08",
    label: "ISCO-08",
    category: "Industry, occupation & education codes",
    short: "International Standard Classification of Occupations: groups jobs into major role bands (OC1-OC9).",
    plain: "Global job classification maintained by the International Labour Organization (ILO). Lets us compare entry-level desk roles (OC2 Professionals, OC4 Clerical) directly against physical trades (OC7-OC9).",
    url: iscoUrl,
    sourceLabel: "ILO ISCO-08"
  },
  {
    key: "OC2",
    label: "OC2",
    category: "Industry, occupation & education codes",
    short: "ISCO-08 group OC2: Professionals (software engineers, analysts, lawyers, doctors, teachers).",
    plain: "High-skill knowledge workers — one of the two desk-job groups most exposed to generative AI."
  },
  {
    key: "OC4",
    label: "OC4",
    category: "Industry, occupation & education codes",
    short: "ISCO-08 group OC4: Clerical support workers (office clerks, customer support, data entry).",
    plain: "Routine office administration and customer-support jobs — historically a common first rung for young workers."
  },
  {
    key: "ED5-8",
    label: "ED5-8",
    category: "Industry, occupation & education codes",
    short: "ISCED education levels 5-8: university / tertiary degrees (bachelor's, master's, doctorate).",
    plain: "International education grouping for higher education graduates."
  },
  {
    key: "ED3-4",
    label: "ED3-4",
    aliases: ["ED3-4", "ED3_4"],
    category: "Industry, occupation & education codes",
    short: "ISCED education levels 3-4: upper secondary (high school) and post-secondary non-tertiary education.",
    plain: "Workers whose highest completed schooling is high school or post-secondary non-university training."
  },
  {
    key: "ED35-45",
    label: "ED35-45",
    aliases: ["ED35-45", "ED35_45"],
    category: "Industry, occupation & education codes",
    short: "ISCED vocational upper-secondary and post-secondary trade education.",
    plain: "Workers trained in vocational and technical tracks rather than general academic degrees."
  },
  {
    key: "I_IUAI",
    label: "I_IUAI",
    category: "Industry, occupation & education codes",
    short: "Eurostat survey indicator: individuals who used generative AI for any purpose (personal, school, or work).",
    plain: "Captures broad personal curiosity and everyday consumer use of generative AI tools.",
    url: eurostatUrl("isoc_ai_iaiu"),
    sourceLabel: "Eurostat isoc_ai_iaiu"
  },
  {
    key: "I_IUAIWP",
    label: "I_IUAIWP",
    category: "Industry, occupation & education codes",
    short: "Eurostat survey indicator: individuals who used generative AI specifically at work.",
    plain: "Measures workplace integration of generative AI. Comparing I_IUAIWP against I_IUAI shows how much personal AI use converts into job use.",
    url: eurostatUrl("isoc_ai_iaiu"),
    sourceLabel: "Eurostat isoc_ai_iaiu"
  },

  // Data sources & agencies
  {
    key: "GUS",
    label: "GUS",
    category: "Data sources & agencies",
    short: "Główny Urząd Statystyczny: Statistics Poland, Poland's national statistical office.",
    plain: "Publishes Poland's official macroeconomic, labor, corporate ledger, regional, and experimental transport statistics.",
    url: dbwUrl,
    sourceLabel: "Statistics Poland"
  },
  {
    key: "DBW",
    label: "DBW",
    category: "Data sources & agencies",
    short: "Dziedzinowe Bazy Wiedzy: Statistics Poland's Domain Knowledge Databases API.",
    plain: "GUS API providing national wages, payroll employment, vacancies, enterprise AI adoption, and F-01 corporate financial statements.",
    url: dbwUrl,
    sourceLabel: "GUS DBW"
  },
  {
    key: "BDL",
    label: "BDL",
    category: "Data sources & agencies",
    short: "Bank Danych Lokalnych: Statistics Poland's Local Data Bank for regional statistics.",
    plain: "GUS database supplying monthly IT wages across Poland's 16 voivodeships.",
    url: bdlUrl,
    sourceLabel: "GUS BDL"
  },
  {
    key: "TranStat",
    label: "TranStat",
    category: "Data sources & agencies",
    short: "Statistics Poland's experimental transport dataset built from highway e-TOLL sensors and port tracking.",
    plain: "Provides fast physical-economy indicators: heavy truck counts, corridor toll transactions, intercity coaches, and maritime port cargo.",
    url: transtatUrl,
    sourceLabel: "TranStat API docs"
  },
  {
    key: "e-TOLL",
    label: "e-TOLL",
    category: "Data sources & agencies",
    short: "Poland's satellite-based electronic toll system for heavy vehicles (>3.5 tonnes) on motorways and expressways.",
    plain: "Tracks heavy truck movements across Poland's highway network automatically, without relying on company surveys."
  },
  {
    key: "GDDKiA",
    label: "GDDKiA",
    category: "Data sources & agencies",
    short: "Generalna Dyrekcja Dróg Krajowych i Autostrad: Poland's national highway authority.",
    plain: "Manages Poland's motorways and expressways. When GDDKiA adds new road sections to the e-TOLL network, raw toll counts jump artificially."
  },
  {
    key: "F-01",
    label: "F-01",
    category: "Data sources & agencies",
    short: "Statistics Poland's quarterly corporate financial filing for non-financial Polish firms with 50+ employees.",
    plain: "Reports actual company accounting ledgers — revenues, wages, external services, software investment, business trips, and materials/energy — with no survey guesswork.",
    url: dbwUrl,
    sourceLabel: "GUS DBW"
  },
  {
    key: "OECD",
    label: "OECD",
    category: "Data sources & agencies",
    short: "Organisation for Economic Co-operation and Development: 38-country economic organization.",
    plain: "Publishes comparable global macro series (GDP, inflation, unemployment, business/consumer confidence, and Composite Leading Indicators) for major economies.",
    url: oecdDataUrl,
    sourceLabel: "OECD Data Explorer"
  },
  {
    key: "ECB",
    label: "ECB",
    category: "Data sources & agencies",
    short: "European Central Bank Data Portal (SDMX-JSON): policy rates, bank lending, credit volumes, FX, and Euro Area negotiated wages.",
    plain: "Publishes harmonized European monetary, credit, interest-rate, exchange-rate, and negotiated-wage statistics.",
    url: "https://data.ecb.europa.eu/",
    sourceLabel: "ECB Data Portal"
  },
  {
    key: "NBP",
    label: "NBP",
    category: "Data sources & agencies",
    short: "National Bank of Poland (Narodowy Bank Polski): official daily PLN exchange rates (Table A) and gold prices.",
    plain: "Poland's central bank publishes daily official middle exchange rates across all Table A currencies plus daily gold prices in PLN per gram.",
    url: "https://api.nbp.pl/",
    sourceLabel: "NBP Web API"
  },
  {
    key: "PSE",
    label: "PSE",
    category: "Data sources & agencies",
    short: "Polskie Sieci Elektroenergetyczne: Polish power-grid operator publishing 15-minute electricity demand, fuel mix, and RCE market prices.",
    plain: "Provides high-frequency Polish power-system load, wind/solar/thermal generation, cross-border flows, and wholesale electricity prices (RCE).",
    url: "https://raporty.pse.pl/",
    sourceLabel: "PSE Raporty"
  },
  {
    key: "BLS",
    label: "US BLS",
    aliases: ["US BLS", "BLS"],
    category: "Data sources & agencies",
    short: "US Bureau of Labor Statistics: monthly US nonfarm payrolls, JOLTS openings/hires/quits/layoffs, wages, and CPI.",
    plain: "Publishes monthly US labor-market and inflation benchmarks across major sectors including manufacturing, construction, healthcare, hospitality, and computer systems design.",
    url: "https://www.bls.gov/developers/",
    sourceLabel: "US BLS Public API"
  },
  {
    key: "ONS",
    label: "UK ONS",
    aliases: ["UK ONS", "ONS"],
    category: "Data sources & agencies",
    short: "UK Office for National Statistics: monthly UK real GDP by broad sector and CPIH consumer inflation.",
    plain: "Publishes monthly UK GDP across total economy, production, manufacturing, construction, and services alongside CPIH price indices.",
    url: "https://developer.ons.gov.uk/",
    sourceLabel: "UK ONS API"
  },
  {
    key: "World Bank",
    label: "World Bank",
    category: "Data sources & agencies",
    short: "World Bank Data360 (WDI): annual cross-country structural macro, trade, R&D, and labor-participation benchmarks.",
    plain: "Provides harmonized annual World Development Indicators across major global economies.",
    url: "https://data360.worldbank.org/",
    sourceLabel: "World Bank Data360"
  },
  {
    key: "US Treasury",
    label: "US Treasury",
    category: "Data sources & agencies",
    short: "US Treasury Fiscal Data API: federal public debt, average Treasury interest rates, and Monthly Treasury Statement receipts/outlays/deficit.",
    plain: "Publishes official US sovereign borrowing, debt-servicing interest rates, and monthly federal budget flows.",
    url: "https://fiscaldata.treasury.gov/",
    sourceLabel: "US Treasury Fiscal Data"
  },
  {
    key: "dane.gov.pl",
    label: "dane.gov.pl",
    category: "Data sources & agencies",
    short: "Poland's Open Data Portal API: recurring Polish ministry tabular datasets (including Ministry of Finance auto imports and tax debtors).",
    plain: "Central Polish government open-data portal exposing machine-readable ministry tables via JSON:API.",
    url: "https://dane.gov.pl/",
    sourceLabel: "dane.gov.pl"
  },
  {
    key: "LFS",
    label: "LFS",
    category: "Data sources & agencies",
    short: "Labour Force Survey: quarterly household survey covering all workers, including self-employed and B2B contractors.",
    plain: "Asks households directly about their work status, job title, and industry. Because it surveys people rather than HR payrolls, it captures sole-proprietor B2B software contractors missed by enterprise payroll tables."
  },
  {
    key: "EU27",
    label: "EU27",
    category: "Data sources & agencies",
    short: "The 27 member states of the European Union (excluding the United Kingdom).",
    plain: "Standard European Union benchmark aggregate used across Eurostat surveys."
  },
  {
    key: "G20",
    label: "G20",
    category: "Data sources & agencies",
    short: "Group of Twenty major world economies.",
    plain: "Broad international economic benchmark including the US, EU, China, Japan, UK, Canada, and major emerging economies."
  },
  {
    key: "PL",
    label: "PL",
    category: "Data sources & agencies",
    short: "Poland (two-letter ISO country code).",
    plain: "Abbreviation for Poland in bilateral comparisons and compact labels."
  },
  {
    key: "DE",
    label: "DE",
    category: "Data sources & agencies",
    short: "Germany (two-letter ISO country code).",
    plain: "Abbreviation for Germany, Poland's largest trading partner and primary nearshoring benchmark."
  },
  {
    key: "UA",
    label: "UA",
    category: "Data sources & agencies",
    short: "Ukraine (two-letter ISO country code).",
    plain: "Abbreviation for Ukraine in EU temporary-protection migration statistics."
  },
  {
    key: "SDMX",
    label: "SDMX",
    category: "Data sources & agencies",
    short: "Statistical Data and Metadata Exchange: open data format used by OECD and Eurostat APIs.",
    plain: "International standard allowing automated tools (like Trino) to fetch official public statistics directly."
  },
  {
    key: "JSON-stat",
    label: "JSON-stat",
    category: "Data sources & agencies",
    short: "Lightweight JSON format used by Eurostat to publish multi-dimensional statistical tables.",
    plain: "Machine-readable web format returned by Eurostat's dissemination API."
  },

  // Eurostat datasets
  {
    key: "sts_sepr_m",
    label: "sts_sepr_m",
    category: "Eurostat datasets",
    short: "Eurostat monthly Index of Services Production (inflation-adjusted volume of services output).",
    plain: "Measures the real volume of work produced by service industries (including J62 computer programming), stripping out fee inflation.",
    url: eurostatUrl("sts_sepr_m"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "sts_setu_m",
    label: "sts_setu_m",
    category: "Eurostat datasets",
    short: "Eurostat monthly Services Turnover Index (total nominal revenue billed by service firms).",
    plain: "Measures total sales revenue in current prices. Dividing turnover by real output (sts_sepr_m) reveals the implied change in billing rates and contract mix.",
    url: eurostatUrl("sts_setu_m"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "sts_sepp_q",
    label: "sts_sepp_q",
    category: "Eurostat datasets",
    short: "Eurostat quarterly Services Producer Price Index (SPPI: business-to-business service fees).",
    plain: "Tracks the actual prices service firms charge business customers across quarters.",
    url: eurostatUrl("sts_sepp_q"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "sts_rb_q",
    label: "sts_rb_q",
    category: "Eurostat datasets",
    short: "Eurostat quarterly Business Registrations and Bankruptcies (new firm births index, 2021 = 100).",
    plain: "Tracks how many new companies are registered each quarter, including solo B2B tech firms in Section J.",
    url: eurostatUrl("sts_rb_q"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "sts_cobp_q",
    label: "sts_cobp_q",
    category: "Eurostat datasets",
    short: "Eurostat quarterly Building Permits by useful floor area (square meters) for offices, warehouses, and housing.",
    plain: "Measures newly approved construction floor space before building begins, offering a hard-money signal of white-collar office demand.",
    url: eurostatUrl("sts_cobp_q"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "sts_inpr_m",
    label: "sts_inpr_m",
    category: "Eurostat datasets",
    short: "Eurostat monthly Industrial Production Index (real output volume of factories, mining, and utilities).",
    plain: "Measures physical factory output volume, adjusted for calendar and seasonal effects.",
    url: eurostatUrl("sts_inpr_m"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "lfsq_egan22d",
    label: "lfsq_egan22d",
    category: "Eurostat datasets",
    short: "Eurostat quarterly Labour Force Survey employment by detailed 2-digit industry (e.g. J62 programming).",
    plain: "Counts everyone working in an industry — employees and self-employed/B2B contractors alike — with breakdowns by age and sex.",
    url: eurostatUrl("lfsq_egan22d"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "lfsi_long_q",
    label: "lfsi_long_q",
    category: "Eurostat datasets",
    short: "Eurostat quarterly labour market transitions (job-finding and job-separation flows).",
    plain: "Tracks what share of unemployed people find a job each quarter versus what share of employed workers lose one.",
    url: eurostatUrl("lfsi_long_q"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "lfsq_urgaed",
    label: "lfsq_urgaed",
    category: "Eurostat datasets",
    short: "Eurostat quarterly unemployment rates by education level and age group.",
    plain: "Separates unemployment among university graduates (ED5-8), high-school graduates (ED3-4), and vocational workers (ED35-45).",
    url: eurostatUrl("lfsq_urgaed"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "lfsq_egais",
    label: "lfsq_egais",
    category: "Eurostat datasets",
    short: "Eurostat quarterly employment by ISCO-08 occupation group and age band.",
    plain: "Shows whether young workers (15-24) are losing ground specifically in entry-level desk roles (OC2, OC4) compared with blue-collar trades.",
    url: eurostatUrl("lfsq_egais"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "isoc_e_aits",
    label: "isoc_e_aits",
    category: "Eurostat datasets",
    short: "Eurostat annual survey of enterprise AI adoption depth (1, 2+, or 3+ AI technologies, NACE Rev. 2.1).",
    plain: "Distinguishes companies experimenting with a single AI tool from those deploying 3 or more AI technologies in production.",
    url: eurostatUrl("isoc_e_aits"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "isoc_ai_iaiu",
    label: "isoc_ai_iaiu",
    category: "Eurostat datasets",
    short: "Eurostat annual survey of individuals' generative AI usage (overall and at work).",
    plain: "Measures what share of people aged 16-74 use generative AI tools in daily life vs. on the job, split by occupation and education.",
    url: eurostatUrl("isoc_ai_iaiu"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "isoc_eb_ai",
    label: "isoc_eb_ai",
    category: "Eurostat datasets",
    short: "Eurostat annual survey of enterprise AI adoption (NACE Rev. 2 historical series, 2021-2025).",
    plain: "Harmonized EU comparison of the share of firms (10+ staff) using AI technologies over time.",
    url: eurostatUrl("isoc_eb_ai"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "jvs_q_r21",
    label: "jvs_q_r21",
    category: "Eurostat datasets",
    short: "Eurostat quarterly Job Vacancy Statistics under NACE Rev. 2.1 (unfilled jobs as % of all posts).",
    plain: "Reports job vacancy rates — open, actively recruited positions divided by filled plus open positions — across European countries and sectors.",
    url: eurostatUrl("jvs_q_r21"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "bop_c6_q",
    label: "bop_c6_q",
    category: "Eurostat datasets",
    short: "Eurostat quarterly Balance of Payments: bilateral trade in services (including ICT exports/imports).",
    plain: "Measures cross-border trade in IT and telecom services between pairs of countries, reported independently by both buyer and seller.",
    url: eurostatUrl("bop_c6_q"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "namq_10_an6",
    label: "namq_10_an6",
    category: "Eurostat datasets",
    short: "Eurostat quarterly National Accounts fixed investment by asset type (IP products vs. total fixed assets).",
    plain: "Breaks down business investment into buildings, machinery, and Intellectual Property products (software, databases, R&D).",
    url: eurostatUrl("namq_10_an6"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "nrg_cb_em",
    label: "nrg_cb_em",
    category: "Eurostat datasets",
    short: "Eurostat monthly electricity supply balance (inland consumption, imports, and exports).",
    plain: "Tracks total national electricity demand and cross-border power trade each month.",
    url: eurostatUrl("nrg_cb_em"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "nrg_cb_pem",
    label: "nrg_cb_pem",
    category: "Eurostat datasets",
    short: "Eurostat monthly electricity generation by source (hydro, wind, solar, nuclear, fossil).",
    plain: "Shows what share of each country's electricity comes from low-carbon sources (nuclear plus renewables).",
    url: eurostatUrl("nrg_cb_pem"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "migr_asytpsm",
    label: "migr_asytpsm",
    category: "Eurostat datasets",
    short: "Eurostat monthly counts of persons holding EU temporary protection status by age group.",
    plain: "Tracks how many displaced people (predominantly from Ukraine) hold EU temporary protection in each member state.",
    url: eurostatUrl("migr_asytpsm"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "tour_occ_nim",
    label: "tour_occ_nim",
    category: "Eurostat datasets",
    short: "Eurostat monthly nights spent at tourist accommodations (foreign vs. domestic guests).",
    plain: "Measures overnight stays in hotels and similar lodging, separated into international and domestic travelers.",
    url: eurostatUrl("tour_occ_nim"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "ei_bssi_m_r2",
    label: "ei_bssi_m_r2",
    category: "Eurostat datasets",
    short: "Eurostat monthly Economic Sentiment Indicator (ESI) and industry, services, retail, construction, and consumer confidence.",
    plain: "Forward-looking monthly business and consumer surveys published before hard output and hiring statistics.",
    url: eurostatUrl("ei_bssi_m_r2"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "sts_trtu_m",
    label: "sts_trtu_m",
    category: "Eurostat datasets",
    short: "Eurostat monthly Retail Trade Volume Index (G47, calendar and seasonally adjusted).",
    plain: "Tracks real inflation-adjusted household retail spending volume across European economies.",
    url: eurostatUrl("sts_trtu_m"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "sts_copr_m",
    label: "sts_copr_m",
    category: "Eurostat datasets",
    short: "Eurostat monthly Construction Production Index (Section F, calendar and seasonally adjusted).",
    plain: "Measures real monthly construction activity across buildings and civil engineering.",
    url: eurostatUrl("sts_copr_m"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "sts_inppd_m",
    label: "sts_inppd_m",
    category: "Eurostat datasets",
    short: "Eurostat monthly Domestic Industrial Producer Price Index (PPI, B-E36).",
    plain: "Measures factory-gate prices charged by domestic industrial producers, an upstream inflation indicator.",
    url: eurostatUrl("sts_inppd_m"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "prc_hpi_q",
    label: "prc_hpi_q",
    category: "Eurostat datasets",
    short: "Eurostat quarterly House Price Index (residential dwellings, 2015 = 100).",
    plain: "Tracks transaction prices of all new and existing residential dwellings bought by households.",
    url: eurostatUrl("prc_hpi_q"),
    sourceLabel: "Eurostat Databrowser"
  },
  {
    key: "prc_hicp_manr",
    label: "prc_hicp_manr",
    category: "Eurostat datasets",
    short: "Eurostat monthly Harmonised Index of Consumer Prices (HICP) annual inflation rate.",
    plain: "Comparable EU consumer inflation broken down into headline, core (ex energy and food), energy, and services.",
    url: eurostatUrl("prc_hicp_manr"),
    sourceLabel: "Eurostat Databrowser"
  }
];

const entryByKey = new Map(glossaryEntries.map((entry) => [entry.key, entry]));

const aliasToEntry = new Map();
for (const entry of glossaryEntries) {
  if (entry.auto === false) continue;
  const tokens = entry.aliases ?? [entry.key];
  for (const token of tokens) aliasToEntry.set(token, entry);
}

const sortedTokens = [...aliasToEntry.keys()].sort((a, b) => b.length - a.length);
const tokenPattern = new RegExp(
  `(?<![A-Za-z0-9_])(${sortedTokens.map(escapeRegex).join("|")})(?![A-Za-z0-9_])`,
  "g"
);

/** Renders a single acronym or term with an accessible hover/focus definition (title attribute). */
export function abbr(key, label) {
  const entry = entryByKey.get(key) ?? aliasToEntry.get(key);
  const text = label ?? entry?.label ?? key;
  if (!entry) return text;
  return html`<abbr class="term" title=${entry.short} tabindex="0">${text}</abbr>`;
}

/** Renders a clickable reference link with hover definition for a dataset code or concept. */
export function refLink(key, label) {
  const entry = entryByKey.get(key);
  const text = label ?? entry?.label ?? key;
  if (!entry?.url) return abbr(key, text);
  const isDataset = entry.category === "Eurostat datasets";
  return html`<a class="ref-link" href=${entry.url} target="_blank" rel="noopener" title=${entry.short}>${isDataset ? html`<code>${text}</code>` : text}</a>`;
}

/** Wraps recognized acronyms and dataset codes in a plain string with <abbr title="..."> nodes. */
export function annotateText(text) {
  if (typeof text !== "string" || !text) return text;
  const parts = [];
  let lastIndex = 0;
  tokenPattern.lastIndex = 0;
  for (const match of text.matchAll(tokenPattern)) {
    const start = match.index;
    const token = match[0];
    if (start > lastIndex) parts.push(text.slice(lastIndex, start));
    const entry = aliasToEntry.get(token);
    parts.push(entry ? html`<abbr class="term" title=${entry.short} tabindex="0">${token}</abbr>` : token);
    lastIndex = start + token.length;
  }
  if (lastIndex === 0) return text;
  if (lastIndex < text.length) parts.push(text.slice(lastIndex));
  return parts;
}

/** Collapsible plain-English guide box for deeper intuition without crowding the page. */
export function plainGuide(summary, items, {open = false} = {}) {
  return html`<details class="explainer" open=${open}>
    <summary>${summary}</summary>
    <div class="explainer-body">
      ${items.map(({lead, text}) => html`<p>${lead ? html`<strong>${annotateText(lead)}</strong> ` : null}${annotateText(text)}</p>`)}
    </div>
  </details>`;
}

/** Compact per-page Sources & References section linking datasets, agencies, and the full Glossary. */
export function referencesSection(keys, {title = "Sources & references"} = {}) {
  const entries = keys.map((key) => entryByKey.get(key)).filter(Boolean);
  if (!entries.length) return html`<span></span>`;
  return html`<section class="references">
    <h2>${title}</h2>
    <p class="references-intro">Hover any dotted acronym on this page for a quick definition, or browse the <a href="./methodology#glossary">full glossary &amp; methodology</a>.</p>
    <ul>
      ${entries.map((entry) => html`<li>
        <strong>${entry.url
          ? html`<a href=${entry.url} target="_blank" rel="noopener">${entry.category === "Eurostat datasets" ? html`<code>${entry.label}</code>` : entry.label}</a>`
          : entry.label}</strong>
        ${entry.url && entry.sourceLabel ? html`<span class="ref-source"> (${entry.sourceLabel})</span>` : null}
        <span> — ${entry.short}</span>
      </li>`)}
    </ul>
  </section>`;
}

/** Renders the complete categorized Glossary & References tables on methodology.md. */
export function glossaryTables() {
  return html`<div class="glossary-groups">
    ${glossaryCategories.map((category) => {
      const items = glossaryEntries.filter((entry) => entry.category === category);
      return html`<div class="glossary-group">
        <h3>${category}</h3>
        <div class="prose-table">
          <table>
            <thead>
              <tr>
                <th>Term</th>
                <th>In plain English</th>
                <th>Reference</th>
              </tr>
            </thead>
            <tbody>
              ${items.map((entry) => html`<tr>
                <td><strong>${entry.category === "Eurostat datasets" ? html`<code>${entry.label}</code>` : entry.label}</strong></td>
                <td>${entry.plain}</td>
                <td>${entry.url ? html`<a href=${entry.url} target="_blank" rel="noopener">${entry.sourceLabel ?? "Source"}</a>` : "–"}</td>
              </tr>`)}
            </tbody>
          </table>
        </div>
      </div>`;
    })}
  </div>`;
}

function escapeRegex(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}
