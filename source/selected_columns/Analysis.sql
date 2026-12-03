/* =====================================================================
   Climate Warehouse | Analysis Queries on the Gold layer
   Global filters used in the analysis:
     - Entity type = 'Country'  (excludes Territory / Historical / Special)
     - Years 1990-2022 (common coverage across all sources)
     - GDP: always GDP2021PPP (never mix with GDP2011PPP)
   ===================================================================== */

USE ClimateWarehouse_dw;
GO


/* ---------------------------------------------------------------------
   Q1 | DATA COVERAGE: global series
   Purpose : For each global series, show first year, last year, number of
             observations and missing years inside the range.
   Why     : To know which years each series covers before building visuals.
   Findings: No gaps in any series. Arctic ice starts 1987 (the 30-day
             rule in Gold drops 1979-1986). Forest starts 1992. Sea level
             CSIRO 1880-2013, NOAA 1993-2023. Temperature 1940-2025.
   --------------------------------------------------------------------- */
SELECT d.SeriesCode,
       d.Unit,
       MIN(f.YearKey)            AS FirstYear,
       MAX(f.YearKey)            AS LastYear,
       COUNT(*)                  AS Observations,
       MAX(f.YearKey) - MIN(f.YearKey) + 1 - COUNT(*) AS MissingYearsInRange
FROM gold.FactGlobalAnnual AS f
JOIN gold.DimGlobalSeries AS d ON d.GlobalSeriesKey = f.GlobalSeriesKey
GROUP BY d.SeriesCode, d.Unit
ORDER BY d.SeriesCode;



/* ---------------------------------------------------------------------
   Q2 | DATA COVERAGE: country indicators (compact version)
   Purpose : Count non-NULL rows per key indicator, for countries only,
             1990-2022. Compare each column with TotalRows to get the
             completeness percentage.
   Findings: Population, CO2, Forest, GDP2021 are almost complete.
             ConsumptionCO2 is the weakest (about 61% complete).
   --------------------------------------------------------------------- */
SELECT
    COUNT(DISTINCT f.CountryKey)        AS Countries,
    COUNT(f.TerritorialCO2Mt)           AS CO2_Rows,
    COUNT(f.ConsumptionCO2Mt)           AS Consumption_Rows,
    COUNT(f.Population)                 AS Population_Rows,
    COUNT(f.GDP2021PPP)                 AS GDP2021_Rows,
    COUNT(f.RenewablesElectricityPct)   AS Renewables_Rows,
    COUNT(f.ElectricityCarbonIntensity) AS CarbonIntensity_Rows,
    COUNT(f.ElectricityAccessPct)       AS ElecAccess_Rows,
    COUNT(f.ForestPct)                  AS Forest_Rows,
    COUNT(f.IncomeGroup)                AS Income_Rows,
    COUNT(f.LandUseChangeCO2Mt)         AS LUC_Rows,
    COUNT_BIG(*)                        AS TotalRows
FROM gold.FactCountryYear AS f
JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
WHERE c.EntityType = 'Country'
  AND f.YearKey BETWEEN 1990 AND 2022;



/* ---------------------------------------------------------------------
   Q3 | DATA COVERAGE: country indicators by entity type (full version)
   Purpose : First year, last year and row count of each indicator,
             split by EntityType (Country / Territory / Historical / Special).
   Why     : To justify the filter EntityType = 'Country' in all analysis.
   Findings: Historical entities have no CO2 data at all. Countries (195)
             hold almost all the usable data.
   --------------------------------------------------------------------- */
SELECT
    c.EntityType,
    COUNT(DISTINCT f.CountryKey) AS Entities,

    MIN(CASE WHEN f.TerritorialCO2Mt IS NOT NULL THEN f.YearKey END) AS CO2_First,
    MAX(CASE WHEN f.TerritorialCO2Mt IS NOT NULL THEN f.YearKey END) AS CO2_Last,
    COUNT(f.TerritorialCO2Mt)          AS CO2_Rows,

    MIN(CASE WHEN f.ConsumptionCO2Mt IS NOT NULL THEN f.YearKey END) AS Cons_First,
    MAX(CASE WHEN f.ConsumptionCO2Mt IS NOT NULL THEN f.YearKey END) AS Cons_Last,
    COUNT(f.ConsumptionCO2Mt)          AS Cons_Rows,

    MIN(CASE WHEN f.Population IS NOT NULL THEN f.YearKey END)       AS Pop_First,
    COUNT(f.Population)                AS Pop_Rows,

    MIN(CASE WHEN f.GDP2021PPP IS NOT NULL THEN f.YearKey END)       AS GDP21_First,
    MAX(CASE WHEN f.GDP2021PPP IS NOT NULL THEN f.YearKey END)       AS GDP21_Last,
    COUNT(f.GDP2021PPP)                AS GDP21_Rows,

    MIN(CASE WHEN f.GDP2011PPP IS NOT NULL THEN f.YearKey END)       AS GDP11_First,
    MAX(CASE WHEN f.GDP2011PPP IS NOT NULL THEN f.YearKey END)       AS GDP11_Last,
    COUNT(f.GDP2011PPP)                AS GDP11_Rows,

    MIN(CASE WHEN f.RenewablesElectricityPct IS NOT NULL THEN f.YearKey END) AS Ren_First,
    MAX(CASE WHEN f.RenewablesElectricityPct IS NOT NULL THEN f.YearKey END) AS Ren_Last,
    COUNT(f.RenewablesElectricityPct)  AS Ren_Rows,

    COUNT(f.ElectricityCarbonIntensity) AS CarbonIntensity_Rows,
    COUNT(f.ElectricityAccessPct)       AS ElecAccess_Rows,

    MIN(CASE WHEN f.ForestPct IS NOT NULL THEN f.YearKey END)        AS Forest_First,
    MAX(CASE WHEN f.ForestPct IS NOT NULL THEN f.YearKey END)        AS Forest_Last,
    COUNT(f.ForestPct)                 AS Forest_Rows,

    COUNT(f.IncomeGroup)               AS Income_Rows,
    COUNT(f.TemperatureAnomalyC)       AS Temp_Rows,
    COUNT(f.LandUseChangeCO2Mt)        AS LUC_Rows,
    COUNT_BIG(*)                       AS TotalRows
FROM gold.FactCountryYear AS f
JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
GROUP BY c.EntityType
ORDER BY c.EntityType;



/* ---------------------------------------------------------------------
   Q4 | BUSINESS QUESTION 1: Top 10 CO2 emitters in 2022
   Purpose : Rank countries by territorial CO2 and show each country's
             share of the world total.
   Notes   : World total comes from FactGlobalAnnual because the WORLD row
             is excluded from FactCountryYear.
   Findings: China 31.2%, US 13.5%, India 7.5%. The top 10 together are
             about 68% of global CO2.
   --------------------------------------------------------------------- */
WITH w AS (
    SELECT f.[Value] AS WorldCO2
    FROM gold.FactGlobalAnnual AS f
    JOIN gold.DimGlobalSeries AS d ON d.GlobalSeriesKey = f.GlobalSeriesKey
    WHERE d.SeriesCode = 'WORLD_TERRITORIAL_CO2' AND f.YearKey = 2022
)
SELECT TOP (10)
       c.CountryName,
       f.TerritorialCO2Mt,
       CAST(100.0 * f.TerritorialCO2Mt / w.WorldCO2 AS DECIMAL(5,2)) AS PctOfWorld
FROM gold.FactCountryYear AS f
JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
CROSS JOIN w
WHERE f.YearKey = 2022
  AND c.EntityType = 'Country'
  AND f.TerritorialCO2Mt IS NOT NULL
ORDER BY f.TerritorialCO2Mt DESC;



/* ---------------------------------------------------------------------
   Q5 | BUSINESS QUESTION 3: CO2 per capita in 2022
   Purpose : Top 10 countries by tonnes of CO2 per person, and compare
             them with the total-emissions ranking from Q4.
   Notes   : Countries under 1 million people are excluded so tiny
             states do not distort the ranking.
   Findings: Qatar 37.9, Kuwait 25.2, Trinidad & Tobago 25.1 tonnes per
             person. Highest total is not highest per capita. Only
             Saudi Arabia and the US appear in both lists.
   --------------------------------------------------------------------- */
SELECT TOP (10)
       c.CountryName,
       f.Population,
       f.TerritorialCO2Mt,
       CAST(f.TerritorialCO2Mt * 1000000.0 / f.Population AS DECIMAL(10,2)) AS TonnesPerCapita
FROM gold.FactCountryYear AS f
JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
WHERE f.YearKey = 2022
  AND c.EntityType = 'Country'
  AND f.Population >= 1000000
  AND f.TerritorialCO2Mt IS NOT NULL
ORDER BY TonnesPerCapita DESC;



/* ---------------------------------------------------------------------
   Q6 | BUSINESS QUESTION 4: Territorial vs Consumption CO2 (2022)
   Purpose : Find top 10 net importers and top 10 net exporters of
             emissions.
   Logic   : Consumption - Territorial.
             Positive = the country consumes more emissions than it emits
             (net importer). Negative = it emits more than it consumes
             (net exporter).
   Notes   : Only countries with Consumption data (about 61% coverage).
             NetImportPct shows the size relative to the country itself
             (Singapore is an outlier at about 300%).
   Findings: US, UK, Japan, Germany, France are importers. China (-1,285 Mt),
             India, Russia are exporters.
   --------------------------------------------------------------------- */
WITH d AS (
    SELECT c.CountryName,
           f.TerritorialCO2Mt AS Territorial,
           f.ConsumptionCO2Mt AS Consumption,
           f.ConsumptionCO2Mt - f.TerritorialCO2Mt AS NetImportMt,
           CAST(100.0 * (f.ConsumptionCO2Mt - f.TerritorialCO2Mt)
                / f.TerritorialCO2Mt AS DECIMAL(8,2)) AS NetImportPct
    FROM gold.FactCountryYear AS f
    JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
    WHERE f.YearKey = 2022
      AND c.EntityType = 'Country'
      AND f.Population >= 1000000
      AND f.TerritorialCO2Mt > 0
      AND f.ConsumptionCO2Mt IS NOT NULL
)
SELECT * FROM (
    SELECT TOP (10) 'Net importer' AS Grp, CountryName, Territorial, Consumption, NetImportMt, NetImportPct
    FROM d ORDER BY NetImportMt DESC
) AS a
UNION ALL
SELECT * FROM (
    SELECT TOP (10) 'Net exporter' AS Grp, CountryName, Territorial, Consumption, NetImportMt, NetImportPct
    FROM d ORDER BY NetImportMt ASC
) AS b
ORDER BY Grp DESC, NetImportMt DESC;



/* ---------------------------------------------------------------------
   Q7 | BUSINESS QUESTION 5: Emissions by sector, 1990 vs 2022
   Purpose : Show the size, share and growth of each main sector.
   Notes   : Uses SectorLevel = 'Sector' only, to avoid double counting
             (Energy already contains its subsectors; Totals and Bunker
             Fuels are excluded). LULUCF is excluded because it can be
             negative and distorts shares. Values are all greenhouse
             gases (MtCO2e), so they are higher than CO2 alone.
   Findings: Energy is about 77% of emissions. Industrial Processes grew
             fastest (+191%). Agriculture's share fell from 16.8% to 12.7%.
   --------------------------------------------------------------------- */
WITH s AS (
    SELECT f.YearKey, d.SectorName, SUM(f.EmissionsMtCO2e) AS Mt
    FROM gold.FactCountrySectorYear AS f
    JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
    JOIN gold.DimSector  AS d ON d.SectorKey  = f.SectorKey
    WHERE c.EntityType = 'Country'
      AND d.SectorLevel = 'Sector'
      AND d.SectorName <> N'Land Use, Land-Use Change and Forestry'
      AND f.YearKey IN (1990, 2022)
    GROUP BY f.YearKey, d.SectorName
),
p AS (
    SELECT SectorName,
           MAX(CASE WHEN YearKey = 1990 THEN Mt END) AS Mt_1990,
           MAX(CASE WHEN YearKey = 2022 THEN Mt END) AS Mt_2022
    FROM s GROUP BY SectorName
)
SELECT SectorName,
       CAST(Mt_1990 AS DECIMAL(12,1)) AS Mt_1990,
       CAST(Mt_2022 AS DECIMAL(12,1)) AS Mt_2022,
       CAST(100.0 * Mt_1990 / SUM(Mt_1990) OVER () AS DECIMAL(5,1)) AS Share_1990,
       CAST(100.0 * Mt_2022 / SUM(Mt_2022) OVER () AS DECIMAL(5,1)) AS Share_2022,
       CAST(100.0 * (Mt_2022 - Mt_1990) / Mt_1990 AS DECIMAL(6,1)) AS GrowthPct
FROM p
ORDER BY Mt_2022 DESC;



/* ---------------------------------------------------------------------
   Q8a | BUSINESS QUESTION 6: Biggest increase in renewable electricity
   Purpose : Countries that raised their renewables share of electricity
             the most between 2000 and 2022 (in percentage points).
   Notes   : Excludes countries under 1 million people and those that
             generate under 5 TWh. "Renewables" includes hydro, so gains
             in Kenya, Cambodia, etc. are mostly hydropower.
   Findings: Denmark +65.3, Cambodia +59.2, Kenya +47.4, UK +39.0.
   --------------------------------------------------------------------- */
SELECT TOP (15)
       c.CountryName,
       a.RenewablesElectricityPct AS Ren_2000,
       b.RenewablesElectricityPct AS Ren_2022,
       CAST(b.RenewablesElectricityPct - a.RenewablesElectricityPct AS DECIMAL(6,1)) AS ChangePts
FROM gold.FactCountryYear AS a
JOIN gold.FactCountryYear AS b ON b.CountryKey = a.CountryKey AND b.YearKey = 2022
JOIN gold.DimCountry AS c ON c.CountryKey = a.CountryKey
WHERE a.YearKey = 2000
  AND c.EntityType = 'Country'
  AND b.Population >= 1000000
  AND a.RenewablesElectricityPct IS NOT NULL
  AND b.RenewablesElectricityPct IS NOT NULL
  AND b.ElectricityGenerationTWh >= 5
ORDER BY ChangePts DESC;


/* ---------------------------------------------------------------------
   Q8b | BUSINESS QUESTION 8: Electricity mix of the 10 largest generators
   Purpose : Share of coal, gas, oil, nuclear and renewables in electricity
             generation for the top 10 generating countries in 2022.
   Notes   : Shares do not sum to exactly 100% because other sources
             (e.g. biofuel) are not shown separately.
   Findings: China and India rely on coal; US and Russia on gas; Brazil
             and Canada on renewables (mostly hydro); France on nuclear.
   --------------------------------------------------------------------- */
SELECT TOP (10)
       c.CountryName,
       CAST(f.ElectricityGenerationTWh AS DECIMAL(10,0)) AS TotalTWh,
       CAST(100.0 * f.CoalElectricityTWh      / f.ElectricityGenerationTWh AS DECIMAL(5,1)) AS CoalPct,
       CAST(100.0 * f.GasElectricityTWh       / f.ElectricityGenerationTWh AS DECIMAL(5,1)) AS GasPct,
       CAST(100.0 * f.OilElectricityTWh       / f.ElectricityGenerationTWh AS DECIMAL(5,1)) AS OilPct,
       CAST(100.0 * f.NuclearElectricityTWh   / f.ElectricityGenerationTWh AS DECIMAL(5,1)) AS NuclearPct,
       CAST(100.0 * f.RenewablesElectricityTWh/ f.ElectricityGenerationTWh AS DECIMAL(5,1)) AS RenewablesPct
FROM gold.FactCountryYear AS f
JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
WHERE f.YearKey = 2022
  AND c.EntityType = 'Country'
  AND f.ElectricityGenerationTWh > 0
ORDER BY f.ElectricityGenerationTWh DESC;



/* ---------------------------------------------------------------------
   Q9 | BUSINESS QUESTIONS 9 and 10: Temperature by decade and
        cumulative CO2
   Purpose : Average global temperature anomaly per decade, next to
             annual and cumulative global CO2 (running total).
   Notes   : Anomaly = difference from the 1991-2020 average, so negative
             means colder than that baseline. The 2020s decade is
             incomplete (2020-2025 only). Cumulative CO2 is computed here
             as a running sum of WORLD_TERRITORIAL_CO2 starting in 1750.
             Both series rise with time, so this shows a trend, not proof
             of causation.
   Findings: Anomaly goes from about -0.66 C (1940s) to +0.47 C (2020s).
             Cumulative CO2 reaches about 1,849 Gt by the 2020s.
   --------------------------------------------------------------------- */
WITH t AS (
    SELECT f.YearKey, f.[Value] AS TempAnomaly
    FROM gold.FactGlobalAnnual AS f
    JOIN gold.DimGlobalSeries AS d ON d.GlobalSeriesKey = f.GlobalSeriesKey
    WHERE d.SeriesCode = 'WORLD_TEMP_ANOMALY'
),
co2 AS (
    SELECT f.YearKey,
           f.[Value] AS AnnualCO2Mt,
           SUM(f.[Value]) OVER (ORDER BY f.YearKey
                                ROWS UNBOUNDED PRECEDING) AS CumulativeCO2Mt
    FROM gold.FactGlobalAnnual AS f
    JOIN gold.DimGlobalSeries AS d ON d.GlobalSeriesKey = f.GlobalSeriesKey
    WHERE d.SeriesCode = 'WORLD_TERRITORIAL_CO2'
)
SELECT y.Decade,
       CAST(AVG(t.TempAnomaly) AS DECIMAL(6,3))              AS AvgTempAnomalyC,
       CAST(MAX(co2.CumulativeCO2Mt) / 1000.0 AS DECIMAL(10,1)) AS CumulativeCO2_Gt_EndOfDecade,
       CAST(AVG(co2.AnnualCO2Mt) / 1000.0 AS DECIMAL(10,2))     AS AvgAnnualCO2_Gt
FROM t
JOIN co2 ON co2.YearKey = t.YearKey
JOIN gold.DimYear AS y ON y.YearKey = t.YearKey
GROUP BY y.Decade
ORDER BY y.Decade;



/* ---------------------------------------------------------------------
   Q10 | BUSINESS QUESTIONS 13 and 15: Disaster deaths by type and decade
   Purpose : Which disaster type killed the most in each decade (1990+),
             and how each type changed over time.
   Notes   : IsReportedTotal = 0 removes the "All disasters" row to avoid
             double counting. Earthquakes and Volcanoes are geological, not
             climate-related, so filter them out for climate-only visuals.
             The 2020s decade is incomplete (use average deaths per year
             if comparing decades).
   Findings: Floods and Storms deaths fell over time; Extreme temperatures
             rose sharply (9k in the 1990s to 210k in the 2020s).
   --------------------------------------------------------------------- */
SELECT y.Decade,
       t.DisasterTypeName,
       SUM(f.ReportedDeaths) AS TotalDeaths
FROM gold.FactCountryDisasterYear AS f
JOIN gold.DimCountry      AS c ON c.CountryKey = f.CountryKey
JOIN gold.DimDisasterType AS t ON t.DisasterTypeKey = f.DisasterTypeKey
JOIN gold.DimYear         AS y ON y.YearKey = f.YearKey
WHERE c.EntityType = 'Country'
  AND t.IsReportedTotal = 0
  AND f.YearKey >= 1990
GROUP BY y.Decade, t.DisasterTypeName
ORDER BY y.Decade, TotalDeaths DESC;



/* ---------------------------------------------------------------------
   Q11 | BUSINESS QUESTIONS 16 and 18: Income group, emissions, GDP and
        electricity access (2022)
   Purpose : Per World Bank income group: population, total CO2, CO2 per
             capita, GDP per capita and electricity access.
   Notes   : Per-capita values are computed as sum / sum (not an average
             of country ratios), so small countries do not distort them.
             GDP uses GDP2021PPP. Electricity access is a simple average
             across countries, not population-weighted. Only countries
             with an income classification in 2022 are included.
   Findings: High income emits about 10.1 t per person vs 0.28 t in low
             income (about 36x). Low-income electricity access is only
             about 42%.
   --------------------------------------------------------------------- */
WITH base AS (
    SELECT f.CountryKey,
           f.IncomeGroup,
           f.Population,
           f.TerritorialCO2Mt,
           f.GDP2021PPP,
           f.ElectricityAccessPct
    FROM gold.FactCountryYear AS f
    JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
    WHERE f.YearKey = 2022
      AND c.EntityType = 'Country'
      AND f.IncomeGroup IS NOT NULL
      AND f.Population IS NOT NULL
      AND f.TerritorialCO2Mt IS NOT NULL
)
SELECT IncomeGroup,
       COUNT(*) AS Countries,
       CAST(SUM(Population) / 1000000.0 AS DECIMAL(10,0)) AS PopulationMillions,
       CAST(SUM(TerritorialCO2Mt) / 1000.0 AS DECIMAL(10,2)) AS TotalCO2_Gt,
       CAST(SUM(TerritorialCO2Mt) * 1000000.0 / SUM(Population) AS DECIMAL(10,2)) AS TonnesPerCapita,
       CAST(SUM(GDP2021PPP) / NULLIF(SUM(CASE WHEN GDP2021PPP IS NOT NULL THEN Population END), 0) AS DECIMAL(12,0)) AS GDPPerCapita_2021PPP,
       CAST(AVG(ElectricityAccessPct) AS DECIMAL(6,1)) AS AvgElectricityAccessPct
FROM base
GROUP BY IncomeGroup
ORDER BY TonnesPerCapita DESC;



/* ---------------------------------------------------------------------
   Q12 | BUSINESS QUESTION 14: Climate-disaster deaths per million people,
        by income group (1990-2022)
   Purpose : Compare how exposed each income group is to climate-related
             disasters, normalised by population.
   Notes   : Only climate types (Floods, Storms, Droughts, Extreme
             temperatures, Wildfires, Landslides); Earthquakes and
             Volcanoes excluded. A country-year with no recorded deaths
             counts as zero. A country can fall into different income
             groups in different years, so the Countries column counts
             country-group pairs and is NOT a count of distinct
             countries (do not show it as such).
             Results are likely driven by a few extreme events (large
             cyclones, heatwaves), so they reflect rare catastrophes more
             than a steady yearly risk (a hypothesis, not tested here).
   Findings: Low income 8.13, High income 5.14, Upper-middle 2.81,
             Lower-middle 1.79 deaths per million per year.
   --------------------------------------------------------------------- */
WITH dd AS (
    SELECT f.CountryKey, f.YearKey, SUM(f.ReportedDeaths) AS Deaths
    FROM gold.FactCountryDisasterYear AS f
    JOIN gold.DimDisasterType AS t ON t.DisasterTypeKey = f.DisasterTypeKey
    WHERE t.DisasterTypeName IN (N'Floods', N'Storms', N'Droughts',
                                 N'Extreme temperatures', N'Wildfires', N'Landslides')
      AND f.YearKey BETWEEN 1990 AND 2022
    GROUP BY f.CountryKey, f.YearKey
)
SELECT y.IncomeGroup,
       COUNT(DISTINCT y.CountryKey) AS Countries,
       SUM(COALESCE(dd.Deaths, 0))  AS TotalDeaths,
       CAST(SUM(COALESCE(dd.Deaths, 0)) * 1000000.0 / SUM(y.Population)
            AS DECIMAL(10,3)) AS DeathsPerMillionPerYear
FROM gold.FactCountryYear AS y
JOIN gold.DimCountry AS c ON c.CountryKey = y.CountryKey
LEFT JOIN dd ON dd.CountryKey = y.CountryKey AND dd.YearKey = y.YearKey
WHERE c.EntityType = 'Country'
  AND y.YearKey BETWEEN 1990 AND 2022
  AND y.IncomeGroup IS NOT NULL
  AND y.Population IS NOT NULL
GROUP BY y.IncomeGroup
ORDER BY DeathsPerMillionPerYear DESC;



/* ---------------------------------------------------------------------
   Q13 | BUSINESS QUESTIONS 19 and 20: Forest change and land-use CO2
   Purpose : Top 10 countries that lost and top 10 that gained forest
             share between 1990 and 2023, with their average land-use
             change CO2 (1990-2022).
   Notes   : ForestPct is a percentage of land area, so the change is in
             percentage points, not hectares. Countries under 1 million
             people excluded. Land-use CO2 is a modelled estimate, and a
             negative value means net absorption. It is a two-point
             comparison (1990 vs 2023) and does not show the path between.
   Findings: Biggest losses: Nicaragua (-27.4), Paraguay (-25.8),
             Cambodia (-19.3), Indonesia (-17.7, with the highest land-use
             CO2 at about 867 Mt/yr). Biggest gains: Vietnam (+18.6),
             Cuba, Dominican Republic, Spain. Countries gaining forest
             (Italy, Spain, France) show negative land-use CO2.
   --------------------------------------------------------------------- */
WITH a AS (
    SELECT CountryKey, ForestPct FROM gold.FactCountryYear WHERE YearKey = 1990
),
b AS (
    SELECT CountryKey, ForestPct, Population FROM gold.FactCountryYear WHERE YearKey = 2023
),
l AS (
    SELECT CountryKey, AVG(LandUseChangeCO2Mt) AS AvgLUC_Mt
    FROM gold.FactCountryYear
    WHERE YearKey BETWEEN 1990 AND 2022
    GROUP BY CountryKey
),
d AS (
    SELECT c.CountryName,
           CAST(a.ForestPct AS DECIMAL(6,1)) AS Forest_1990,
           CAST(b.ForestPct AS DECIMAL(6,1)) AS Forest_2023,
           CAST(b.ForestPct - a.ForestPct AS DECIMAL(6,1)) AS ChangePts,
           CAST(l.AvgLUC_Mt AS DECIMAL(10,1)) AS AvgLandUseCO2_Mt
    FROM a
    JOIN b ON b.CountryKey = a.CountryKey
    JOIN gold.DimCountry AS c ON c.CountryKey = a.CountryKey
    LEFT JOIN l ON l.CountryKey = a.CountryKey
    WHERE c.EntityType = 'Country'
      AND b.Population >= 1000000
      AND a.ForestPct IS NOT NULL
      AND b.ForestPct IS NOT NULL
)
SELECT * FROM (
    SELECT TOP (10) 'Biggest loss' AS Grp, * FROM d ORDER BY ChangePts ASC
) AS x
UNION ALL
SELECT * FROM (
    SELECT TOP (10) 'Biggest gain' AS Grp, * FROM d ORDER BY ChangePts DESC
) AS y
ORDER BY Grp, ChangePts;