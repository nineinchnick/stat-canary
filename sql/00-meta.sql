SELECT
    format_datetime(current_timestamp, 'yyyy-MM-dd''T''HH:mm:ss''Z''') AS generated_at,
    format_datetime(max(period_date), 'yyyy-MM') AS latest_period,
    count(*) AS observation_count,
    count(DISTINCT series_id) AS series_count,
    count(DISTINCT country_code) AS country_count,
    'GUS DBW, GUS BDL, GUS TranStat, Eurostat, OECD, ECB, NBP, PSE, US BLS, UK ONS, World Bank, US Treasury, dane.gov.pl' AS sources
FROM lakehouse.canary.observations
