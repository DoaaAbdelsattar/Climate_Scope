/* Additive ML input contract. Execute this entire file after warehouse 04.
   No existing Gold table or warehouse script is altered. SQL Server 2017+.
   Grain: one current country and calendar year; missing metrics remain NULL. */
USE [ClimateWarehouse_dw];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 52000, 'Wrong database. ClimateWarehouse_dw is required.', 1;
IF OBJECT_ID(N'gold.DimCountry', N'U') IS NULL OR OBJECT_ID(N'gold.FactCountryYear', N'U') IS NULL
    THROW 52001, 'Run warehouse files 01-04 first.', 1;
IF COL_LENGTH(N'gold.DimCountry', N'CountryKey') IS NULL
    THROW 52002, 'Missing gold.DimCountry.CountryKey.', 1;
IF COL_LENGTH(N'gold.DimCountry', N'ISO3') IS NULL
    THROW 52002, 'Missing gold.DimCountry.ISO3.', 1;
IF COL_LENGTH(N'gold.DimCountry', N'CountryName') IS NULL
    THROW 52002, 'Missing gold.DimCountry.CountryName.', 1;
IF COL_LENGTH(N'gold.DimCountry', N'EntityType') IS NULL
    THROW 52002, 'Missing gold.DimCountry.EntityType.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'CountryKey') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.CountryKey.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'YearKey') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.YearKey.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'Population') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.Population.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'GDP2021PPP') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.GDP2021PPP.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'TerritorialCO2Mt') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.TerritorialCO2Mt.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'ElectricityGenerationTWh') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.ElectricityGenerationTWh.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'RenewablesElectricityPct') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.RenewablesElectricityPct.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'ElectricityAccessPct') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.ElectricityAccessPct.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'TemperatureAnomalyC') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.TemperatureAnomalyC.', 1;
IF COL_LENGTH(N'gold.FactCountryYear', N'NDGainScore') IS NULL
    THROW 52002, 'Missing gold.FactCountryYear.NDGainScore.', 1;

EXEC sys.sp_executesql N'CREATE OR ALTER VIEW gold.vw_ML_CountryYear
AS
SELECT
    c.[ISO3],
    c.[CountryName],
    f.[YearKey],
    f.[Population],
    f.[GDP2021PPP],
    f.[TerritorialCO2Mt],
    f.[ElectricityGenerationTWh],
    f.[RenewablesElectricityPct],
    f.[ElectricityAccessPct],
    f.[TemperatureAnomalyC],
    f.[NDGainScore]
FROM gold.FactCountryYear AS f
JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
WHERE c.EntityType = ''Country'' AND c.ISO3 IS NOT NULL AND f.YearKey >= 1990;';

IF EXISTS (SELECT ISO3, YearKey FROM gold.vw_ML_CountryYear GROUP BY ISO3, YearKey HAVING COUNT_BIG(*) > 1)
    THROW 52003, 'Duplicate country-year input. Review DimCountry ISO3 mappings.', 1;
SELECT COUNT_BIG(*) AS InputRows, COUNT(DISTINCT ISO3) AS Countries,
       MIN(YearKey) AS FirstYear, MAX(YearKey) AS LastYear
FROM gold.vw_ML_CountryYear;
SELECT TOP (10) * FROM gold.vw_ML_CountryYear ORDER BY ISO3, YearKey;
-- 7,019 / 195 are reference counts, not mandatory counts for future releases.
