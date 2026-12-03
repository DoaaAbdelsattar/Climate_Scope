/*
Climate Warehouse | 04 Gold

Upsert four facts from the committed Silver batch and reuse the Gold dimension keys.
Execute the entire file in SSMS. Each phase uses its own transaction.
*/

USE [ClimateWarehouse_dw];
GO

IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;
IF SCHEMA_ID(N'gold') IS NULL EXEC(N'CREATE SCHEMA gold AUTHORIZATION dbo');
GO

IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

--------------------------------------------------
-- 1. Create the 5 dimension tables
--------------------------------------------------
IF OBJECT_ID(N'gold.DimCountry', N'U') IS NULL
    CREATE TABLE gold.DimCountry (
        CountryKey INT IDENTITY(1,1) NOT NULL,
        EntityCode VARCHAR(20) NOT NULL,
        ISO3 CHAR(3) NULL,
        CountryName NVARCHAR(160) NOT NULL,
        EntityType VARCHAR(12) NOT NULL,
        Continent NVARCHAR(60) NULL,
        RegionName NVARCHAR(100) NULL,
        SubRegionName NVARCHAR(100) NULL,
        Latitude DECIMAL(9,6) NULL,
        Longitude DECIMAL(9,6) NULL,

        CONSTRAINT PK_DimCountry PRIMARY KEY (CountryKey),
        CONSTRAINT UQ_DimCountry_EntityCode UNIQUE (EntityCode),
        CONSTRAINT CK_DimCountry_EntityType CHECK (
            EntityType IN ('Country', 'Territory', 'Historical', 'Special')
        ),
        CONSTRAINT CK_DimCountry_Coordinates CHECK (
            Latitude BETWEEN -90 AND 90 AND Longitude BETWEEN -180 AND 180
        )
    );

IF OBJECT_ID(N'gold.DimYear', N'U') IS NULL
    CREATE TABLE gold.DimYear (
        YearKey SMALLINT NOT NULL,
        Decade AS (CONVERT(SMALLINT, (YearKey / 10) * 10)) PERSISTED,

        CONSTRAINT PK_DimYear PRIMARY KEY (YearKey),
        CONSTRAINT CK_DimYear_YearKey CHECK (YearKey BETWEEN 1 AND 9999)
    );

IF OBJECT_ID(N'gold.DimSector', N'U') IS NULL
    CREATE TABLE gold.DimSector (
        SectorKey INT IDENTITY(1,1) NOT NULL,
        SectorName NVARCHAR(100) NOT NULL,
        ParentSectorKey INT NULL,
        SectorLevel VARCHAR(12) NOT NULL,

        CONSTRAINT PK_DimSector PRIMARY KEY (SectorKey),
        CONSTRAINT UQ_DimSector_SectorName UNIQUE (SectorName),
        CONSTRAINT FK_DimSector_Parent FOREIGN KEY (ParentSectorKey)
            REFERENCES gold.DimSector (SectorKey),
        CONSTRAINT CK_DimSector_Level CHECK (
            SectorLevel IN ('Total', 'Sector', 'Subsector', 'Memo')
        ),
        CONSTRAINT CK_DimSector_Parent CHECK (
            (SectorLevel = 'Subsector' AND ParentSectorKey IS NOT NULL
                AND ParentSectorKey <> SectorKey)
            OR (SectorLevel <> 'Subsector' AND ParentSectorKey IS NULL)
        )
    );

IF OBJECT_ID(N'gold.DimDisasterType', N'U') IS NULL
    CREATE TABLE gold.DimDisasterType (
        DisasterTypeKey INT IDENTITY(1,1) NOT NULL,
        DisasterTypeName NVARCHAR(80) NOT NULL,
        IsReportedTotal BIT NOT NULL,

        CONSTRAINT PK_DimDisasterType PRIMARY KEY (DisasterTypeKey),
        CONSTRAINT UQ_DimDisasterType_Name UNIQUE (DisasterTypeName)
    );

IF OBJECT_ID(N'gold.DimGlobalSeries', N'U') IS NULL
    CREATE TABLE gold.DimGlobalSeries (
        GlobalSeriesKey INT IDENTITY(1,1) NOT NULL,
        SeriesCode VARCHAR(60) NOT NULL,
        SeriesName NVARCHAR(160) NOT NULL,
        Unit NVARCHAR(40) NOT NULL,
        SourceName NVARCHAR(120) NOT NULL,
        SourceFile NVARCHAR(180) NOT NULL,
        GeographicScope VARCHAR(25) NOT NULL,
        BaselineStartYear SMALLINT NULL,
        BaselineEndYear SMALLINT NULL,

        CONSTRAINT PK_DimGlobalSeries PRIMARY KEY (GlobalSeriesKey),
        CONSTRAINT UQ_DimGlobalSeries_SeriesCode UNIQUE (SeriesCode),
        CONSTRAINT CK_DimGlobalSeries_Scope CHECK (
            GeographicScope IN ('World', 'Arctic')
        ),
        CONSTRAINT CK_DimGlobalSeries_Baseline CHECK (
            (BaselineStartYear IS NULL AND BaselineEndYear IS NULL)
            OR (BaselineStartYear IS NOT NULL AND BaselineEndYear IS NOT NULL
                AND BaselineStartYear BETWEEN 1 AND 9999
                AND BaselineEndYear BETWEEN BaselineStartYear AND 9999)
        )
    );

--------------------------------------------------
-- 2. Create the 4 fact tables
--------------------------------------------------
IF OBJECT_ID(N'gold.FactCountryYear', N'U') IS NULL
    CREATE TABLE gold.FactCountryYear (
        CountryKey INT NOT NULL,
        YearKey SMALLINT NOT NULL,

        -- owid-co2-data.csv
        Population BIGINT NULL,
        GDP2011PPP DECIMAL(20,2) NULL,
        GDP2021PPP DECIMAL(20,2) NULL,
        ElectricityAccessPct DECIMAL(8,4) NULL,
        TerritorialCO2Mt DECIMAL(19,6) NULL,           -- co2
        CO2IncludingLandUseMt DECIMAL(19,6) NULL,     -- co2_including_luc
        LandUseChangeCO2Mt DECIMAL(19,6) NULL,        -- land_use_change_co2
        MethaneMtCO2e DECIMAL(19,6) NULL,              -- methane
        NitrousOxideMtCO2e DECIMAL(19,6) NULL,         -- nitrous_oxide
        TotalGHGMtCO2e DECIMAL(19,6) NULL,             -- total_ghg; reported total
        TotalGHGExclLandUseMtCO2e DECIMAL(19,6) NULL,  -- total_ghg_excluding_lucf
        ConsumptionCO2Mt DECIMAL(19,6) NULL,           -- consumption_co2
        CumulativeCO2Mt DECIMAL(19,6) NULL,            -- cumulative_co2; annual snapshot

        -- owid-energy-data.csv | electricity generation
        ElectricityGenerationTWh DECIMAL(19,6) NULL,  -- electricity_generation
        CoalElectricityTWh DECIMAL(19,6) NULL,        -- coal_electricity
        GasElectricityTWh DECIMAL(19,6) NULL,         -- gas_electricity
        OilElectricityTWh DECIMAL(19,6) NULL,         -- oil_electricity
        NuclearElectricityTWh DECIMAL(19,6) NULL,     -- nuclear_electricity
        HydroElectricityTWh DECIMAL(19,6) NULL,       -- hydro_electricity
        SolarElectricityTWh DECIMAL(19,6) NULL,       -- solar_electricity
        WindElectricityTWh DECIMAL(19,6) NULL,        -- wind_electricity
        BiofuelElectricityTWh DECIMAL(19,6) NULL,     -- biofuel_electricity
        OtherRenewableExclBiofuelTWh DECIMAL(19,6) NULL, -- other_renewable_exc_biofuel_electricity
        RenewablesElectricityTWh DECIMAL(19,6) NULL,  -- renewables_electricity
        LowCarbonElectricityTWh DECIMAL(19,6) NULL,   -- low_carbon_electricity
        FossilElectricityTWh DECIMAL(19,6) NULL,      -- fossil_electricity
        RenewablesElectricityPct DECIMAL(8,4) NULL,  -- renewables_share_elec (0-100)
        LowCarbonElectricityPct DECIMAL(8,4) NULL,   -- low_carbon_share_elec (0-100)
        ElectricityCarbonIntensity DECIMAL(12,4) NULL, -- carbon_intensity_elec in g CO2e/kWh

        -- owid-energy-data.csv | primary energy consumption
        PrimaryEnergyTWh DECIMAL(19,6) NULL,           -- primary_energy_consumption
        CoalPrimaryEnergyTWh DECIMAL(19,6) NULL,       -- coal_consumption
        GasPrimaryEnergyTWh DECIMAL(19,6) NULL,        -- gas_consumption
        OilPrimaryEnergyTWh DECIMAL(19,6) NULL,        -- oil_consumption
        NuclearPrimaryEnergyTWh DECIMAL(19,6) NULL,    -- nuclear_consumption
        HydroPrimaryEnergyTWh DECIMAL(19,6) NULL,      -- hydro_consumption
        SolarPrimaryEnergyTWh DECIMAL(19,6) NULL,      -- solar_consumption
        WindPrimaryEnergyTWh DECIMAL(19,6) NULL,       -- wind_consumption
        RenewablesPrimaryEnergyPct DECIMAL(8,4) NULL, -- renewables_share_energy (0-100)
        LowCarbonPrimaryEnergyPct DECIMAL(8,4) NULL,  -- low_carbon_share_energy (0-100)

        ForestPct DECIMAL(10,7) NULL,             -- Forest_Area.csv | forest_pct
        TemperatureAnomalyC DECIMAL(10,7) NULL,   -- annual-temperature-anomalies.csv | 1991-2020
        IncomeGroup NVARCHAR(40) NULL,            -- world-bank-income-groups.csv | classification year
        NDGainScore DECIMAL(9,6) NULL,            -- ND-GAIN | gain/gain.csv

        CONSTRAINT PK_FactCountryYear PRIMARY KEY (CountryKey, YearKey),
        CONSTRAINT FK_FactCountryYear_Country FOREIGN KEY (CountryKey)
            REFERENCES gold.DimCountry (CountryKey),
        CONSTRAINT FK_FactCountryYear_Year FOREIGN KEY (YearKey)
            REFERENCES gold.DimYear (YearKey),
        CONSTRAINT CK_FactCountryYear_PositiveMeasures CHECK (
            Population >= 0 AND GDP2011PPP >= 0 AND TerritorialCO2Mt >= 0
            AND MethaneMtCO2e >= 0 AND NitrousOxideMtCO2e >= 0
            AND TotalGHGExclLandUseMtCO2e >= 0 AND ConsumptionCO2Mt >= 0
            AND CumulativeCO2Mt >= 0
        ),
        CONSTRAINT CK_FactCountryYear_Pct CHECK (
            RenewablesElectricityPct BETWEEN 0 AND 100
            AND LowCarbonElectricityPct BETWEEN 0 AND 100
            AND RenewablesPrimaryEnergyPct BETWEEN 0 AND 100
            AND LowCarbonPrimaryEnergyPct BETWEEN 0 AND 100
            AND ForestPct BETWEEN 0 AND 100
            AND NDGainScore BETWEEN 0 AND 100
        )
    );

IF OBJECT_ID(N'gold.FactCountrySectorYear', N'U') IS NULL
    CREATE TABLE gold.FactCountrySectorYear (
        CountryKey INT NOT NULL,
        YearKey SMALLINT NOT NULL,
        SectorKey INT NOT NULL,
        EmissionsMtCO2e DECIMAL(19,6) NOT NULL,

        CONSTRAINT PK_FactCountrySectorYear PRIMARY KEY (CountryKey, YearKey, SectorKey),
        CONSTRAINT FK_FactCountrySectorYear_Country FOREIGN KEY (CountryKey)
            REFERENCES gold.DimCountry (CountryKey),
        CONSTRAINT FK_FactCountrySectorYear_Year FOREIGN KEY (YearKey)
            REFERENCES gold.DimYear (YearKey),
        CONSTRAINT FK_FactCountrySectorYear_Sector FOREIGN KEY (SectorKey)
            REFERENCES gold.DimSector (SectorKey)
    );

IF OBJECT_ID(N'gold.FactCountryDisasterYear', N'U') IS NULL
    CREATE TABLE gold.FactCountryDisasterYear (
        CountryKey INT NOT NULL,
        YearKey SMALLINT NOT NULL,
        DisasterTypeKey INT NOT NULL,
        ReportedDeaths BIGINT NOT NULL,

        CONSTRAINT PK_FactCountryDisasterYear PRIMARY KEY (CountryKey, YearKey, DisasterTypeKey),
        CONSTRAINT FK_FactCountryDisasterYear_Country FOREIGN KEY (CountryKey)
            REFERENCES gold.DimCountry (CountryKey),
        CONSTRAINT FK_FactCountryDisasterYear_Year FOREIGN KEY (YearKey)
            REFERENCES gold.DimYear (YearKey),
        CONSTRAINT FK_FactCountryDisasterYear_Type FOREIGN KEY (DisasterTypeKey)
            REFERENCES gold.DimDisasterType (DisasterTypeKey),
        CONSTRAINT CK_FactCountryDisasterYear_Deaths CHECK (ReportedDeaths >= 0)
    );

IF OBJECT_ID(N'gold.FactGlobalAnnual', N'U') IS NULL
    CREATE TABLE gold.FactGlobalAnnual (
        YearKey SMALLINT NOT NULL,
        GlobalSeriesKey INT NOT NULL,
        [Value] DECIMAL(23,8) NOT NULL,
        LowerBound DECIMAL(23,8) NULL,
        UpperBound DECIMAL(23,8) NULL,
        ObservationDays SMALLINT NULL,

        CONSTRAINT PK_FactGlobalAnnual PRIMARY KEY (YearKey, GlobalSeriesKey),
        CONSTRAINT FK_FactGlobalAnnual_Year FOREIGN KEY (YearKey)
            REFERENCES gold.DimYear (YearKey),
        CONSTRAINT FK_FactGlobalAnnual_Series FOREIGN KEY (GlobalSeriesKey)
            REFERENCES gold.DimGlobalSeries (GlobalSeriesKey),
        CONSTRAINT CK_FactGlobalAnnual_Bounds CHECK (
            (LowerBound IS NULL OR LowerBound <= [Value])
            AND (UpperBound IS NULL OR UpperBound >= [Value])
        ),
        CONSTRAINT CK_FactGlobalAnnual_ObservationDays CHECK (
            ObservationDays BETWEEN 1 AND 366
        )
    );

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'gold.DimCountry') AND name = N'UX_DimCountry_ISO3')
    CREATE UNIQUE INDEX UX_DimCountry_ISO3
        ON gold.DimCountry (ISO3) WHERE ISO3 IS NOT NULL;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'gold.DimDisasterType') AND name = N'UX_DimDisasterType_ReportedTotal')
    CREATE UNIQUE INDEX UX_DimDisasterType_ReportedTotal
        ON gold.DimDisasterType (IsReportedTotal) WHERE IsReportedTotal = 1;

-- Add the two project fields if the earlier Gold DDL is already installed.
IF COL_LENGTH(N'gold.FactCountryYear', N'GDP2021PPP') IS NULL
    ALTER TABLE gold.FactCountryYear ADD GDP2021PPP DECIMAL(20,2) NULL;
IF COL_LENGTH(N'gold.FactCountryYear', N'NDGainScore') IS NULL
    ALTER TABLE gold.FactCountryYear ADD NDGainScore DECIMAL(9,6) NULL;
IF COL_LENGTH(N'gold.FactCountryYear', N'ElectricityAccessPct') IS NULL
    ALTER TABLE gold.FactCountryYear ADD ElectricityAccessPct DECIMAL(8,4) NULL;
GO

--------------------------------------------------
-- 3. Pick the current Silver batch
--------------------------------------------------
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

DECLARE @LoadBatchId UNIQUEIDENTIFIER;
DECLARE @UpdatedRows BIGINT, @InsertedRows BIGINT;
DECLARE @DeletedDisasterRows BIGINT = 0;
DECLARE @Changes TABLE (TableName SYSNAME, UpdatedRows BIGINT, InsertedRows BIGINT);

DECLARE @LockResult INT;
IF @@TRANCOUNT <> 0
    THROW 51001, 'Start the load from a session with no open transaction.', 1;

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC @LockResult = sys.sp_getapplock
        @Resource = N'ClimateWarehouse_FullLoad',
        @LockMode = 'Exclusive',
        @LockOwner = 'Transaction',
        @LockTimeout = 10000;
    IF @LockResult < 0
        THROW 51003, 'Could not acquire the warehouse load lock.', 1;

IF OBJECT_ID(N'staging.LoadState', N'U') IS NULL
    THROW 51100, 'Run 01_Staging_Refresh.sql before Gold.', 1;
IF OBJECT_ID(N'silver.LoadState', N'U') IS NULL
    THROW 51100, 'Run 03_Silver_Incremental.sql before Gold.', 1;
SELECT @LoadBatchId = LoadBatchId FROM silver.LoadState WHERE StateId = 1;
IF @LoadBatchId IS NULL OR NOT EXISTS (
    SELECT 1 FROM staging.LoadState WHERE StateId = 1 AND LoadBatchId = @LoadBatchId
)
    THROW 51104, 'Silver is not current for this staging batch. Run Bronze, then Silver.', 1;

IF OBJECT_ID(N'silver.NDGain', N'U') IS NULL
    THROW 51107, 'Run the updated 03_Silver_Incremental.sql before loading Gold.', 1;

DROP TABLE IF EXISTS #GlobalSeries, #Sector;


--------------------------------------------------
-- 4. Prepare incoming fact rows
--------------------------------------------------
DROP TABLE IF EXISTS #IncomingFactCountryYear;
SELECT TOP (0)
    [CountryKey], [YearKey], [Population], [GDP2011PPP], [TerritorialCO2Mt], [CO2IncludingLandUseMt],
    [LandUseChangeCO2Mt], [MethaneMtCO2e], [NitrousOxideMtCO2e], [TotalGHGMtCO2e],
    [TotalGHGExclLandUseMtCO2e], [ConsumptionCO2Mt], [CumulativeCO2Mt], [ElectricityGenerationTWh],
    [CoalElectricityTWh], [GasElectricityTWh], [OilElectricityTWh], [NuclearElectricityTWh],
    [HydroElectricityTWh], [SolarElectricityTWh], [WindElectricityTWh], [BiofuelElectricityTWh],
    [OtherRenewableExclBiofuelTWh], [RenewablesElectricityTWh], [LowCarbonElectricityTWh],
    [FossilElectricityTWh], [RenewablesElectricityPct], [LowCarbonElectricityPct],
    [ElectricityCarbonIntensity], [PrimaryEnergyTWh], [CoalPrimaryEnergyTWh], [GasPrimaryEnergyTWh],
    [OilPrimaryEnergyTWh], [NuclearPrimaryEnergyTWh], [HydroPrimaryEnergyTWh], [SolarPrimaryEnergyTWh],
    [WindPrimaryEnergyTWh], [RenewablesPrimaryEnergyPct], [LowCarbonPrimaryEnergyPct],
    [TemperatureAnomalyC], [ForestPct], [IncomeGroup], [GDP2021PPP], [ElectricityAccessPct], [NDGainScore]
INTO #IncomingFactCountryYear
FROM gold.FactCountryYear;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingFactCountryYear
    ON #IncomingFactCountryYear ([CountryKey], [YearKey]);

DROP TABLE IF EXISTS #IncomingFactCountrySectorYear;
SELECT TOP (0)
    [CountryKey], [YearKey], [SectorKey], [EmissionsMtCO2e]
INTO #IncomingFactCountrySectorYear
FROM gold.FactCountrySectorYear;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingFactCountrySectorYear
    ON #IncomingFactCountrySectorYear ([CountryKey], [YearKey], [SectorKey]);

DROP TABLE IF EXISTS #IncomingFactCountryDisasterYear;
SELECT TOP (0)
    [CountryKey], [YearKey], [DisasterTypeKey], [ReportedDeaths]
INTO #IncomingFactCountryDisasterYear
FROM gold.FactCountryDisasterYear;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingFactCountryDisasterYear
    ON #IncomingFactCountryDisasterYear ([CountryKey], [YearKey], [DisasterTypeKey]);

DROP TABLE IF EXISTS #IncomingFactGlobalAnnual;
SELECT TOP (0)
    [YearKey], [GlobalSeriesKey], [Value], [LowerBound], [UpperBound], [ObservationDays]
INTO #IncomingFactGlobalAnnual
FROM gold.FactGlobalAnnual;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingFactGlobalAnnual
    ON #IncomingFactGlobalAnnual ([YearKey], [GlobalSeriesKey]);

--------------------------------------------------
-- 5. Load dimensions and reuse existing keys
--------------------------------------------------
WITH Years AS (
    SELECT YearKey FROM silver.OwidCO2
    UNION
    SELECT YearKey FROM silver.OwidEnergy
    UNION
    SELECT YearKey FROM silver.Temperature
    UNION
    SELECT YearKey FROM silver.Forest
    UNION
    SELECT YearKey FROM silver.IncomeGroup
    UNION
    SELECT YearKey FROM silver.WdiGdp
    UNION
    SELECT YearKey FROM silver.WdiElectricity
    UNION
    SELECT YearKey FROM silver.NDGain
    UNION
    SELECT YearKey FROM silver.ClimateWatch
    UNION
    SELECT YearKey FROM silver.Disasters
    UNION
    SELECT YearKey FROM silver.SeaLevel
    UNION
    SELECT CONVERT(SMALLINT, YEAR(ObservationDate)) FROM silver.ArcticIce
)
INSERT INTO gold.DimYear (YearKey)
SELECT y.YearKey FROM Years AS y
WHERE NOT EXISTS (SELECT 1 FROM gold.DimYear AS d WHERE d.YearKey = y.YearKey);

UPDATE d SET d.ISO3 = s.ISO3, d.CountryName = s.CountryName, d.EntityType = s.EntityType,
    d.Continent = s.Continent, d.RegionName = s.RegionName, d.SubRegionName = s.SubRegionName
FROM gold.DimCountry AS d
JOIN silver.CountryEntity AS s ON s.EntityCode = d.EntityCode
WHERE EXISTS (
    SELECT
        CONVERT(VARBINARY(MAX), s.[ISO3]), CONVERT(VARBINARY(MAX), s.[CountryName]),
        CONVERT(VARBINARY(MAX), s.[EntityType]), CONVERT(VARBINARY(MAX), s.[Continent]),
        CONVERT(VARBINARY(MAX), s.[RegionName]), CONVERT(VARBINARY(MAX), s.[SubRegionName])
    EXCEPT
    SELECT
        CONVERT(VARBINARY(MAX), d.[ISO3]), CONVERT(VARBINARY(MAX), d.[CountryName]),
        CONVERT(VARBINARY(MAX), d.[EntityType]), CONVERT(VARBINARY(MAX), d.[Continent]),
        CONVERT(VARBINARY(MAX), d.[RegionName]), CONVERT(VARBINARY(MAX), d.[SubRegionName])
);

INSERT INTO gold.DimCountry (EntityCode, ISO3, CountryName, EntityType, Continent, RegionName, SubRegionName)
SELECT s.EntityCode, s.ISO3, s.CountryName, s.EntityType, s.Continent, s.RegionName, s.SubRegionName
FROM silver.CountryEntity AS s
WHERE NOT EXISTS (SELECT 1 FROM gold.DimCountry AS d WHERE d.EntityCode = s.EntityCode);

CREATE TABLE #Sector (
    SectorName NVARCHAR(100) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
    SectorLevel VARCHAR(12) NOT NULL
);
INSERT INTO #Sector VALUES
    (N'Total including LULUCF', N'Total'),
    (N'Total excluding LULUCF', N'Total'),
    (N'Energy', N'Sector'),
    (N'Electricity/Heat', N'Subsector'),
    (N'Transportation', N'Subsector'),
    (N'Agriculture', N'Sector'),
    (N'Manufacturing/Construction', N'Subsector'),
    (N'Fugitive Emissions', N'Subsector'),
    (N'Building', N'Subsector'),
    (N'Industrial Processes', N'Sector'),
    (N'Waste', N'Sector'),
    (N'Bunker Fuels', N'Memo'),
    (N'Land Use, Land-Use Change and Forestry', N'Sector'),
    (N'Other Fuel Combustion', N'Subsector');
IF EXISTS (
    SELECT 1 FROM silver.ClimateWatch AS s
    LEFT JOIN #Sector AS cfg ON cfg.SectorName = s.SectorName
    WHERE cfg.SectorName IS NULL
)
    THROW 51012, 'Climate Watch has an unconfigured sector.', 1;

INSERT INTO gold.DimSector (SectorName, SectorLevel)
SELECT s.SectorName, s.SectorLevel FROM #Sector AS s
WHERE s.SectorLevel <> 'Subsector'
  AND NOT EXISTS (SELECT 1 FROM gold.DimSector AS d WHERE d.SectorName = s.SectorName);

INSERT INTO gold.DimSector (SectorName, SectorLevel, ParentSectorKey)
SELECT s.SectorName, s.SectorLevel, p.SectorKey
FROM #Sector AS s CROSS JOIN gold.DimSector AS p
WHERE s.SectorLevel = 'Subsector' AND p.SectorName = N'Energy'
  AND NOT EXISTS (SELECT 1 FROM gold.DimSector AS d WHERE d.SectorName = s.SectorName);

UPDATE d SET SectorLevel = s.SectorLevel,
    ParentSectorKey = CASE WHEN s.SectorLevel = 'Subsector' THEN p.SectorKey END
FROM gold.DimSector AS d
JOIN #Sector AS s ON s.SectorName = d.SectorName
CROSS JOIN gold.DimSector AS p
WHERE p.SectorName = N'Energy'
  AND EXISTS (
      SELECT s.SectorLevel, CASE WHEN s.SectorLevel = 'Subsector' THEN p.SectorKey END
      EXCEPT
      SELECT d.SectorLevel, d.ParentSectorKey
  );

-- Seed the four project-selected types and reuse their existing surrogate keys.
IF EXISTS (
    SELECT 1 FROM silver.Disasters
    WHERE DisasterTypeName NOT IN (N'Droughts', N'Floods', N'Storms', N'Extreme temperatures')
)
    THROW 51221, 'Silver disaster scope is outdated. Run the updated 03 script.', 1;

INSERT INTO gold.DimDisasterType (DisasterTypeName, IsReportedTotal)
SELECT s.DisasterTypeName, 0
FROM (VALUES (N'Droughts'), (N'Floods'), (N'Storms'), (N'Extreme temperatures')) AS s(DisasterTypeName)
WHERE NOT EXISTS (
    SELECT 1 FROM gold.DimDisasterType AS d WHERE d.DisasterTypeName = s.DisasterTypeName
);
UPDATE gold.DimDisasterType SET IsReportedTotal = 0
WHERE DisasterTypeName IN (N'Droughts', N'Floods', N'Storms', N'Extreme temperatures')
  AND IsReportedTotal <> 0;

CREATE TABLE #GlobalSeries (
    SeriesCode VARCHAR(60) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
    SeriesName NVARCHAR(160) NOT NULL, Unit NVARCHAR(40) NOT NULL,
    SourceName NVARCHAR(120) NOT NULL, SourceFile NVARCHAR(180) NOT NULL,
    Scope VARCHAR(25) NOT NULL, BaselineStartYear SMALLINT NULL, BaselineEndYear SMALLINT NULL
);
INSERT INTO #GlobalSeries VALUES
    (N'WORLD_TERRITORIAL_CO2', N'Global territorial CO₂ excluding land use', N'Mt CO₂', N'OWID', N'owid-co2-data.csv', N'World', NULL, NULL),
    (N'WORLD_METHANE', N'Global methane emissions', N'Mt CO₂e', N'OWID', N'owid-co2-data.csv', N'World', NULL, NULL),
    (N'WORLD_NITROUS_OXIDE', N'Global nitrous oxide emissions', N'Mt CO₂e', N'OWID', N'owid-co2-data.csv', N'World', NULL, NULL),
    (N'WORLD_TOTAL_GHG', N'Global total GHG emissions', N'Mt CO₂e', N'OWID', N'owid-co2-data.csv', N'World', NULL, NULL),
    (N'WORLD_TEMP_ANOMALY', N'Global temperature anomaly', N'°C', N'OWID / Copernicus ERA5', N'annual-temperature-anomalies.csv', N'World', 1991, 2020),
    (N'WORLD_FOREST_AREA', N'Global forest area share', N'% of land area', N'World Bank / FAO', N'Forest_Area.csv', N'World', NULL, NULL),
    (N'WORLD_SEA_LEVEL_NOAA', N'Sea Level — NOAA', N'mm', N'NOAA / EPA source file', N'epa-sea-level.csv', N'World', NULL, NULL),
    (N'WORLD_SEA_LEVEL_CSIRO', N'Sea Level — CSIRO', N'mm', N'CSIRO / EPA source file', N'epa-sea-level.csv', N'World', NULL, NULL),
    (N'ARCTIC_SEPTEMBER_ICE', N'Arctic sea ice extent — September mean', N'million km²', N'NSIDC', N'N_seaice_extent_daily_v4.0.csv', N'Arctic', NULL, NULL);
UPDATE d SET d.SeriesName = s.SeriesName, d.Unit = s.Unit, d.SourceName = s.SourceName,
    d.SourceFile = s.SourceFile, d.GeographicScope = s.Scope,
    d.BaselineStartYear = s.BaselineStartYear, d.BaselineEndYear = s.BaselineEndYear
FROM gold.DimGlobalSeries AS d JOIN #GlobalSeries AS s ON s.SeriesCode = d.SeriesCode
WHERE EXISTS (
    SELECT s.SeriesName, s.Unit, s.SourceName, s.SourceFile, s.Scope, s.BaselineStartYear, s.BaselineEndYear
    EXCEPT
    SELECT d.SeriesName, d.Unit, d.SourceName, d.SourceFile, d.GeographicScope, d.BaselineStartYear, d.BaselineEndYear
);

INSERT INTO gold.DimGlobalSeries
    (SeriesCode, SeriesName, Unit, SourceName, SourceFile, GeographicScope, BaselineStartYear, BaselineEndYear)
SELECT s.SeriesCode, s.SeriesName, s.Unit, s.SourceName, s.SourceFile, s.Scope,
       s.BaselineStartYear, s.BaselineEndYear
FROM #GlobalSeries AS s
WHERE NOT EXISTS (SELECT 1 FROM gold.DimGlobalSeries AS d WHERE d.SeriesCode = s.SeriesCode);

--------------------------------------------------
-- 6. Country indicators: one row per country and year
--------------------------------------------------
WITH CountryYears AS (
    SELECT EntityCode, YearKey FROM silver.OwidCO2
    UNION
    SELECT EntityCode, YearKey FROM silver.OwidEnergy
    UNION
    SELECT EntityCode, YearKey FROM silver.Temperature
    UNION
    SELECT EntityCode, YearKey FROM silver.Forest
    UNION
    SELECT EntityCode, YearKey FROM silver.IncomeGroup
    UNION
    SELECT EntityCode, YearKey FROM silver.WdiGdp
    UNION
    SELECT EntityCode, YearKey FROM silver.WdiElectricity
    UNION
    SELECT EntityCode, YearKey FROM silver.NDGain
)
INSERT INTO #IncomingFactCountryYear (CountryKey, YearKey,
    -- Population and emissions
    Population, GDP2011PPP, TerritorialCO2Mt, CO2IncludingLandUseMt, LandUseChangeCO2Mt, MethaneMtCO2e,
    NitrousOxideMtCO2e, TotalGHGMtCO2e, TotalGHGExclLandUseMtCO2e, ConsumptionCO2Mt, CumulativeCO2Mt,
    -- Electricity generation and mix
    ElectricityGenerationTWh, CoalElectricityTWh, GasElectricityTWh, OilElectricityTWh,
    NuclearElectricityTWh, HydroElectricityTWh, SolarElectricityTWh, WindElectricityTWh,
    BiofuelElectricityTWh, OtherRenewableExclBiofuelTWh, RenewablesElectricityTWh,
    LowCarbonElectricityTWh, FossilElectricityTWh, RenewablesElectricityPct, LowCarbonElectricityPct,
    ElectricityCarbonIntensity,
    -- Primary energy
    PrimaryEnergyTWh, CoalPrimaryEnergyTWh, GasPrimaryEnergyTWh, OilPrimaryEnergyTWh,
    NuclearPrimaryEnergyTWh, HydroPrimaryEnergyTWh, SolarPrimaryEnergyTWh, WindPrimaryEnergyTWh,
    RenewablesPrimaryEnergyPct, LowCarbonPrimaryEnergyPct,
    -- Other country indicators
    TemperatureAnomalyC, ForestPct, IncomeGroup, GDP2021PPP, ElectricityAccessPct, NDGainScore
)
SELECT d.CountryKey, k.YearKey,
    -- Population and emissions
    a.Population, a.GDP2011PPP, a.TerritorialCO2Mt, a.CO2IncludingLandUseMt, a.LandUseChangeCO2Mt,
    a.MethaneMtCO2e, a.NitrousOxideMtCO2e, a.TotalGHGMtCO2e, a.TotalGHGExclLandUseMtCO2e,
    a.ConsumptionCO2Mt, a.CumulativeCO2Mt,
    -- Electricity generation and mix
    e.ElectricityGenerationTWh, e.CoalElectricityTWh, e.GasElectricityTWh, e.OilElectricityTWh,
    e.NuclearElectricityTWh, e.HydroElectricityTWh, e.SolarElectricityTWh, e.WindElectricityTWh,
    e.BiofuelElectricityTWh, e.OtherRenewableExclBiofuelTWh, e.RenewablesElectricityTWh,
    e.LowCarbonElectricityTWh, e.FossilElectricityTWh, e.RenewablesElectricityPct,
    e.LowCarbonElectricityPct, e.ElectricityCarbonIntensity,
    -- Primary energy
    e.PrimaryEnergyTWh, e.CoalPrimaryEnergyTWh, e.GasPrimaryEnergyTWh, e.OilPrimaryEnergyTWh,
    e.NuclearPrimaryEnergyTWh, e.HydroPrimaryEnergyTWh, e.SolarPrimaryEnergyTWh, e.WindPrimaryEnergyTWh,
    e.RenewablesPrimaryEnergyPct, e.LowCarbonPrimaryEnergyPct,
    -- Other country indicators
    t.TemperatureAnomalyC, f.ForestPct, i.IncomeGroup, g.GDP2021PPP, x.ElectricityAccessPct, n.NDGainScore
FROM CountryYears AS k
JOIN gold.DimCountry AS d ON d.EntityCode = k.EntityCode
LEFT JOIN silver.OwidCO2 AS a ON a.EntityCode = k.EntityCode AND a.YearKey = k.YearKey
LEFT JOIN silver.OwidEnergy AS e ON e.EntityCode = k.EntityCode AND e.YearKey = k.YearKey
LEFT JOIN silver.Temperature AS t ON t.EntityCode = k.EntityCode AND t.YearKey = k.YearKey
LEFT JOIN silver.Forest AS f ON f.EntityCode = k.EntityCode AND f.YearKey = k.YearKey
LEFT JOIN silver.IncomeGroup AS i ON i.EntityCode = k.EntityCode AND i.YearKey = k.YearKey
LEFT JOIN silver.WdiGdp AS g ON g.EntityCode = k.EntityCode AND g.YearKey = k.YearKey
LEFT JOIN silver.WdiElectricity AS x ON x.EntityCode = k.EntityCode AND x.YearKey = k.YearKey
LEFT JOIN silver.NDGain AS n ON n.EntityCode = k.EntityCode AND n.YearKey = k.YearKey
WHERE k.EntityCode <> 'WORLD' AND (
    a.Population IS NOT NULL
    OR a.GDP2011PPP IS NOT NULL
    OR a.TerritorialCO2Mt IS NOT NULL
    OR a.CO2IncludingLandUseMt IS NOT NULL
    OR a.LandUseChangeCO2Mt IS NOT NULL
    OR a.MethaneMtCO2e IS NOT NULL
    OR a.NitrousOxideMtCO2e IS NOT NULL
    OR a.TotalGHGMtCO2e IS NOT NULL
    OR a.TotalGHGExclLandUseMtCO2e IS NOT NULL
    OR a.ConsumptionCO2Mt IS NOT NULL
    OR a.CumulativeCO2Mt IS NOT NULL
    OR e.ElectricityGenerationTWh IS NOT NULL
    OR e.CoalElectricityTWh IS NOT NULL
    OR e.GasElectricityTWh IS NOT NULL
    OR e.OilElectricityTWh IS NOT NULL
    OR e.NuclearElectricityTWh IS NOT NULL
    OR e.HydroElectricityTWh IS NOT NULL
    OR e.SolarElectricityTWh IS NOT NULL
    OR e.WindElectricityTWh IS NOT NULL
    OR e.BiofuelElectricityTWh IS NOT NULL
    OR e.OtherRenewableExclBiofuelTWh IS NOT NULL
    OR e.RenewablesElectricityTWh IS NOT NULL
    OR e.LowCarbonElectricityTWh IS NOT NULL
    OR e.FossilElectricityTWh IS NOT NULL
    OR e.RenewablesElectricityPct IS NOT NULL
    OR e.LowCarbonElectricityPct IS NOT NULL
    OR e.ElectricityCarbonIntensity IS NOT NULL
    OR e.PrimaryEnergyTWh IS NOT NULL
    OR e.CoalPrimaryEnergyTWh IS NOT NULL
    OR e.GasPrimaryEnergyTWh IS NOT NULL
    OR e.OilPrimaryEnergyTWh IS NOT NULL
    OR e.NuclearPrimaryEnergyTWh IS NOT NULL
    OR e.HydroPrimaryEnergyTWh IS NOT NULL
    OR e.SolarPrimaryEnergyTWh IS NOT NULL
    OR e.WindPrimaryEnergyTWh IS NOT NULL
    OR e.RenewablesPrimaryEnergyPct IS NOT NULL
    OR e.LowCarbonPrimaryEnergyPct IS NOT NULL
    OR t.TemperatureAnomalyC IS NOT NULL
    OR f.ForestPct IS NOT NULL
    OR i.IncomeGroup IS NOT NULL
    OR g.GDP2021PPP IS NOT NULL
    OR x.ElectricityAccessPct IS NOT NULL
    OR n.NDGainScore IS NOT NULL
);

--------------------------------------------------
-- 7. Sector emissions: one row per country, year and sector
--------------------------------------------------
INSERT INTO #IncomingFactCountrySectorYear (CountryKey, YearKey, SectorKey, EmissionsMtCO2e)
SELECT c.CountryKey, s.YearKey, d.SectorKey, s.EmissionsMtCO2e
FROM silver.ClimateWatch AS s
JOIN gold.DimCountry AS c ON c.EntityCode = s.EntityCode
JOIN gold.DimSector AS d ON d.SectorName = s.SectorName
WHERE s.EntityCode <> 'WORLD';

--------------------------------------------------
-- 8. Disaster deaths: one row per country, year and type
--------------------------------------------------
INSERT INTO #IncomingFactCountryDisasterYear (CountryKey, YearKey, DisasterTypeKey, ReportedDeaths)
SELECT c.CountryKey, s.YearKey, d.DisasterTypeKey, s.ReportedDeaths
FROM silver.Disasters AS s
JOIN gold.DimCountry AS c ON c.EntityCode = s.EntityCode
JOIN gold.DimDisasterType AS d ON d.DisasterTypeName = s.DisasterTypeName
WHERE s.EntityCode <> 'WORLD';

IF (SELECT COUNT_BIG(*) FROM #IncomingFactCountrySectorYear) <>
   (SELECT COUNT_BIG(*) FROM silver.ClimateWatch WHERE EntityCode <> 'WORLD')
    THROW 51013, 'Some Silver sector rows did not reach Gold.', 1;
IF (SELECT COUNT_BIG(*) FROM #IncomingFactCountryDisasterYear) <>
   (SELECT COUNT_BIG(*) FROM silver.Disasters WHERE EntityCode <> 'WORLD')
    THROW 51014, 'Some Silver disaster rows did not reach Gold.', 1;

--------------------------------------------------
-- 9. Global series: one row per year and series
--------------------------------------------------
WITH SeriesValues AS (
    -- Global emissions from the OWID World rows.
    SELECT c.YearKey, v.SeriesCode, v.Emissions AS [Value],
           CAST(NULL AS DECIMAL(23,8)) AS LowerBound,
           CAST(NULL AS DECIMAL(23,8)) AS UpperBound,
           CAST(NULL AS SMALLINT) AS ObservationDays
    FROM silver.OwidCO2 AS c
    CROSS APPLY (VALUES
        (N'WORLD_TERRITORIAL_CO2', c.TerritorialCO2Mt),
        (N'WORLD_METHANE', c.MethaneMtCO2e),
        (N'WORLD_NITROUS_OXIDE', c.NitrousOxideMtCO2e),
        (N'WORLD_TOTAL_GHG', c.TotalGHGMtCO2e)
    ) AS v (SeriesCode, Emissions)
    WHERE c.EntityCode = 'WORLD' AND v.Emissions IS NOT NULL
    UNION ALL
    SELECT YearKey, N'WORLD_TEMP_ANOMALY' AS SeriesCode, TemperatureAnomalyC AS [Value],
           CAST(NULL AS DECIMAL(23,8)) AS LowerBound, CAST(NULL AS DECIMAL(23,8)) AS UpperBound,
           CAST(NULL AS SMALLINT) AS ObservationDays
    FROM silver.Temperature WHERE EntityCode = 'WORLD' AND TemperatureAnomalyC IS NOT NULL
    UNION ALL
    SELECT YearKey, N'WORLD_FOREST_AREA' AS SeriesCode, ForestPct AS [Value],
           CAST(NULL AS DECIMAL(23,8)) AS LowerBound, CAST(NULL AS DECIMAL(23,8)) AS UpperBound,
           CAST(NULL AS SMALLINT) AS ObservationDays
    FROM silver.Forest WHERE EntityCode = 'WORLD' AND ForestPct IS NOT NULL
    UNION ALL
    SELECT YearKey, SeriesCode, ValueMm, LowerBoundMm, UpperBoundMm, NULL FROM silver.SeaLevel
    UNION ALL
    SELECT CONVERT(SMALLINT, YEAR(ObservationDate)), N'ARCTIC_SEPTEMBER_ICE',
           AVG(CAST(ExtentMillionKm2 AS DECIMAL(23,8))), NULL, NULL, CONVERT(SMALLINT, COUNT_BIG(*))
    FROM silver.ArcticIce WHERE MONTH(ObservationDate) = 9 AND ExtentMillionKm2 IS NOT NULL
    GROUP BY YEAR(ObservationDate) HAVING COUNT_BIG(*) = 30
)
INSERT INTO #IncomingFactGlobalAnnual (YearKey, GlobalSeriesKey, [Value], LowerBound, UpperBound, ObservationDays)
SELECT v.YearKey, d.GlobalSeriesKey, v.[Value], v.LowerBound, v.UpperBound, v.ObservationDays
FROM SeriesValues AS v
JOIN gold.DimGlobalSeries AS d ON d.SeriesCode = v.SeriesCode;

IF EXISTS (
    SELECT 1 FROM #GlobalSeries AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM gold.DimGlobalSeries AS d
        JOIN #IncomingFactGlobalAnnual AS f ON f.GlobalSeriesKey = d.GlobalSeriesKey
        WHERE d.SeriesCode = s.SeriesCode
    )
)
    THROW 51015, 'One or more configured global series loaded no observations.', 1;


--------------------------------------------------
-- 10. Upsert the new and changed Gold fact rows
--------------------------------------------------
-- FactCountryYear
UPDATE t
SET
    t.[Population] = s.[Population], t.[GDP2011PPP] = s.[GDP2011PPP], t.[TerritorialCO2Mt] =
    s.[TerritorialCO2Mt], t.[CO2IncludingLandUseMt] = s.[CO2IncludingLandUseMt], t.[LandUseChangeCO2Mt] =
    s.[LandUseChangeCO2Mt], t.[MethaneMtCO2e] = s.[MethaneMtCO2e], t.[NitrousOxideMtCO2e] =
    s.[NitrousOxideMtCO2e], t.[TotalGHGMtCO2e] = s.[TotalGHGMtCO2e], t.[TotalGHGExclLandUseMtCO2e] =
    s.[TotalGHGExclLandUseMtCO2e], t.[ConsumptionCO2Mt] = s.[ConsumptionCO2Mt], t.[CumulativeCO2Mt] =
    s.[CumulativeCO2Mt], t.[ElectricityGenerationTWh] = s.[ElectricityGenerationTWh],
    t.[CoalElectricityTWh] = s.[CoalElectricityTWh], t.[GasElectricityTWh] = s.[GasElectricityTWh],
    t.[OilElectricityTWh] = s.[OilElectricityTWh], t.[NuclearElectricityTWh] = s.[NuclearElectricityTWh],
    t.[HydroElectricityTWh] = s.[HydroElectricityTWh], t.[SolarElectricityTWh] = s.[SolarElectricityTWh],
    t.[WindElectricityTWh] = s.[WindElectricityTWh], t.[BiofuelElectricityTWh] = s.[BiofuelElectricityTWh],
    t.[OtherRenewableExclBiofuelTWh] = s.[OtherRenewableExclBiofuelTWh], t.[RenewablesElectricityTWh] =
    s.[RenewablesElectricityTWh], t.[LowCarbonElectricityTWh] = s.[LowCarbonElectricityTWh],
    t.[FossilElectricityTWh] = s.[FossilElectricityTWh], t.[RenewablesElectricityPct] =
    s.[RenewablesElectricityPct], t.[LowCarbonElectricityPct] = s.[LowCarbonElectricityPct],
    t.[ElectricityCarbonIntensity] = s.[ElectricityCarbonIntensity], t.[PrimaryEnergyTWh] =
    s.[PrimaryEnergyTWh], t.[CoalPrimaryEnergyTWh] = s.[CoalPrimaryEnergyTWh], t.[GasPrimaryEnergyTWh] =
    s.[GasPrimaryEnergyTWh], t.[OilPrimaryEnergyTWh] = s.[OilPrimaryEnergyTWh], t.[NuclearPrimaryEnergyTWh]
    = s.[NuclearPrimaryEnergyTWh], t.[HydroPrimaryEnergyTWh] = s.[HydroPrimaryEnergyTWh],
    t.[SolarPrimaryEnergyTWh] = s.[SolarPrimaryEnergyTWh], t.[WindPrimaryEnergyTWh] =
    s.[WindPrimaryEnergyTWh], t.[RenewablesPrimaryEnergyPct] = s.[RenewablesPrimaryEnergyPct],
    t.[LowCarbonPrimaryEnergyPct] = s.[LowCarbonPrimaryEnergyPct], t.[TemperatureAnomalyC] =
    s.[TemperatureAnomalyC], t.[ForestPct] = s.[ForestPct], t.[IncomeGroup] = s.[IncomeGroup],
    t.[GDP2021PPP] = s.[GDP2021PPP], t.[ElectricityAccessPct] = s.[ElectricityAccessPct], t.[NDGainScore] =
    s.[NDGainScore]
FROM gold.FactCountryYear AS t
JOIN #IncomingFactCountryYear AS s ON t.[CountryKey] = s.[CountryKey] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        s.[Population], s.[GDP2011PPP], s.[TerritorialCO2Mt], s.[CO2IncludingLandUseMt],
        s.[LandUseChangeCO2Mt], s.[MethaneMtCO2e], s.[NitrousOxideMtCO2e], s.[TotalGHGMtCO2e],
        s.[TotalGHGExclLandUseMtCO2e], s.[ConsumptionCO2Mt], s.[CumulativeCO2Mt],
        s.[ElectricityGenerationTWh], s.[CoalElectricityTWh], s.[GasElectricityTWh], s.[OilElectricityTWh],
        s.[NuclearElectricityTWh], s.[HydroElectricityTWh], s.[SolarElectricityTWh],
        s.[WindElectricityTWh], s.[BiofuelElectricityTWh], s.[OtherRenewableExclBiofuelTWh],
        s.[RenewablesElectricityTWh], s.[LowCarbonElectricityTWh], s.[FossilElectricityTWh],
        s.[RenewablesElectricityPct], s.[LowCarbonElectricityPct], s.[ElectricityCarbonIntensity],
        s.[PrimaryEnergyTWh], s.[CoalPrimaryEnergyTWh], s.[GasPrimaryEnergyTWh], s.[OilPrimaryEnergyTWh],
        s.[NuclearPrimaryEnergyTWh], s.[HydroPrimaryEnergyTWh], s.[SolarPrimaryEnergyTWh],
        s.[WindPrimaryEnergyTWh], s.[RenewablesPrimaryEnergyPct], s.[LowCarbonPrimaryEnergyPct],
        s.[TemperatureAnomalyC], s.[ForestPct], CONVERT(VARBINARY(MAX), s.[IncomeGroup]), s.[GDP2021PPP],
        s.[ElectricityAccessPct], s.[NDGainScore]
    EXCEPT
    SELECT
        t.[Population], t.[GDP2011PPP], t.[TerritorialCO2Mt], t.[CO2IncludingLandUseMt],
        t.[LandUseChangeCO2Mt], t.[MethaneMtCO2e], t.[NitrousOxideMtCO2e], t.[TotalGHGMtCO2e],
        t.[TotalGHGExclLandUseMtCO2e], t.[ConsumptionCO2Mt], t.[CumulativeCO2Mt],
        t.[ElectricityGenerationTWh], t.[CoalElectricityTWh], t.[GasElectricityTWh], t.[OilElectricityTWh],
        t.[NuclearElectricityTWh], t.[HydroElectricityTWh], t.[SolarElectricityTWh],
        t.[WindElectricityTWh], t.[BiofuelElectricityTWh], t.[OtherRenewableExclBiofuelTWh],
        t.[RenewablesElectricityTWh], t.[LowCarbonElectricityTWh], t.[FossilElectricityTWh],
        t.[RenewablesElectricityPct], t.[LowCarbonElectricityPct], t.[ElectricityCarbonIntensity],
        t.[PrimaryEnergyTWh], t.[CoalPrimaryEnergyTWh], t.[GasPrimaryEnergyTWh], t.[OilPrimaryEnergyTWh],
        t.[NuclearPrimaryEnergyTWh], t.[HydroPrimaryEnergyTWh], t.[SolarPrimaryEnergyTWh],
        t.[WindPrimaryEnergyTWh], t.[RenewablesPrimaryEnergyPct], t.[LowCarbonPrimaryEnergyPct],
        t.[TemperatureAnomalyC], t.[ForestPct], CONVERT(VARBINARY(MAX), t.[IncomeGroup]), t.[GDP2021PPP],
        t.[ElectricityAccessPct], t.[NDGainScore]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO gold.FactCountryYear (
    [CountryKey], [YearKey], [Population], [GDP2011PPP], [TerritorialCO2Mt], [CO2IncludingLandUseMt],
    [LandUseChangeCO2Mt], [MethaneMtCO2e], [NitrousOxideMtCO2e], [TotalGHGMtCO2e],
    [TotalGHGExclLandUseMtCO2e], [ConsumptionCO2Mt], [CumulativeCO2Mt], [ElectricityGenerationTWh],
    [CoalElectricityTWh], [GasElectricityTWh], [OilElectricityTWh], [NuclearElectricityTWh],
    [HydroElectricityTWh], [SolarElectricityTWh], [WindElectricityTWh], [BiofuelElectricityTWh],
    [OtherRenewableExclBiofuelTWh], [RenewablesElectricityTWh], [LowCarbonElectricityTWh],
    [FossilElectricityTWh], [RenewablesElectricityPct], [LowCarbonElectricityPct],
    [ElectricityCarbonIntensity], [PrimaryEnergyTWh], [CoalPrimaryEnergyTWh], [GasPrimaryEnergyTWh],
    [OilPrimaryEnergyTWh], [NuclearPrimaryEnergyTWh], [HydroPrimaryEnergyTWh], [SolarPrimaryEnergyTWh],
    [WindPrimaryEnergyTWh], [RenewablesPrimaryEnergyPct], [LowCarbonPrimaryEnergyPct],
    [TemperatureAnomalyC], [ForestPct], [IncomeGroup], [GDP2021PPP], [ElectricityAccessPct], [NDGainScore]
)
SELECT
    s.[CountryKey], s.[YearKey], s.[Population], s.[GDP2011PPP], s.[TerritorialCO2Mt],
    s.[CO2IncludingLandUseMt], s.[LandUseChangeCO2Mt], s.[MethaneMtCO2e], s.[NitrousOxideMtCO2e],
    s.[TotalGHGMtCO2e], s.[TotalGHGExclLandUseMtCO2e], s.[ConsumptionCO2Mt], s.[CumulativeCO2Mt],
    s.[ElectricityGenerationTWh], s.[CoalElectricityTWh], s.[GasElectricityTWh], s.[OilElectricityTWh],
    s.[NuclearElectricityTWh], s.[HydroElectricityTWh], s.[SolarElectricityTWh], s.[WindElectricityTWh],
    s.[BiofuelElectricityTWh], s.[OtherRenewableExclBiofuelTWh], s.[RenewablesElectricityTWh],
    s.[LowCarbonElectricityTWh], s.[FossilElectricityTWh], s.[RenewablesElectricityPct],
    s.[LowCarbonElectricityPct], s.[ElectricityCarbonIntensity], s.[PrimaryEnergyTWh],
    s.[CoalPrimaryEnergyTWh], s.[GasPrimaryEnergyTWh], s.[OilPrimaryEnergyTWh],
    s.[NuclearPrimaryEnergyTWh], s.[HydroPrimaryEnergyTWh], s.[SolarPrimaryEnergyTWh],
    s.[WindPrimaryEnergyTWh], s.[RenewablesPrimaryEnergyPct], s.[LowCarbonPrimaryEnergyPct],
    s.[TemperatureAnomalyC], s.[ForestPct], s.[IncomeGroup], s.[GDP2021PPP], s.[ElectricityAccessPct],
    s.[NDGainScore]
FROM #IncomingFactCountryYear AS s
WHERE NOT EXISTS (SELECT 1 FROM gold.FactCountryYear AS t WHERE t.[CountryKey] = s.[CountryKey] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('FactCountryYear', @UpdatedRows, @InsertedRows);

-- FactCountrySectorYear
UPDATE t
SET
    t.[EmissionsMtCO2e] = s.[EmissionsMtCO2e]
FROM gold.FactCountrySectorYear AS t
JOIN #IncomingFactCountrySectorYear AS s ON t.[CountryKey] = s.[CountryKey] AND t.[YearKey] = s.[YearKey] AND t.[SectorKey] = s.[SectorKey]
WHERE EXISTS (
    SELECT
        s.[EmissionsMtCO2e]
    EXCEPT
    SELECT
        t.[EmissionsMtCO2e]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO gold.FactCountrySectorYear (
    [CountryKey], [YearKey], [SectorKey], [EmissionsMtCO2e]
)
SELECT
    s.[CountryKey], s.[YearKey], s.[SectorKey], s.[EmissionsMtCO2e]
FROM #IncomingFactCountrySectorYear AS s
WHERE NOT EXISTS (SELECT 1 FROM gold.FactCountrySectorYear AS t WHERE t.[CountryKey] = s.[CountryKey] AND t.[YearKey] = s.[YearKey] AND t.[SectorKey] = s.[SectorKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('FactCountrySectorYear', @UpdatedRows, @InsertedRows);

-- FactCountryDisasterYear | reconcile current country-year-type observations.
IF NOT EXISTS (SELECT 1 FROM #IncomingFactCountryDisasterYear)
    THROW 51222, 'No incoming country disaster rows. Review Silver before reconciliation.', 1;

DELETE t
FROM gold.FactCountryDisasterYear AS t
WHERE NOT EXISTS (
    SELECT 1 FROM #IncomingFactCountryDisasterYear AS s
    WHERE s.CountryKey = t.CountryKey AND s.YearKey = t.YearKey
      AND s.DisasterTypeKey = t.DisasterTypeKey
);
SET @DeletedDisasterRows = ROWCOUNT_BIG();

-- Remove unreferenced legacy types after their obsolete fact rows are removed.
DELETE d
FROM gold.DimDisasterType AS d
WHERE d.DisasterTypeName NOT IN (N'Droughts', N'Floods', N'Storms', N'Extreme temperatures')
  AND NOT EXISTS (
      SELECT 1 FROM gold.FactCountryDisasterYear AS f WHERE f.DisasterTypeKey = d.DisasterTypeKey
  );

UPDATE t
SET
    t.[ReportedDeaths] = s.[ReportedDeaths]
FROM gold.FactCountryDisasterYear AS t
JOIN #IncomingFactCountryDisasterYear AS s ON t.[CountryKey] = s.[CountryKey] AND t.[YearKey] = s.[YearKey] AND t.[DisasterTypeKey] = s.[DisasterTypeKey]
WHERE EXISTS (
    SELECT
        s.[ReportedDeaths]
    EXCEPT
    SELECT
        t.[ReportedDeaths]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO gold.FactCountryDisasterYear (
    [CountryKey], [YearKey], [DisasterTypeKey], [ReportedDeaths]
)
SELECT
    s.[CountryKey], s.[YearKey], s.[DisasterTypeKey], s.[ReportedDeaths]
FROM #IncomingFactCountryDisasterYear AS s
WHERE NOT EXISTS (SELECT 1 FROM gold.FactCountryDisasterYear AS t WHERE t.[CountryKey] = s.[CountryKey] AND t.[YearKey] = s.[YearKey] AND t.[DisasterTypeKey] = s.[DisasterTypeKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('FactCountryDisasterYear', @UpdatedRows, @InsertedRows);

-- FactGlobalAnnual
UPDATE t
SET
    t.[Value] = s.[Value], t.[LowerBound] = s.[LowerBound], t.[UpperBound] = s.[UpperBound],
    t.[ObservationDays] = s.[ObservationDays]
FROM gold.FactGlobalAnnual AS t
JOIN #IncomingFactGlobalAnnual AS s ON t.[YearKey] = s.[YearKey] AND t.[GlobalSeriesKey] = s.[GlobalSeriesKey]
WHERE EXISTS (
    SELECT
        s.[Value], s.[LowerBound], s.[UpperBound], s.[ObservationDays]
    EXCEPT
    SELECT
        t.[Value], t.[LowerBound], t.[UpperBound], t.[ObservationDays]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO gold.FactGlobalAnnual (
    [YearKey], [GlobalSeriesKey], [Value], [LowerBound], [UpperBound], [ObservationDays]
)
SELECT
    s.[YearKey], s.[GlobalSeriesKey], s.[Value], s.[LowerBound], s.[UpperBound], s.[ObservationDays]
FROM #IncomingFactGlobalAnnual AS s
WHERE NOT EXISTS (SELECT 1 FROM gold.FactGlobalAnnual AS t WHERE t.[YearKey] = s.[YearKey] AND t.[GlobalSeriesKey] = s.[GlobalSeriesKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('FactGlobalAnnual', @UpdatedRows, @InsertedRows);

-- Verify every mapped ND-GAIN observation reached the Gold country-year fact.
IF EXISTS (
    SELECT 1
    FROM silver.NDGain AS n
    LEFT JOIN gold.DimCountry AS c ON c.EntityCode = n.EntityCode
    LEFT JOIN gold.FactCountryYear AS f ON f.CountryKey = c.CountryKey AND f.YearKey = n.YearKey
    WHERE f.NDGainScore IS NULL OR f.NDGainScore <> n.NDGainScore
)
    THROW 51108, 'ND-GAIN Silver and Gold scores do not reconcile.', 1;

DROP TABLE #GlobalSeries, #Sector, #IncomingFactCountryYear, #IncomingFactCountrySectorYear, #IncomingFactCountryDisasterYear, #IncomingFactGlobalAnnual;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    SELECT N'Gold' AS FailedStep, @LoadBatchId AS LoadBatchId,
           ERROR_NUMBER() AS ErrorNumber, ERROR_LINE() AS ErrorLine, ERROR_MESSAGE() AS ErrorMessage;
    THROW;
END CATCH;

--------------------------------------------------
-- 11. Check fact counts and the ranking
--------------------------------------------------
SELECT @LoadBatchId AS LoadBatchId;
SELECT TableName, UpdatedRows, InsertedRows FROM @Changes ORDER BY TableName;

SELECT 'FactCountryYear' AS FactTable, COUNT_BIG(*) AS LoadedRows FROM gold.FactCountryYear
UNION ALL SELECT 'FactCountrySectorYear', COUNT_BIG(*) FROM gold.FactCountrySectorYear
UNION ALL SELECT 'FactCountryDisasterYear', COUNT_BIG(*) FROM gold.FactCountryDisasterYear
UNION ALL SELECT 'FactGlobalAnnual', COUNT_BIG(*) FROM gold.FactGlobalAnnual;

SELECT d.SeriesCode, d.SeriesName, d.Unit, MIN(f.YearKey) AS FirstYear,
       MAX(f.YearKey) AS LastYear, COUNT_BIG(*) AS Observations
FROM gold.DimGlobalSeries AS d
JOIN gold.FactGlobalAnnual AS f ON f.GlobalSeriesKey = d.GlobalSeriesKey
GROUP BY d.SeriesCode, d.SeriesName, d.Unit
ORDER BY d.SeriesCode;

-- Cross-check the two endpoints of the project's 2022 country ranking.
WITH Ranked AS (
    SELECT c.ISO3, c.CountryName, f.TerritorialCO2Mt,
           ROW_NUMBER() OVER (ORDER BY f.TerritorialCO2Mt DESC, c.ISO3) AS HighestRank,
           ROW_NUMBER() OVER (ORDER BY f.TerritorialCO2Mt ASC, c.ISO3) AS LowestRank
    FROM gold.FactCountryYear AS f
    JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
    WHERE f.YearKey = 2022 AND c.EntityType = 'Country'
      AND c.ISO3 IS NOT NULL AND f.TerritorialCO2Mt IS NOT NULL
)
SELECT CASE WHEN HighestRank = 1 THEN 'Highest' ELSE 'Lowest' END AS RankType,
       ISO3, CountryName, TerritorialCO2Mt
FROM Ranked
WHERE HighestRank = 1 OR LowestRank = 1
ORDER BY RankType;

-- Scope reconciliation count for this committed run.
SELECT @DeletedDisasterRows AS DeletedDisasterRows;
