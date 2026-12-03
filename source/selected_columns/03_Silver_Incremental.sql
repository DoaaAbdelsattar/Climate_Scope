/*
Climate Warehouse | 03 Silver

Upsert typed data from the current Bronze batch. Review any unmapped country or entity codes in the results.
Execute the entire file in SSMS. Each phase uses its own transaction.
*/

USE [ClimateWarehouse_dw];
GO

IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;
IF SCHEMA_ID(N'silver') IS NULL EXEC(N'CREATE SCHEMA silver AUTHORIZATION dbo');
GO

IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

--------------------------------------------------
-- 1. Create the typed Silver tables
--------------------------------------------------
IF OBJECT_ID(N'silver.CountryEntity', N'U') IS NULL
CREATE TABLE silver.[CountryEntity] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [ISO3] CHAR(3) NULL,
    [CountryName] NVARCHAR(160) NOT NULL,
    [EntityType] VARCHAR(12) NOT NULL,
    [Continent] NVARCHAR(60) NULL,
    [RegionName] NVARCHAR(100) NULL,
    [SubRegionName] NVARCHAR(100) NULL,
    PRIMARY KEY ([EntityCode])
);
IF OBJECT_ID(N'silver.SourceEntityMap', N'U') IS NULL
CREATE TABLE silver.[SourceEntityMap] (
    [SourceFile] VARCHAR(100) NOT NULL,
    [RawCode] NVARCHAR(40) NOT NULL,
    [RawName] NVARCHAR(160) NOT NULL,
    [EntityCode] VARCHAR(20) NULL,
    [SourceRows] BIGINT NOT NULL,
    PRIMARY KEY ([SourceFile], [RawCode], [RawName])
);
IF OBJECT_ID(N'silver.OwidCO2', N'U') IS NULL
CREATE TABLE silver.[OwidCO2] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [Population] BIGINT NULL,
    [GDP2011PPP] DECIMAL(20,2) NULL,
    [TerritorialCO2Mt] DECIMAL(19,6) NULL,
    [CO2IncludingLandUseMt] DECIMAL(19,6) NULL,
    [LandUseChangeCO2Mt] DECIMAL(19,6) NULL,
    [MethaneMtCO2e] DECIMAL(19,6) NULL,
    [NitrousOxideMtCO2e] DECIMAL(19,6) NULL,
    [TotalGHGMtCO2e] DECIMAL(19,6) NULL,
    [TotalGHGExclLandUseMtCO2e] DECIMAL(19,6) NULL,
    [ConsumptionCO2Mt] DECIMAL(19,6) NULL,
    [CumulativeCO2Mt] DECIMAL(19,6) NULL,
    PRIMARY KEY ([EntityCode], [YearKey])
);
IF OBJECT_ID(N'silver.OwidEnergy', N'U') IS NULL
CREATE TABLE silver.[OwidEnergy] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [ElectricityGenerationTWh] DECIMAL(19,6) NULL,
    [CoalElectricityTWh] DECIMAL(19,6) NULL,
    [GasElectricityTWh] DECIMAL(19,6) NULL,
    [OilElectricityTWh] DECIMAL(19,6) NULL,
    [NuclearElectricityTWh] DECIMAL(19,6) NULL,
    [HydroElectricityTWh] DECIMAL(19,6) NULL,
    [SolarElectricityTWh] DECIMAL(19,6) NULL,
    [WindElectricityTWh] DECIMAL(19,6) NULL,
    [BiofuelElectricityTWh] DECIMAL(19,6) NULL,
    [OtherRenewableExclBiofuelTWh] DECIMAL(19,6) NULL,
    [RenewablesElectricityTWh] DECIMAL(19,6) NULL,
    [LowCarbonElectricityTWh] DECIMAL(19,6) NULL,
    [FossilElectricityTWh] DECIMAL(19,6) NULL,
    [RenewablesElectricityPct] DECIMAL(8,4) NULL,
    [LowCarbonElectricityPct] DECIMAL(8,4) NULL,
    [ElectricityCarbonIntensity] DECIMAL(12,4) NULL,
    [PrimaryEnergyTWh] DECIMAL(19,6) NULL,
    [CoalPrimaryEnergyTWh] DECIMAL(19,6) NULL,
    [GasPrimaryEnergyTWh] DECIMAL(19,6) NULL,
    [OilPrimaryEnergyTWh] DECIMAL(19,6) NULL,
    [NuclearPrimaryEnergyTWh] DECIMAL(19,6) NULL,
    [HydroPrimaryEnergyTWh] DECIMAL(19,6) NULL,
    [SolarPrimaryEnergyTWh] DECIMAL(19,6) NULL,
    [WindPrimaryEnergyTWh] DECIMAL(19,6) NULL,
    [RenewablesPrimaryEnergyPct] DECIMAL(8,4) NULL,
    [LowCarbonPrimaryEnergyPct] DECIMAL(8,4) NULL,
    PRIMARY KEY ([EntityCode], [YearKey])
);
IF OBJECT_ID(N'silver.Temperature', N'U') IS NULL
CREATE TABLE silver.[Temperature] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [TemperatureAnomalyC] DECIMAL(10,7) NOT NULL,
    PRIMARY KEY ([EntityCode], [YearKey])
);
IF OBJECT_ID(N'silver.Forest', N'U') IS NULL
CREATE TABLE silver.[Forest] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [ForestPct] DECIMAL(10,7) NOT NULL,
    PRIMARY KEY ([EntityCode], [YearKey])
);
IF OBJECT_ID(N'silver.IncomeGroup', N'U') IS NULL
CREATE TABLE silver.[IncomeGroup] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [IncomeGroup] NVARCHAR(40) NOT NULL,
    PRIMARY KEY ([EntityCode], [YearKey])
);
IF OBJECT_ID(N'silver.WdiGdp', N'U') IS NULL
CREATE TABLE silver.[WdiGdp] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [GDP2021PPP] DECIMAL(20,2) NOT NULL,
    PRIMARY KEY ([EntityCode], [YearKey])
);
IF OBJECT_ID(N'silver.WdiElectricity', N'U') IS NULL
CREATE TABLE silver.[WdiElectricity] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [ElectricityAccessPct] DECIMAL(8,4) NOT NULL,
    PRIMARY KEY ([EntityCode], [YearKey])
);
IF OBJECT_ID(N'silver.ClimateWatch', N'U') IS NULL
CREATE TABLE silver.[ClimateWatch] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [SectorName] NVARCHAR(100) NOT NULL,
    [EmissionsMtCO2e] DECIMAL(19,6) NOT NULL,
    PRIMARY KEY ([EntityCode], [YearKey], [SectorName])
);
IF OBJECT_ID(N'silver.Disasters', N'U') IS NULL
CREATE TABLE silver.[Disasters] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [DisasterTypeName] NVARCHAR(80) NOT NULL,
    [ReportedDeaths] BIGINT NOT NULL CHECK (ReportedDeaths >= 0),
    PRIMARY KEY ([EntityCode], [YearKey], [DisasterTypeName])
);
IF OBJECT_ID(N'silver.SeaLevel', N'U') IS NULL
CREATE TABLE silver.[SeaLevel] (
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1 AND 9999),
    [SeriesCode] VARCHAR(60) NOT NULL,
    [ValueMm] DECIMAL(23,8) NOT NULL,
    [LowerBoundMm] DECIMAL(23,8) NULL,
    [UpperBoundMm] DECIMAL(23,8) NULL,
    PRIMARY KEY ([YearKey], [SeriesCode])
);
IF OBJECT_ID(N'silver.ArcticIce', N'U') IS NULL
CREATE TABLE silver.[ArcticIce] (
    [ObservationDate] DATE NOT NULL,
    [ExtentMillionKm2] DECIMAL(16,6) NULL,
    [MissingMillionKm2] DECIMAL(16,6) NULL,
    PRIMARY KEY ([ObservationDate])
);


IF OBJECT_ID(N'silver.NDGain', N'U') IS NULL
CREATE TABLE silver.[NDGain] (
    [EntityCode] VARCHAR(20) NOT NULL,
    [YearKey] SMALLINT NOT NULL CHECK (YearKey BETWEEN 1995 AND 2024),
    [NDGainScore] DECIMAL(9,6) NOT NULL CHECK (NDGainScore BETWEEN 0 AND 100),
    PRIMARY KEY ([EntityCode], [YearKey])
);

IF OBJECT_ID(N'silver.LoadState', N'U') IS NULL
CREATE TABLE silver.[LoadState] (
    [StateId] TINYINT NOT NULL CHECK (StateId = 1),
    [LoadBatchId] UNIQUEIDENTIFIER NOT NULL,
    PRIMARY KEY ([StateId])
);
GO

--------------------------------------------------
-- 2. Pick the current Bronze batch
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
    THROW 51100, 'Run 01_Staging_Refresh.sql before Silver.', 1;
IF OBJECT_ID(N'bronze.LoadAudit', N'U') IS NULL
    THROW 51100, 'Run 02_Bronze_Incremental.sql before Silver.', 1;
SELECT @LoadBatchId = LoadBatchId FROM staging.LoadState WHERE StateId = 1;
IF @LoadBatchId IS NULL
    THROW 51101, 'No committed staging batch. Run 01_Staging_Refresh.sql first.', 1;
IF (SELECT COUNT_BIG(*) FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId) <> 13
    THROW 51102, 'This staging batch has no complete Bronze snapshot. Run 02_Bronze_Incremental.sql.', 1;


--------------------------------------------------
-- 3. Pick Bronze versions and prepare incoming rows
--------------------------------------------------
-- Read the exact snapshot recorded for each CSV in this Bronze batch.
DECLARE @SnapshotCountryCodes UNIQUEIDENTIFIER;
SELECT @SnapshotCountryCodes = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'country-codes.csv';
DECLARE @SnapshotOwidCO2 UNIQUEIDENTIFIER;
SELECT @SnapshotOwidCO2 = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'owid-co2-data.csv';
DECLARE @SnapshotOwidEnergy UNIQUEIDENTIFIER;
SELECT @SnapshotOwidEnergy = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'owid-energy-data.csv';
DECLARE @SnapshotClimateWatch UNIQUEIDENTIFIER;
SELECT @SnapshotClimateWatch = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'historical_emissions.csv';
DECLARE @SnapshotTemperature UNIQUEIDENTIFIER;
SELECT @SnapshotTemperature = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'annual-temperature-anomalies.csv';
DECLARE @SnapshotForest UNIQUEIDENTIFIER;
SELECT @SnapshotForest = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'Forest_Area.csv';
DECLARE @SnapshotSeaLevel UNIQUEIDENTIFIER;
SELECT @SnapshotSeaLevel = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'epa-sea-level.csv';
DECLARE @SnapshotArcticIce UNIQUEIDENTIFIER;
SELECT @SnapshotArcticIce = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'N_seaice_extent_daily_v4.0.csv';
DECLARE @SnapshotDisasters UNIQUEIDENTIFIER;
SELECT @SnapshotDisasters = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'natural-disasters-deaths.csv';
DECLARE @SnapshotIncomeGroup UNIQUEIDENTIFIER;
SELECT @SnapshotIncomeGroup = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'world-bank-income-groups.csv';
DECLARE @SnapshotWdiGdp UNIQUEIDENTIFIER;
SELECT @SnapshotWdiGdp = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'WorldBank_GDP_PPP_2021.csv';
DECLARE @SnapshotWdiElectricity UNIQUEIDENTIFIER;
SELECT @SnapshotWdiElectricity = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'WorldBank_Electricity_Access.csv';
DECLARE @SnapshotNDGain UNIQUEIDENTIFIER;
SELECT @SnapshotNDGain = COALESCE(SnapshotBatchId, LoadBatchId)
FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId AND SourceFile = 'ndgain_score.csv';
IF @SnapshotCountryCodes IS NULL
   OR @SnapshotOwidCO2 IS NULL
   OR @SnapshotOwidEnergy IS NULL
   OR @SnapshotClimateWatch IS NULL
   OR @SnapshotTemperature IS NULL
   OR @SnapshotForest IS NULL
   OR @SnapshotSeaLevel IS NULL
   OR @SnapshotArcticIce IS NULL
   OR @SnapshotDisasters IS NULL
   OR @SnapshotIncomeGroup IS NULL
   OR @SnapshotWdiGdp IS NULL
   OR @SnapshotWdiElectricity IS NULL
   OR @SnapshotNDGain IS NULL
    THROW 51106, 'The Bronze audit is missing a required source.', 1;

DROP TABLE IF EXISTS #EntityAlias;
DROP TABLE IF EXISTS #IncomingCountryEntity;
SELECT TOP (0)
    [EntityCode], [ISO3], [CountryName], [EntityType], [Continent], [RegionName], [SubRegionName]
INTO #IncomingCountryEntity
FROM silver.CountryEntity;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingCountryEntity
    ON #IncomingCountryEntity ([EntityCode]);
DROP TABLE IF EXISTS #IncomingSourceEntityMap;
SELECT TOP (0)
    [SourceFile], [RawCode], [RawName], [EntityCode], [SourceRows]
INTO #IncomingSourceEntityMap
FROM silver.SourceEntityMap;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingSourceEntityMap
    ON #IncomingSourceEntityMap ([SourceFile], [RawCode], [RawName]);
DROP TABLE IF EXISTS #IncomingOwidCO2;
SELECT TOP (0)
    [EntityCode], [YearKey], [Population], [GDP2011PPP], [TerritorialCO2Mt], [CO2IncludingLandUseMt],
    [LandUseChangeCO2Mt], [MethaneMtCO2e], [NitrousOxideMtCO2e], [TotalGHGMtCO2e],
    [TotalGHGExclLandUseMtCO2e], [ConsumptionCO2Mt], [CumulativeCO2Mt]
INTO #IncomingOwidCO2
FROM silver.OwidCO2;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingOwidCO2
    ON #IncomingOwidCO2 ([EntityCode], [YearKey]);
DROP TABLE IF EXISTS #IncomingOwidEnergy;
SELECT TOP (0)
    [EntityCode], [YearKey], [ElectricityGenerationTWh], [CoalElectricityTWh], [GasElectricityTWh],
    [OilElectricityTWh], [NuclearElectricityTWh], [HydroElectricityTWh], [SolarElectricityTWh],
    [WindElectricityTWh], [BiofuelElectricityTWh], [OtherRenewableExclBiofuelTWh],
    [RenewablesElectricityTWh], [LowCarbonElectricityTWh], [FossilElectricityTWh],
    [RenewablesElectricityPct], [LowCarbonElectricityPct], [ElectricityCarbonIntensity],
    [PrimaryEnergyTWh], [CoalPrimaryEnergyTWh], [GasPrimaryEnergyTWh], [OilPrimaryEnergyTWh],
    [NuclearPrimaryEnergyTWh], [HydroPrimaryEnergyTWh], [SolarPrimaryEnergyTWh], [WindPrimaryEnergyTWh],
    [RenewablesPrimaryEnergyPct], [LowCarbonPrimaryEnergyPct]
INTO #IncomingOwidEnergy
FROM silver.OwidEnergy;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingOwidEnergy
    ON #IncomingOwidEnergy ([EntityCode], [YearKey]);
DROP TABLE IF EXISTS #IncomingTemperature;
SELECT TOP (0)
    [EntityCode], [YearKey], [TemperatureAnomalyC]
INTO #IncomingTemperature
FROM silver.Temperature;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingTemperature
    ON #IncomingTemperature ([EntityCode], [YearKey]);
DROP TABLE IF EXISTS #IncomingForest;
SELECT TOP (0)
    [EntityCode], [YearKey], [ForestPct]
INTO #IncomingForest
FROM silver.Forest;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingForest
    ON #IncomingForest ([EntityCode], [YearKey]);
DROP TABLE IF EXISTS #IncomingIncomeGroup;
SELECT TOP (0)
    [EntityCode], [YearKey], [IncomeGroup]
INTO #IncomingIncomeGroup
FROM silver.IncomeGroup;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingIncomeGroup
    ON #IncomingIncomeGroup ([EntityCode], [YearKey]);
DROP TABLE IF EXISTS #IncomingWdiGdp;
SELECT TOP (0)
    [EntityCode], [YearKey], [GDP2021PPP]
INTO #IncomingWdiGdp
FROM silver.WdiGdp;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingWdiGdp
    ON #IncomingWdiGdp ([EntityCode], [YearKey]);
DROP TABLE IF EXISTS #IncomingNDGain;
SELECT TOP (0)
    [EntityCode], [YearKey], [NDGainScore]
INTO #IncomingNDGain
FROM silver.NDGain;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingNDGain
    ON #IncomingNDGain ([EntityCode], [YearKey]);

DROP TABLE IF EXISTS #IncomingWdiElectricity;
SELECT TOP (0)
    [EntityCode], [YearKey], [ElectricityAccessPct]
INTO #IncomingWdiElectricity
FROM silver.WdiElectricity;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingWdiElectricity
    ON #IncomingWdiElectricity ([EntityCode], [YearKey]);
DROP TABLE IF EXISTS #IncomingClimateWatch;
SELECT TOP (0)
    [EntityCode], [YearKey], [SectorName], [EmissionsMtCO2e]
INTO #IncomingClimateWatch
FROM silver.ClimateWatch;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingClimateWatch
    ON #IncomingClimateWatch ([EntityCode], [YearKey], [SectorName]);
DROP TABLE IF EXISTS #IncomingDisasters;
SELECT TOP (0)
    [EntityCode], [YearKey], [DisasterTypeName], [ReportedDeaths]
INTO #IncomingDisasters
FROM silver.Disasters;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingDisasters
    ON #IncomingDisasters ([EntityCode], [YearKey], [DisasterTypeName]);
DROP TABLE IF EXISTS #IncomingSeaLevel;
SELECT TOP (0)
    [YearKey], [SeriesCode], [ValueMm], [LowerBoundMm], [UpperBoundMm]
INTO #IncomingSeaLevel
FROM silver.SeaLevel;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingSeaLevel
    ON #IncomingSeaLevel ([YearKey], [SeriesCode]);
DROP TABLE IF EXISTS #IncomingArcticIce;
SELECT TOP (0)
    [ObservationDate], [ExtentMillionKm2], [MissingMillionKm2]
INTO #IncomingArcticIce
FROM silver.ArcticIce;
CREATE UNIQUE CLUSTERED INDEX IX_IncomingArcticIce
    ON #IncomingArcticIce ([ObservationDate]);

--------------------------------------------------
-- 4. Map ISO3, historical entities and World
--------------------------------------------------
INSERT INTO #IncomingCountryEntity (EntityCode, ISO3, CountryName, EntityType, Continent, RegionName, SubRegionName)
SELECT UPPER(NULLIF(TRIM(b.[ISO3166-1-Alpha-3]), N'')), UPPER(NULLIF(TRIM(b.[ISO3166-1-Alpha-3]), N'')),
       COALESCE(NULLIF(TRIM(b.[CLDR display name]), N''), NULLIF(TRIM(b.[official_name_en]), N''), NULLIF(TRIM(b.[ISO3166-1-Alpha-3]), N'')),
       CASE WHEN NULLIF(TRIM(b.[is_independent]), N'') = N'Yes' THEN 'Country'
            WHEN NULLIF(TRIM(b.[is_independent]), N'') IN (N'In contention', N'International')
                OR NULLIF(TRIM(b.[is_independent]), N'') IS NULL THEN 'Special'
            ELSE 'Territory' END,
       NULLIF(TRIM(b.[Continent]), N''), NULLIF(TRIM(b.[Region Name]), N''), NULLIF(TRIM(b.[Sub-region Name]), N'')
FROM bronze.CountryCodes AS b
WHERE b.LoadBatchId = @SnapshotCountryCodes;

INSERT INTO #IncomingCountryEntity (EntityCode, CountryName, EntityType)
SELECT v.EntityCode, v.CountryName, v.EntityType
FROM (VALUES
    (N'OWID_KOS', N'Kosovo', N'Special'),
    (N'OWID_CIS', N'Channel Islands', N'Special'),
    (N'ANT', N'Netherlands Antilles', N'Historical'),
    (N'OWID_CZS', N'Czechoslovakia', N'Historical'),
    (N'OWID_GDR', N'East Germany', N'Historical'),
    (N'OWID_GFR', N'West Germany', N'Historical'),
    (N'OWID_SRM', N'Serbia and Montenegro', N'Historical'),
    (N'OWID_USS', N'USSR', N'Historical'),
    (N'OWID_YAR', N'Yemen Arab Republic', N'Historical'),
    (N'OWID_YPR', N'Yemen People''s Republic', N'Historical'),
    (N'OWID_YGS', N'Yugoslavia', N'Historical')
) AS v (EntityCode, CountryName, EntityType)
WHERE NOT EXISTS (SELECT 1 FROM #IncomingCountryEntity AS c WHERE c.EntityCode = v.EntityCode);

CREATE TABLE #EntityAlias (
    AliasType VARCHAR(4) NOT NULL,
    AliasValue NVARCHAR(160) COLLATE DATABASE_DEFAULT NOT NULL,
    EntityCode VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL,
    PRIMARY KEY (AliasType, AliasValue)
);

INSERT INTO #EntityAlias SELECT 'Code', EntityCode, EntityCode FROM #IncomingCountryEntity;
INSERT INTO #EntityAlias VALUES
    ('Code', N'WORLD', 'WORLD'),
    ('Code', N'WLD', 'WORLD'),
    ('Code', N'OWID_WRL', 'WORLD'),
    ('Name', N'World', 'WORLD'),
    ('Code', N'XKX', N'OWID_KOS'), ('Code', N'CHI', N'OWID_CIS'),
    ('Name', N'Kosovo', N'OWID_KOS'),
    ('Name', N'Channel Islands', N'OWID_CIS'),
    ('Name', N'Netherlands Antilles', N'ANT'),
    ('Name', N'Czechoslovakia', N'OWID_CZS'),
    ('Name', N'East Germany', N'OWID_GDR'),
    ('Name', N'West Germany', N'OWID_GFR'),
    ('Name', N'Serbia and Montenegro', N'OWID_SRM'),
    ('Name', N'USSR', N'OWID_USS'),
    ('Name', N'Yemen Arab Republic', N'OWID_YAR'),
    ('Name', N'Yemen People''s Republic', N'OWID_YPR'),
    ('Name', N'Yugoslavia', N'OWID_YGS');

WITH RawEntities AS (
    SELECT N'owid-co2-data.csv' AS SourceFile, UPPER(TRIM(COALESCE([iso_code], N''))) AS RawCode, TRIM(COALESCE([country], N'')) AS RawName
    FROM bronze.OwidCO2 WHERE LoadBatchId = @SnapshotOwidCO2
    UNION ALL
    SELECT N'owid-energy-data.csv' AS SourceFile, UPPER(TRIM(COALESCE([iso_code], N''))) AS RawCode, TRIM(COALESCE([country], N'')) AS RawName
    FROM bronze.OwidEnergy WHERE LoadBatchId = @SnapshotOwidEnergy
    UNION ALL
    SELECT N'historical_emissions.csv' AS SourceFile, UPPER(TRIM(COALESCE([ISO], N''))) AS RawCode, TRIM(COALESCE([Country], N'')) AS RawName
    FROM bronze.ClimateWatch WHERE LoadBatchId = @SnapshotClimateWatch
    UNION ALL
    SELECT N'annual-temperature-anomalies.csv' AS SourceFile, UPPER(TRIM(COALESCE([Code], N''))) AS RawCode, TRIM(COALESCE([Entity], N'')) AS RawName
    FROM bronze.Temperature WHERE LoadBatchId = @SnapshotTemperature
    UNION ALL
    SELECT N'Forest_Area.csv' AS SourceFile, UPPER(TRIM(COALESCE([iso3], N''))) AS RawCode, TRIM(COALESCE([country], N'')) AS RawName
    FROM bronze.Forest WHERE LoadBatchId = @SnapshotForest
    UNION ALL
    SELECT N'natural-disasters-deaths.csv' AS SourceFile, UPPER(TRIM(COALESCE([Code], N''))) AS RawCode, TRIM(COALESCE([Entity], N'')) AS RawName
    FROM bronze.Disasters WHERE LoadBatchId = @SnapshotDisasters
    UNION ALL
    SELECT N'world-bank-income-groups.csv' AS SourceFile, UPPER(TRIM(COALESCE([Code], N''))) AS RawCode, TRIM(COALESCE([Entity], N'')) AS RawName
    FROM bronze.IncomeGroup WHERE LoadBatchId = @SnapshotIncomeGroup
    UNION ALL
    SELECT N'WorldBank_GDP_PPP_2021.csv' AS SourceFile, UPPER(TRIM(COALESCE([Country Code], N''))) AS RawCode, TRIM(COALESCE([Country Name], N'')) AS RawName
    FROM bronze.WdiGdp WHERE LoadBatchId = @SnapshotWdiGdp
    UNION ALL
    SELECT N'WorldBank_Electricity_Access.csv' AS SourceFile, UPPER(TRIM(COALESCE([Country Code], N''))) AS RawCode, TRIM(COALESCE([Country Name], N'')) AS RawName
    FROM bronze.WdiElectricity WHERE LoadBatchId = @SnapshotWdiElectricity
    UNION ALL
    SELECT N'ndgain_score.csv', UPPER(TRIM(COALESCE([ISO3], N''))), TRIM(COALESCE([Name], N''))
    FROM bronze.NDGain WHERE LoadBatchId = @SnapshotNDGain
)
INSERT INTO #IncomingSourceEntityMap (SourceFile, RawCode, RawName, EntityCode, SourceRows)
SELECT r.SourceFile, r.RawCode, r.RawName, COALESCE(code.EntityCode, name.EntityCode), COUNT_BIG(*)
FROM RawEntities AS r
LEFT JOIN #EntityAlias AS code ON code.AliasType = 'Code' AND code.AliasValue = r.RawCode
LEFT JOIN #EntityAlias AS name ON name.AliasType = 'Name' AND name.AliasValue = r.RawName
GROUP BY r.SourceFile, r.RawCode, r.RawName, COALESCE(code.EntityCode, name.EntityCode);

--------------------------------------------------
-- 5. Check the emissions source and units
--------------------------------------------------
IF EXISTS (
    SELECT 1 FROM bronze.ClimateWatch
    WHERE LoadBatchId = @SnapshotClimateWatch
      AND (COALESCE(TRIM([Data source]), N'') <> N'Climate Watch'
           OR COALESCE(TRIM(Gas), N'') <> N'All GHG'
           OR COALESCE(TRIM(Unit), N'') <> N'MtCO₂e')
)
    THROW 51010, 'Unexpected Climate Watch source, gas or units.', 1;


--------------------------------------------------
-- 6. Type the country indicators
--------------------------------------------------
INSERT INTO #IncomingOwidCO2 (EntityCode, YearKey, [Population], [GDP2011PPP], [TerritorialCO2Mt], [CO2IncludingLandUseMt], [LandUseChangeCO2Mt], [MethaneMtCO2e], [NitrousOxideMtCO2e], [TotalGHGMtCO2e], [TotalGHGExclLandUseMtCO2e], [ConsumptionCO2Mt], [CumulativeCO2Mt])
SELECT m.EntityCode, CONVERT(SMALLINT, NULLIF(TRIM(b.[year]), N'')),
       CONVERT(BIGINT, NULLIF(TRIM(b.[population]), N'')),
       CONVERT(DECIMAL(20,2), NULLIF(TRIM(b.[gdp]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[co2]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[co2_including_luc]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[land_use_change_co2]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[methane]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[nitrous_oxide]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[total_ghg]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[total_ghg_excluding_lucf]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[consumption_co2]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[cumulative_co2]), N''))
FROM bronze.OwidCO2 AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'owid-co2-data.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[iso_code], N'')))
    AND m.RawName = TRIM(COALESCE(b.[country], N''))
WHERE b.LoadBatchId = @SnapshotOwidCO2 AND m.EntityCode IS NOT NULL;

INSERT INTO #IncomingOwidEnergy (EntityCode, YearKey, [ElectricityGenerationTWh], [CoalElectricityTWh], [GasElectricityTWh], [OilElectricityTWh], [NuclearElectricityTWh], [HydroElectricityTWh], [SolarElectricityTWh], [WindElectricityTWh], [BiofuelElectricityTWh], [OtherRenewableExclBiofuelTWh], [RenewablesElectricityTWh], [LowCarbonElectricityTWh], [FossilElectricityTWh], [RenewablesElectricityPct], [LowCarbonElectricityPct], [ElectricityCarbonIntensity], [PrimaryEnergyTWh], [CoalPrimaryEnergyTWh], [GasPrimaryEnergyTWh], [OilPrimaryEnergyTWh], [NuclearPrimaryEnergyTWh], [HydroPrimaryEnergyTWh], [SolarPrimaryEnergyTWh], [WindPrimaryEnergyTWh], [RenewablesPrimaryEnergyPct], [LowCarbonPrimaryEnergyPct])
SELECT m.EntityCode, CONVERT(SMALLINT, NULLIF(TRIM(b.[year]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[electricity_generation]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[coal_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[gas_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[oil_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[nuclear_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[hydro_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[solar_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[wind_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[biofuel_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[other_renewable_exc_biofuel_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[renewables_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[low_carbon_electricity]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[fossil_electricity]), N'')),
       CONVERT(DECIMAL(8,4), NULLIF(TRIM(b.[renewables_share_elec]), N'')),
       CONVERT(DECIMAL(8,4), NULLIF(TRIM(b.[low_carbon_share_elec]), N'')),
       CONVERT(DECIMAL(12,4), NULLIF(TRIM(b.[carbon_intensity_elec]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[primary_energy_consumption]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[coal_consumption]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[gas_consumption]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[oil_consumption]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[nuclear_consumption]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[hydro_consumption]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[solar_consumption]), N'')),
       CONVERT(DECIMAL(19,6), NULLIF(TRIM(b.[wind_consumption]), N'')),
       CONVERT(DECIMAL(8,4), NULLIF(TRIM(b.[renewables_share_energy]), N'')),
       CONVERT(DECIMAL(8,4), NULLIF(TRIM(b.[low_carbon_share_energy]), N''))
FROM bronze.OwidEnergy AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'owid-energy-data.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[iso_code], N'')))
    AND m.RawName = TRIM(COALESCE(b.[country], N''))
WHERE b.LoadBatchId = @SnapshotOwidEnergy AND m.EntityCode IS NOT NULL;

INSERT INTO #IncomingTemperature (EntityCode, YearKey, TemperatureAnomalyC)
SELECT m.EntityCode, CONVERT(SMALLINT, NULLIF(TRIM(b.[Year]), N'')), CONVERT(DECIMAL(10,7), NULLIF(TRIM(b.[Temperature anomaly]), N''))
FROM bronze.Temperature AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'annual-temperature-anomalies.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[Code], N'')))
    AND m.RawName = TRIM(COALESCE(b.[Entity], N''))
WHERE b.LoadBatchId = @SnapshotTemperature AND m.EntityCode IS NOT NULL
    AND NULLIF(TRIM(b.[Temperature anomaly]), N'') IS NOT NULL;

INSERT INTO #IncomingForest (EntityCode, YearKey, ForestPct)
SELECT m.EntityCode, CONVERT(SMALLINT, NULLIF(TRIM(b.[year]), N'')), CONVERT(DECIMAL(10,7), NULLIF(TRIM(b.[forest_pct]), N''))
FROM bronze.Forest AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'Forest_Area.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[iso3], N'')))
    AND m.RawName = TRIM(COALESCE(b.[country], N''))
WHERE b.LoadBatchId = @SnapshotForest AND m.EntityCode IS NOT NULL
    AND NULLIF(TRIM(b.[forest_pct]), N'') IS NOT NULL;

INSERT INTO #IncomingIncomeGroup (EntityCode, YearKey, IncomeGroup)
SELECT m.EntityCode, CONVERT(SMALLINT, NULLIF(TRIM(b.[Year]), N'')), CONVERT(NVARCHAR(40), NULLIF(TRIM(b.[World Bank's income classification]), N''))
FROM bronze.IncomeGroup AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'world-bank-income-groups.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[Code], N'')))
    AND m.RawName = TRIM(COALESCE(b.[Entity], N''))
WHERE b.LoadBatchId = @SnapshotIncomeGroup AND m.EntityCode IS NOT NULL
    AND NULLIF(TRIM(b.[World Bank's income classification]), N'') IS NOT NULL;

--------------------------------------------------
-- 7. Reshape World Bank years into rows
--------------------------------------------------
IF EXISTS (SELECT 1 FROM bronze.WdiGdp WHERE LoadBatchId = @SnapshotWdiGdp
           AND COALESCE(TRIM([Indicator Code]), N'') <> N'NY.GDP.MKTP.PP.KD')
    THROW 51011, 'WdiGdp: unexpected indicator code.', 1;

INSERT INTO #IncomingWdiGdp (EntityCode, YearKey, GDP2021PPP)
SELECT m.EntityCode, CONVERT(SMALLINT, v.YearKey), CONVERT(DECIMAL(20,2), NULLIF(v.RawValue, N'N/A'))
FROM bronze.WdiGdp AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'WorldBank_GDP_PPP_2021.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[Country Code], N'')))
    AND m.RawName = TRIM(COALESCE(b.[Country Name], N''))
CROSS APPLY (VALUES
    (1990, b.[1990]), (1991, b.[1991]), (1992, b.[1992]), (1993, b.[1993]), (1994, b.[1994]),
    (1995, b.[1995]), (1996, b.[1996]), (1997, b.[1997]), (1998, b.[1998]), (1999, b.[1999]),
    (2000, b.[2000]), (2001, b.[2001]), (2002, b.[2002]), (2003, b.[2003]), (2004, b.[2004]),
    (2005, b.[2005]), (2006, b.[2006]), (2007, b.[2007]), (2008, b.[2008]), (2009, b.[2009]),
    (2010, b.[2010]), (2011, b.[2011]), (2012, b.[2012]), (2013, b.[2013]), (2014, b.[2014]),
    (2015, b.[2015]), (2016, b.[2016]), (2017, b.[2017]), (2018, b.[2018]), (2019, b.[2019]),
    (2020, b.[2020]), (2021, b.[2021]), (2022, b.[2022]), (2023, b.[2023]), (2024, b.[2024]),
    (2025, b.[2025])
) AS y (YearKey, RawValue)
CROSS APPLY (
    SELECT y.YearKey, NULLIF(TRIM(y.RawValue), N'') AS RawValue
) AS v
WHERE b.LoadBatchId = @SnapshotWdiGdp AND m.EntityCode IS NOT NULL
    AND v.RawValue IS NOT NULL;

IF EXISTS (SELECT 1 FROM bronze.WdiElectricity WHERE LoadBatchId = @SnapshotWdiElectricity
           AND COALESCE(TRIM([Indicator Code]), N'') <> N'EG.ELC.ACCS.ZS')
    THROW 51011, 'WdiElectricity: unexpected indicator code.', 1;

INSERT INTO #IncomingWdiElectricity (EntityCode, YearKey, ElectricityAccessPct)
SELECT m.EntityCode, CONVERT(SMALLINT, v.YearKey), CONVERT(DECIMAL(8,4), NULLIF(v.RawValue, N'N/A'))
FROM bronze.WdiElectricity AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'WorldBank_Electricity_Access.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[Country Code], N'')))
    AND m.RawName = TRIM(COALESCE(b.[Country Name], N''))
CROSS APPLY (VALUES
    (1990, b.[1990]), (1991, b.[1991]), (1992, b.[1992]), (1993, b.[1993]), (1994, b.[1994]),
    (1995, b.[1995]), (1996, b.[1996]), (1997, b.[1997]), (1998, b.[1998]), (1999, b.[1999]),
    (2000, b.[2000]), (2001, b.[2001]), (2002, b.[2002]), (2003, b.[2003]), (2004, b.[2004]),
    (2005, b.[2005]), (2006, b.[2006]), (2007, b.[2007]), (2008, b.[2008]), (2009, b.[2009]),
    (2010, b.[2010]), (2011, b.[2011]), (2012, b.[2012]), (2013, b.[2013]), (2014, b.[2014]),
    (2015, b.[2015]), (2016, b.[2016]), (2017, b.[2017]), (2018, b.[2018]), (2019, b.[2019]),
    (2020, b.[2020]), (2021, b.[2021]), (2022, b.[2022]), (2023, b.[2023]), (2024, b.[2024])
) AS y (YearKey, RawValue)
CROSS APPLY (
    SELECT y.YearKey, NULLIF(TRIM(y.RawValue), N'') AS RawValue
) AS v
WHERE b.LoadBatchId = @SnapshotWdiElectricity AND m.EntityCode IS NOT NULL
    AND v.RawValue IS NOT NULL;

--------------------------------------------------
-- 8. Reshape sector emissions and disaster types
--------------------------------------------------
INSERT INTO #IncomingClimateWatch (EntityCode, YearKey, SectorName, EmissionsMtCO2e)
SELECT m.EntityCode, CONVERT(SMALLINT, v.YearKey), NULLIF(TRIM(b.[Sector]), N''), CONVERT(DECIMAL(19,6), NULLIF(v.RawValue, N'N/A'))
FROM bronze.ClimateWatch AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'historical_emissions.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[ISO], N'')))
    AND m.RawName = TRIM(COALESCE(b.[Country], N''))
CROSS APPLY (VALUES
    (2023, b.[2023]), (2022, b.[2022]), (2021, b.[2021]), (2020, b.[2020]), (2019, b.[2019]),
    (2018, b.[2018]), (2017, b.[2017]), (2016, b.[2016]), (2015, b.[2015]), (2014, b.[2014]),
    (2013, b.[2013]), (2012, b.[2012]), (2011, b.[2011]), (2010, b.[2010]), (2009, b.[2009]),
    (2008, b.[2008]), (2007, b.[2007]), (2006, b.[2006]), (2005, b.[2005]), (2004, b.[2004]),
    (2003, b.[2003]), (2002, b.[2002]), (2001, b.[2001]), (2000, b.[2000]), (1999, b.[1999]),
    (1998, b.[1998]), (1997, b.[1997]), (1996, b.[1996]), (1995, b.[1995]), (1994, b.[1994]),
    (1993, b.[1993]), (1992, b.[1992]), (1991, b.[1991]), (1990, b.[1990])
) AS y (YearKey, RawValue)
CROSS APPLY (
    SELECT y.YearKey, NULLIF(TRIM(y.RawValue), N'') AS RawValue
) AS v
WHERE b.LoadBatchId = @SnapshotClimateWatch AND m.EntityCode IS NOT NULL
    AND v.RawValue IS NOT NULL AND v.RawValue <> N'N/A';

INSERT INTO #IncomingDisasters (EntityCode, YearKey, DisasterTypeName, ReportedDeaths)
SELECT m.EntityCode, CONVERT(SMALLINT, NULLIF(TRIM(b.[Year]), N'')), v.DisasterTypeName,
       CONVERT(BIGINT, v.RawValue)
FROM bronze.Disasters AS b
JOIN #IncomingSourceEntityMap AS m ON m.SourceFile = N'natural-disasters-deaths.csv'
    AND m.RawCode = UPPER(TRIM(COALESCE(b.[Code], N'')))
    AND m.RawName = TRIM(COALESCE(b.[Entity], N''))
CROSS APPLY (VALUES
    (N'Droughts', NULLIF(TRIM(b.[Droughts]), N'')),
    (N'Floods', NULLIF(TRIM(b.[Floods]), N'')),
    (N'Storms', NULLIF(TRIM(b.[Storms]), N'')),
    (N'Extreme temperatures', NULLIF(TRIM(b.[Extreme temperatures]), N''))
) AS v (DisasterTypeName, RawValue)
WHERE b.LoadBatchId = @SnapshotDisasters AND m.EntityCode IS NOT NULL AND v.RawValue IS NOT NULL;

--------------------------------------------------
-- 9. Convert sea level to mm and type daily sea ice
--------------------------------------------------
-- Convert inches to millimetres. The CSV only supplies bounds for CSIRO.
INSERT INTO #IncomingSeaLevel (YearKey, SeriesCode, ValueMm, LowerBoundMm, UpperBoundMm)
SELECT CONVERT(SMALLINT, NULLIF(TRIM(r.[Year]), N'')), x.SeriesCode,
       CONVERT(DECIMAL(23,8), x.ValueInches * 25.4),
       CONVERT(DECIMAL(23,8), x.LowerInches * 25.4),
       CONVERT(DECIMAL(23,8), x.UpperInches * 25.4)
FROM bronze.SeaLevel AS r
CROSS APPLY (VALUES
    ('WORLD_SEA_LEVEL_NOAA', CONVERT(DECIMAL(23,10), NULLIF(TRIM(r.[NOAA Adjusted Sea Level]), N'')),
        NULL, NULL),
    ('WORLD_SEA_LEVEL_CSIRO', CONVERT(DECIMAL(23,10), NULLIF(TRIM(r.[CSIRO Adjusted Sea Level]), N'')),
        CONVERT(DECIMAL(23,10), NULLIF(TRIM(r.[Lower Error Bound]), N'')),
        CONVERT(DECIMAL(23,10), NULLIF(TRIM(r.[Upper Error Bound]), N'')))
) AS x (SeriesCode, ValueInches, LowerInches, UpperInches)
WHERE r.LoadBatchId = @SnapshotSeaLevel AND x.ValueInches IS NOT NULL;

INSERT INTO #IncomingArcticIce (ObservationDate, ExtentMillionKm2, MissingMillionKm2)
SELECT DATEFROMPARTS(CONVERT(INT, NULLIF(TRIM([Year]), N'')),
                     CONVERT(INT, NULLIF(TRIM([Month]), N'')),
                     CONVERT(INT, NULLIF(TRIM([Day]), N''))),
       CONVERT(DECIMAL(16,6), NULLIF(TRIM(Extent), N'')),
       CONVERT(DECIMAL(16,6), NULLIF(TRIM(Missing), N''))
FROM bronze.ArcticIce
WHERE LoadBatchId = @SnapshotArcticIce;

-- Reshape the original 0–100 country index from year columns to country-year rows.
INSERT INTO #IncomingNDGain (EntityCode, YearKey, NDGainScore)
SELECT m.EntityCode, v.YearKey,
       CONVERT(DECIMAL(9,6), NULLIF(TRIM(v.ScoreText), N''))
FROM bronze.NDGain AS b
JOIN #IncomingSourceEntityMap AS m
    ON m.SourceFile = 'ndgain_score.csv'
   AND m.RawCode = UPPER(TRIM(COALESCE(b.[ISO3], N'')))
   AND m.RawName = TRIM(COALESCE(b.[Name], N''))
CROSS APPLY (VALUES
    (1995, b.[1995]), (1996, b.[1996]), (1997, b.[1997]), (1998, b.[1998]), (1999, b.[1999]),
    (2000, b.[2000]), (2001, b.[2001]), (2002, b.[2002]), (2003, b.[2003]), (2004, b.[2004]),
    (2005, b.[2005]), (2006, b.[2006]), (2007, b.[2007]), (2008, b.[2008]), (2009, b.[2009]),
    (2010, b.[2010]), (2011, b.[2011]), (2012, b.[2012]), (2013, b.[2013]), (2014, b.[2014]),
    (2015, b.[2015]), (2016, b.[2016]), (2017, b.[2017]), (2018, b.[2018]), (2019, b.[2019]),
    (2020, b.[2020]), (2021, b.[2021]), (2022, b.[2022]), (2023, b.[2023]), (2024, b.[2024])
) AS v (YearKey, ScoreText)
WHERE b.LoadBatchId = @SnapshotNDGain AND m.EntityCode IS NOT NULL
  AND NULLIF(TRIM(v.ScoreText), N'') IS NOT NULL;

IF EXISTS (SELECT 1 FROM #IncomingWdiGdp WHERE GDP2021PPP < 0)
   OR EXISTS (SELECT 1 FROM #IncomingWdiElectricity WHERE ElectricityAccessPct NOT BETWEEN 0 AND 100)
   OR EXISTS (SELECT 1 FROM #IncomingArcticIce WHERE ExtentMillionKm2 < 0 OR MissingMillionKm2 < 0)
    THROW 51016, 'GDP, electricity access or ice extent did not pass range checks.', 1;


--------------------------------------------------
-- 10. Upsert the new and changed Silver rows
--------------------------------------------------
-- NDGain
UPDATE t
SET
    t.[NDGainScore] = s.[NDGainScore]
FROM silver.NDGain AS t
JOIN #IncomingNDGain AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        s.[NDGainScore]
    EXCEPT
    SELECT
        t.[NDGainScore]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.NDGain (
    [EntityCode], [YearKey], [NDGainScore]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[NDGainScore]
FROM #IncomingNDGain AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.NDGain AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('NDGain', @UpdatedRows, @InsertedRows);

-- CountryEntity
UPDATE t
SET
    t.[ISO3] = s.[ISO3], t.[CountryName] = s.[CountryName], t.[EntityType] = s.[EntityType], t.[Continent]
    = s.[Continent], t.[RegionName] = s.[RegionName], t.[SubRegionName] = s.[SubRegionName]
FROM silver.CountryEntity AS t
JOIN #IncomingCountryEntity AS s ON t.[EntityCode] = s.[EntityCode]
WHERE EXISTS (
    SELECT
        CONVERT(VARBINARY(MAX), s.[ISO3]), CONVERT(VARBINARY(MAX), s.[CountryName]),
        CONVERT(VARBINARY(MAX), s.[EntityType]), CONVERT(VARBINARY(MAX), s.[Continent]),
        CONVERT(VARBINARY(MAX), s.[RegionName]), CONVERT(VARBINARY(MAX), s.[SubRegionName])
    EXCEPT
    SELECT
        CONVERT(VARBINARY(MAX), t.[ISO3]), CONVERT(VARBINARY(MAX), t.[CountryName]),
        CONVERT(VARBINARY(MAX), t.[EntityType]), CONVERT(VARBINARY(MAX), t.[Continent]),
        CONVERT(VARBINARY(MAX), t.[RegionName]), CONVERT(VARBINARY(MAX), t.[SubRegionName])
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.CountryEntity (
    [EntityCode], [ISO3], [CountryName], [EntityType], [Continent], [RegionName], [SubRegionName]
)
SELECT
    s.[EntityCode], s.[ISO3], s.[CountryName], s.[EntityType], s.[Continent], s.[RegionName],
    s.[SubRegionName]
FROM #IncomingCountryEntity AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.CountryEntity AS t WHERE t.[EntityCode] = s.[EntityCode]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('CountryEntity', @UpdatedRows, @InsertedRows);

-- SourceEntityMap
UPDATE t
SET
    t.[EntityCode] = s.[EntityCode], t.[SourceRows] = s.[SourceRows]
FROM silver.SourceEntityMap AS t
JOIN #IncomingSourceEntityMap AS s ON t.[SourceFile] = s.[SourceFile] AND t.[RawCode] = s.[RawCode] AND t.[RawName] = s.[RawName]
WHERE EXISTS (
    SELECT
        CONVERT(VARBINARY(MAX), s.[EntityCode]), s.[SourceRows]
    EXCEPT
    SELECT
        CONVERT(VARBINARY(MAX), t.[EntityCode]), t.[SourceRows]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.SourceEntityMap (
    [SourceFile], [RawCode], [RawName], [EntityCode], [SourceRows]
)
SELECT
    s.[SourceFile], s.[RawCode], s.[RawName], s.[EntityCode], s.[SourceRows]
FROM #IncomingSourceEntityMap AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.SourceEntityMap AS t WHERE t.[SourceFile] = s.[SourceFile] AND t.[RawCode] = s.[RawCode] AND t.[RawName] = s.[RawName]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('SourceEntityMap', @UpdatedRows, @InsertedRows);

-- OwidCO2
UPDATE t
SET
    t.[Population] = s.[Population], t.[GDP2011PPP] = s.[GDP2011PPP], t.[TerritorialCO2Mt] =
    s.[TerritorialCO2Mt], t.[CO2IncludingLandUseMt] = s.[CO2IncludingLandUseMt], t.[LandUseChangeCO2Mt] =
    s.[LandUseChangeCO2Mt], t.[MethaneMtCO2e] = s.[MethaneMtCO2e], t.[NitrousOxideMtCO2e] =
    s.[NitrousOxideMtCO2e], t.[TotalGHGMtCO2e] = s.[TotalGHGMtCO2e], t.[TotalGHGExclLandUseMtCO2e] =
    s.[TotalGHGExclLandUseMtCO2e], t.[ConsumptionCO2Mt] = s.[ConsumptionCO2Mt], t.[CumulativeCO2Mt] =
    s.[CumulativeCO2Mt]
FROM silver.OwidCO2 AS t
JOIN #IncomingOwidCO2 AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        s.[Population], s.[GDP2011PPP], s.[TerritorialCO2Mt], s.[CO2IncludingLandUseMt],
        s.[LandUseChangeCO2Mt], s.[MethaneMtCO2e], s.[NitrousOxideMtCO2e], s.[TotalGHGMtCO2e],
        s.[TotalGHGExclLandUseMtCO2e], s.[ConsumptionCO2Mt], s.[CumulativeCO2Mt]
    EXCEPT
    SELECT
        t.[Population], t.[GDP2011PPP], t.[TerritorialCO2Mt], t.[CO2IncludingLandUseMt],
        t.[LandUseChangeCO2Mt], t.[MethaneMtCO2e], t.[NitrousOxideMtCO2e], t.[TotalGHGMtCO2e],
        t.[TotalGHGExclLandUseMtCO2e], t.[ConsumptionCO2Mt], t.[CumulativeCO2Mt]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.OwidCO2 (
    [EntityCode], [YearKey], [Population], [GDP2011PPP], [TerritorialCO2Mt], [CO2IncludingLandUseMt],
    [LandUseChangeCO2Mt], [MethaneMtCO2e], [NitrousOxideMtCO2e], [TotalGHGMtCO2e],
    [TotalGHGExclLandUseMtCO2e], [ConsumptionCO2Mt], [CumulativeCO2Mt]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[Population], s.[GDP2011PPP], s.[TerritorialCO2Mt],
    s.[CO2IncludingLandUseMt], s.[LandUseChangeCO2Mt], s.[MethaneMtCO2e], s.[NitrousOxideMtCO2e],
    s.[TotalGHGMtCO2e], s.[TotalGHGExclLandUseMtCO2e], s.[ConsumptionCO2Mt], s.[CumulativeCO2Mt]
FROM #IncomingOwidCO2 AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.OwidCO2 AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('OwidCO2', @UpdatedRows, @InsertedRows);

-- OwidEnergy
UPDATE t
SET
    t.[ElectricityGenerationTWh] = s.[ElectricityGenerationTWh], t.[CoalElectricityTWh] =
    s.[CoalElectricityTWh], t.[GasElectricityTWh] = s.[GasElectricityTWh], t.[OilElectricityTWh] =
    s.[OilElectricityTWh], t.[NuclearElectricityTWh] = s.[NuclearElectricityTWh], t.[HydroElectricityTWh] =
    s.[HydroElectricityTWh], t.[SolarElectricityTWh] = s.[SolarElectricityTWh], t.[WindElectricityTWh] =
    s.[WindElectricityTWh], t.[BiofuelElectricityTWh] = s.[BiofuelElectricityTWh],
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
    t.[LowCarbonPrimaryEnergyPct] = s.[LowCarbonPrimaryEnergyPct]
FROM silver.OwidEnergy AS t
JOIN #IncomingOwidEnergy AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        s.[ElectricityGenerationTWh], s.[CoalElectricityTWh], s.[GasElectricityTWh], s.[OilElectricityTWh],
        s.[NuclearElectricityTWh], s.[HydroElectricityTWh], s.[SolarElectricityTWh],
        s.[WindElectricityTWh], s.[BiofuelElectricityTWh], s.[OtherRenewableExclBiofuelTWh],
        s.[RenewablesElectricityTWh], s.[LowCarbonElectricityTWh], s.[FossilElectricityTWh],
        s.[RenewablesElectricityPct], s.[LowCarbonElectricityPct], s.[ElectricityCarbonIntensity],
        s.[PrimaryEnergyTWh], s.[CoalPrimaryEnergyTWh], s.[GasPrimaryEnergyTWh], s.[OilPrimaryEnergyTWh],
        s.[NuclearPrimaryEnergyTWh], s.[HydroPrimaryEnergyTWh], s.[SolarPrimaryEnergyTWh],
        s.[WindPrimaryEnergyTWh], s.[RenewablesPrimaryEnergyPct], s.[LowCarbonPrimaryEnergyPct]
    EXCEPT
    SELECT
        t.[ElectricityGenerationTWh], t.[CoalElectricityTWh], t.[GasElectricityTWh], t.[OilElectricityTWh],
        t.[NuclearElectricityTWh], t.[HydroElectricityTWh], t.[SolarElectricityTWh],
        t.[WindElectricityTWh], t.[BiofuelElectricityTWh], t.[OtherRenewableExclBiofuelTWh],
        t.[RenewablesElectricityTWh], t.[LowCarbonElectricityTWh], t.[FossilElectricityTWh],
        t.[RenewablesElectricityPct], t.[LowCarbonElectricityPct], t.[ElectricityCarbonIntensity],
        t.[PrimaryEnergyTWh], t.[CoalPrimaryEnergyTWh], t.[GasPrimaryEnergyTWh], t.[OilPrimaryEnergyTWh],
        t.[NuclearPrimaryEnergyTWh], t.[HydroPrimaryEnergyTWh], t.[SolarPrimaryEnergyTWh],
        t.[WindPrimaryEnergyTWh], t.[RenewablesPrimaryEnergyPct], t.[LowCarbonPrimaryEnergyPct]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.OwidEnergy (
    [EntityCode], [YearKey], [ElectricityGenerationTWh], [CoalElectricityTWh], [GasElectricityTWh],
    [OilElectricityTWh], [NuclearElectricityTWh], [HydroElectricityTWh], [SolarElectricityTWh],
    [WindElectricityTWh], [BiofuelElectricityTWh], [OtherRenewableExclBiofuelTWh],
    [RenewablesElectricityTWh], [LowCarbonElectricityTWh], [FossilElectricityTWh],
    [RenewablesElectricityPct], [LowCarbonElectricityPct], [ElectricityCarbonIntensity],
    [PrimaryEnergyTWh], [CoalPrimaryEnergyTWh], [GasPrimaryEnergyTWh], [OilPrimaryEnergyTWh],
    [NuclearPrimaryEnergyTWh], [HydroPrimaryEnergyTWh], [SolarPrimaryEnergyTWh], [WindPrimaryEnergyTWh],
    [RenewablesPrimaryEnergyPct], [LowCarbonPrimaryEnergyPct]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[ElectricityGenerationTWh], s.[CoalElectricityTWh],
    s.[GasElectricityTWh], s.[OilElectricityTWh], s.[NuclearElectricityTWh], s.[HydroElectricityTWh],
    s.[SolarElectricityTWh], s.[WindElectricityTWh], s.[BiofuelElectricityTWh],
    s.[OtherRenewableExclBiofuelTWh], s.[RenewablesElectricityTWh], s.[LowCarbonElectricityTWh],
    s.[FossilElectricityTWh], s.[RenewablesElectricityPct], s.[LowCarbonElectricityPct],
    s.[ElectricityCarbonIntensity], s.[PrimaryEnergyTWh], s.[CoalPrimaryEnergyTWh],
    s.[GasPrimaryEnergyTWh], s.[OilPrimaryEnergyTWh], s.[NuclearPrimaryEnergyTWh],
    s.[HydroPrimaryEnergyTWh], s.[SolarPrimaryEnergyTWh], s.[WindPrimaryEnergyTWh],
    s.[RenewablesPrimaryEnergyPct], s.[LowCarbonPrimaryEnergyPct]
FROM #IncomingOwidEnergy AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.OwidEnergy AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('OwidEnergy', @UpdatedRows, @InsertedRows);

-- Temperature
UPDATE t
SET
    t.[TemperatureAnomalyC] = s.[TemperatureAnomalyC]
FROM silver.Temperature AS t
JOIN #IncomingTemperature AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        s.[TemperatureAnomalyC]
    EXCEPT
    SELECT
        t.[TemperatureAnomalyC]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.Temperature (
    [EntityCode], [YearKey], [TemperatureAnomalyC]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[TemperatureAnomalyC]
FROM #IncomingTemperature AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.Temperature AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('Temperature', @UpdatedRows, @InsertedRows);

-- Forest
UPDATE t
SET
    t.[ForestPct] = s.[ForestPct]
FROM silver.Forest AS t
JOIN #IncomingForest AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        s.[ForestPct]
    EXCEPT
    SELECT
        t.[ForestPct]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.Forest (
    [EntityCode], [YearKey], [ForestPct]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[ForestPct]
FROM #IncomingForest AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.Forest AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('Forest', @UpdatedRows, @InsertedRows);

-- IncomeGroup
UPDATE t
SET
    t.[IncomeGroup] = s.[IncomeGroup]
FROM silver.IncomeGroup AS t
JOIN #IncomingIncomeGroup AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        CONVERT(VARBINARY(MAX), s.[IncomeGroup])
    EXCEPT
    SELECT
        CONVERT(VARBINARY(MAX), t.[IncomeGroup])
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.IncomeGroup (
    [EntityCode], [YearKey], [IncomeGroup]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[IncomeGroup]
FROM #IncomingIncomeGroup AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.IncomeGroup AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('IncomeGroup', @UpdatedRows, @InsertedRows);

-- WdiGdp
UPDATE t
SET
    t.[GDP2021PPP] = s.[GDP2021PPP]
FROM silver.WdiGdp AS t
JOIN #IncomingWdiGdp AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        s.[GDP2021PPP]
    EXCEPT
    SELECT
        t.[GDP2021PPP]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.WdiGdp (
    [EntityCode], [YearKey], [GDP2021PPP]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[GDP2021PPP]
FROM #IncomingWdiGdp AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.WdiGdp AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('WdiGdp', @UpdatedRows, @InsertedRows);

-- WdiElectricity
UPDATE t
SET
    t.[ElectricityAccessPct] = s.[ElectricityAccessPct]
FROM silver.WdiElectricity AS t
JOIN #IncomingWdiElectricity AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]
WHERE EXISTS (
    SELECT
        s.[ElectricityAccessPct]
    EXCEPT
    SELECT
        t.[ElectricityAccessPct]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.WdiElectricity (
    [EntityCode], [YearKey], [ElectricityAccessPct]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[ElectricityAccessPct]
FROM #IncomingWdiElectricity AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.WdiElectricity AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('WdiElectricity', @UpdatedRows, @InsertedRows);

-- ClimateWatch
UPDATE t
SET
    t.[EmissionsMtCO2e] = s.[EmissionsMtCO2e]
FROM silver.ClimateWatch AS t
JOIN #IncomingClimateWatch AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey] AND t.[SectorName] = s.[SectorName]
WHERE EXISTS (
    SELECT
        s.[EmissionsMtCO2e]
    EXCEPT
    SELECT
        t.[EmissionsMtCO2e]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.ClimateWatch (
    [EntityCode], [YearKey], [SectorName], [EmissionsMtCO2e]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[SectorName], s.[EmissionsMtCO2e]
FROM #IncomingClimateWatch AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.ClimateWatch AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey] AND t.[SectorName] = s.[SectorName]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('ClimateWatch', @UpdatedRows, @InsertedRows);

-- Disasters | reconcile the active snapshot, including scope removals and source corrections.
IF NOT EXISTS (SELECT 1 FROM #IncomingDisasters)
    THROW 51220, 'The selected disaster snapshot has no mapped observations. Review the source before reconciliation.', 1;

DELETE t
FROM silver.Disasters AS t
WHERE NOT EXISTS (
    SELECT 1 FROM #IncomingDisasters AS s
    WHERE s.EntityCode = t.EntityCode AND s.YearKey = t.YearKey
      AND s.DisasterTypeName = t.DisasterTypeName
);
SET @DeletedDisasterRows = ROWCOUNT_BIG();

UPDATE t
SET
    t.[ReportedDeaths] = s.[ReportedDeaths]
FROM silver.Disasters AS t
JOIN #IncomingDisasters AS s ON t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey] AND t.[DisasterTypeName] = s.[DisasterTypeName]
WHERE EXISTS (
    SELECT
        s.[ReportedDeaths]
    EXCEPT
    SELECT
        t.[ReportedDeaths]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.Disasters (
    [EntityCode], [YearKey], [DisasterTypeName], [ReportedDeaths]
)
SELECT
    s.[EntityCode], s.[YearKey], s.[DisasterTypeName], s.[ReportedDeaths]
FROM #IncomingDisasters AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.Disasters AS t WHERE t.[EntityCode] = s.[EntityCode] AND t.[YearKey] = s.[YearKey] AND t.[DisasterTypeName] = s.[DisasterTypeName]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('Disasters', @UpdatedRows, @InsertedRows);

-- SeaLevel
UPDATE t
SET
    t.[ValueMm] = s.[ValueMm], t.[LowerBoundMm] = s.[LowerBoundMm], t.[UpperBoundMm] = s.[UpperBoundMm]
FROM silver.SeaLevel AS t
JOIN #IncomingSeaLevel AS s ON t.[YearKey] = s.[YearKey] AND t.[SeriesCode] = s.[SeriesCode]
WHERE EXISTS (
    SELECT
        s.[ValueMm], s.[LowerBoundMm], s.[UpperBoundMm]
    EXCEPT
    SELECT
        t.[ValueMm], t.[LowerBoundMm], t.[UpperBoundMm]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.SeaLevel (
    [YearKey], [SeriesCode], [ValueMm], [LowerBoundMm], [UpperBoundMm]
)
SELECT
    s.[YearKey], s.[SeriesCode], s.[ValueMm], s.[LowerBoundMm], s.[UpperBoundMm]
FROM #IncomingSeaLevel AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.SeaLevel AS t WHERE t.[YearKey] = s.[YearKey] AND t.[SeriesCode] = s.[SeriesCode]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('SeaLevel', @UpdatedRows, @InsertedRows);

-- ArcticIce
UPDATE t
SET
    t.[ExtentMillionKm2] = s.[ExtentMillionKm2], t.[MissingMillionKm2] = s.[MissingMillionKm2]
FROM silver.ArcticIce AS t
JOIN #IncomingArcticIce AS s ON t.[ObservationDate] = s.[ObservationDate]
WHERE EXISTS (
    SELECT
        s.[ExtentMillionKm2], s.[MissingMillionKm2]
    EXCEPT
    SELECT
        t.[ExtentMillionKm2], t.[MissingMillionKm2]
);
SET @UpdatedRows = ROWCOUNT_BIG();

INSERT INTO silver.ArcticIce (
    [ObservationDate], [ExtentMillionKm2], [MissingMillionKm2]
)
SELECT
    s.[ObservationDate], s.[ExtentMillionKm2], s.[MissingMillionKm2]
FROM #IncomingArcticIce AS s
WHERE NOT EXISTS (SELECT 1 FROM silver.ArcticIce AS t WHERE t.[ObservationDate] = s.[ObservationDate]);

SET @InsertedRows = ROWCOUNT_BIG();
INSERT INTO @Changes VALUES ('ArcticIce', @UpdatedRows, @InsertedRows);

--------------------------------------------------
-- 11. Publish the Silver batch
--------------------------------------------------
DROP TABLE #EntityAlias;
UPDATE silver.LoadState SET LoadBatchId = @LoadBatchId WHERE StateId = 1;
IF @@ROWCOUNT = 0
    INSERT INTO silver.LoadState (StateId, LoadBatchId) VALUES (1, @LoadBatchId);

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    SELECT N'Silver' AS FailedStep, @LoadBatchId AS LoadBatchId,
           ERROR_NUMBER() AS ErrorNumber, ERROR_LINE() AS ErrorLine, ERROR_MESSAGE() AS ErrorMessage;
    THROW;
END CATCH;

--------------------------------------------------
-- 12. Review unmapped geographic entities
--------------------------------------------------
SELECT TableName, UpdatedRows, InsertedRows FROM @Changes ORDER BY TableName;

SELECT @LoadBatchId AS LoadBatchId, COUNT_BIG(*) AS UnmatchedEntityKeys
FROM #IncomingSourceEntityMap
WHERE EntityCode IS NULL;

SELECT SourceFile, RawCode, RawName, SourceRows
FROM #IncomingSourceEntityMap
WHERE EntityCode IS NULL
ORDER BY SourceFile, SourceRows DESC, RawName;

DROP TABLE #IncomingCountryEntity, #IncomingSourceEntityMap, #IncomingOwidCO2, #IncomingOwidEnergy, #IncomingTemperature, #IncomingForest, #IncomingIncomeGroup, #IncomingWdiGdp, #IncomingWdiElectricity, #IncomingClimateWatch, #IncomingDisasters, #IncomingSeaLevel, #IncomingArcticIce, #IncomingNDGain;

-- Scope reconciliation count for this committed run.
SELECT @DeletedDisasterRows AS DeletedDisasterRows;
