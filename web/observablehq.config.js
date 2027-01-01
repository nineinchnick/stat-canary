const repository = "https://github.com/nineinchnick/stat-canary";

const favicon =
  "data:image/svg+xml," +
  encodeURIComponent(
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><rect width="32" height="32" rx="6" fill="#d97706"/><path d="M5 21l6-5 5 3 10-11" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/><circle cx="26" cy="8" r="3" fill="#fff"/></svg>`
  );

export default {
  root: "src",
  output: "dist",
  base: "/stat-canary",
  title: "stat-canary",
  home: "stat-canary",
  pages: [
    {name: "Canary Radar", path: "/index"},
    {name: "Software & Nearshoring", path: "/software-economics"},
    {name: "Labor Flows & Cohorts", path: "/labor-micro"},
    {name: "Concrete, Freight & Power", path: "/physical-economy"},
    {name: "AI & Labor Shift", path: "/ai-labor"},
    {name: "Major Economies", path: "/global"},
    {name: "Inflections & Real Economy", path: "/momentum"},
    {name: "Poland Regional Pulse", path: "/regions"},
    {name: "Methodology & Glossary", path: "/methodology"}
  ],
  style: "style.css",
  // The default stylesheet comes from Google Fonts; system fonts avoid sending visitors' IP addresses there.
  globalStylesheets: [],
  toc: false,
  pager: true,
  head: `<meta name="description" content="Early trend detection over Statistics Poland (GUS), Eurostat, and OECD public data">
<link rel="icon" href="${favicon}">`,
  header: `<a class="brand" href="./">stat-canary</a>
<span class="brand-tagline">Early trend detection over Statistics Poland (GUS), Eurostat, and OECD public data</span>
<a class="brand-repository" href="${repository}" target="_blank" rel="noopener">GitHub</a>`,
  footer: `Data: Statistics Poland (GUS), Eurostat, OECD. Signals are statistical, not forecasts. <a href="./methodology#glossary">Glossary</a> · <a href="${repository}" target="_blank" rel="noopener">Source code and SQL</a>.`
};
