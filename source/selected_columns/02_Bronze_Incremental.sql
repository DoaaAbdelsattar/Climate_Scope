/*
Climate Warehouse | Bronze (simple SQL)
02. Run after 01_Staging_Refresh.sql. Archive only the CSV snapshots whose data changed.
*/

USE ClimateWarehouse_dw;
GO

IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;
IF SCHEMA_ID(N'bronze') IS NULL EXEC(N'CREATE SCHEMA bronze AUTHORIZATION dbo');
GO
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

IF OBJECT_ID(N'staging.LoadState', N'U') IS NULL
    THROW 51100, 'Run 01_Staging_Refresh.sql before Bronze.', 1;

--------------------------------------------------
-- 1. Copy the raw table layouts and add batch columns
--------------------------------------------------
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

IF @@TRANCOUNT <> 0
    THROW 51001, 'Run this file with no open transaction.', 1;

DECLARE @LockResult INT;

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC @LockResult = sys.sp_getapplock
        @Resource = N'ClimateWarehouse_FullLoad', @LockMode = 'Exclusive',
        @LockOwner = 'Transaction', @LockTimeout = 10000;
    IF @LockResult < 0
        THROW 51003, 'Could not acquire the warehouse load lock.', 1;

IF OBJECT_ID(N'bronze.CountryCodes', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.CountryCodes FROM staging.CountryCodes;
    ALTER TABLE bronze.CountryCodes
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.OwidCO2', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.OwidCO2 FROM staging.OwidCO2;
    ALTER TABLE bronze.OwidCO2
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.OwidEnergy', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.OwidEnergy FROM staging.OwidEnergy;
    ALTER TABLE bronze.OwidEnergy
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.ClimateWatch', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.ClimateWatch FROM staging.ClimateWatch;
    ALTER TABLE bronze.ClimateWatch
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.Temperature', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.Temperature FROM staging.Temperature;
    ALTER TABLE bronze.Temperature
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.Forest', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.Forest FROM staging.Forest;
    ALTER TABLE bronze.Forest
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.SeaLevel', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.SeaLevel FROM staging.SeaLevel;
    ALTER TABLE bronze.SeaLevel
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.ArcticIce', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.ArcticIce FROM staging.ArcticIce;
    ALTER TABLE bronze.ArcticIce
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.Disasters', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.Disasters FROM staging.Disasters;
    ALTER TABLE bronze.Disasters
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.IncomeGroup', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.IncomeGroup FROM staging.IncomeGroup;
    ALTER TABLE bronze.IncomeGroup
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.WdiGdp', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.WdiGdp FROM staging.WdiGdp;
    ALTER TABLE bronze.WdiGdp
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.WdiElectricity', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.WdiElectricity FROM staging.WdiElectricity;
    ALTER TABLE bronze.WdiElectricity
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.NDGain', N'U') IS NULL
BEGIN
    SELECT TOP (0) * INTO bronze.NDGain FROM staging.NDGain;
    ALTER TABLE bronze.NDGain
        ADD LoadBatchId UNIQUEIDENTIFIER NOT NULL, LoadedAt DATETIME2(0) NOT NULL;
END;

IF OBJECT_ID(N'bronze.LoadAudit', N'U') IS NULL
CREATE TABLE bronze.[LoadAudit] (
    [LoadBatchId] UNIQUEIDENTIFIER NOT NULL,
    [SourceFile] VARCHAR(100) NOT NULL,
    [SourcePath] NVARCHAR(2048) NOT NULL,
    [LoadedAt] DATETIME2(0) NOT NULL,
    [RowsLoaded] BIGINT NOT NULL,
    PRIMARY KEY ([LoadBatchId], [SourceFile])
);

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- Audit additions are compatible with earlier Bronze snapshots.
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;
IF COL_LENGTH(N'bronze.LoadAudit', N'AuditSequence') IS NULL
    ALTER TABLE bronze.LoadAudit ADD AuditSequence BIGINT IDENTITY(1,1) NOT NULL;
IF COL_LENGTH(N'bronze.LoadAudit', N'SnapshotBatchId') IS NULL
    ALTER TABLE bronze.LoadAudit ADD SnapshotBatchId UNIQUEIDENTIFIER NULL;
IF COL_LENGTH(N'bronze.LoadAudit', N'ContentHash') IS NULL
    ALTER TABLE bronze.LoadAudit ADD ContentHash VARBINARY(32) NULL;
GO

--------------------------------------------------
-- 2. Archive changed sources and reuse identical snapshots
--------------------------------------------------
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

DECLARE @LoadBatchId UNIQUEIDENTIFIER, @LoadedAt DATETIME2(0), @SourceFolder NVARCHAR(1800);
DECLARE @AuditRows BIGINT, @Copied BIGINT, @Expected BIGINT, @LockResult INT;
DECLARE @Sources TABLE (
    SourceFile VARCHAR(100) PRIMARY KEY,
    RowsLoaded BIGINT NOT NULL,
    ContentHash VARBINARY(32) NULL,
    SnapshotBatchId UNIQUEIDENTIFIER NULL
);

IF @@TRANCOUNT <> 0
    THROW 51001, 'Run this file with no open transaction.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC @LockResult = sys.sp_getapplock
        @Resource = N'ClimateWarehouse_FullLoad', @LockMode = 'Exclusive',
        @LockOwner = 'Transaction', @LockTimeout = 10000;
    IF @LockResult < 0
        THROW 51003, 'Could not acquire the warehouse load lock.', 1;

    SELECT @LoadBatchId = LoadBatchId, @LoadedAt = LoadedAt, @SourceFolder = SourceFolder
    FROM staging.LoadState WHERE StateId = 1;
    IF @LoadBatchId IS NULL
        THROW 51101, 'Run 01_Staging_Refresh.sql first.', 1;

    SELECT @AuditRows = COUNT_BIG(*) FROM bronze.LoadAudit WHERE LoadBatchId = @LoadBatchId;
    IF @AuditRows NOT IN (0, 13)
        THROW 51103, 'This batch has a partial Bronze audit. Check it before retrying.', 1;

    IF @AuditRows = 0
    BEGIN
        -- Sorted row hashes give the same fingerprint if a CSV merely changes row order.
        -- Repeated rows remain in the fingerprint, so changes in duplicate counts are detected.
        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'country-codes.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.CountryCodes AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'owid-co2-data.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.OwidCO2 AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'owid-energy-data.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.OwidEnergy AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'historical_emissions.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.ClimateWatch AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'annual-temperature-anomalies.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.Temperature AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'Forest_Area.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.Forest AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'epa-sea-level.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.SeaLevel AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'N_seaice_extent_daily_v4.0.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.ArcticIce AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'natural-disasters-deaths.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.Disasters AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.[Entity], s.[Code], s.[Year], s.[Droughts], s.[Floods], s.[Storms], s.[Extreme temperatures] FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'world-bank-income-groups.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.IncomeGroup AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'WorldBank_GDP_PPP_2021.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.WdiGdp AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'WorldBank_Electricity_Access.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.WdiElectricity AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        INSERT INTO @Sources (SourceFile, RowsLoaded, ContentHash)
        SELECT 'ndgain_score.csv', COUNT_BIG(*),
               HASHBYTES('SHA2_256', STRING_AGG(CONVERT(VARCHAR(MAX), h.RowHash, 2), '')
                   WITHIN GROUP (ORDER BY h.RowHash))
        FROM staging.NDGain AS s
        CROSS APPLY (
            SELECT HASHBYTES('SHA2_256',
                (SELECT s.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)) AS RowHash
        ) AS h;

        IF EXISTS (SELECT 1 FROM @Sources WHERE ContentHash IS NULL OR RowsLoaded = 0)
            THROW 51004, 'An input has no data rows. Re-run 01_Staging_Refresh.sql.', 1;

        -- Reuse the last snapshot for a source if its fingerprint and row count match.
        UPDATE s
        SET SnapshotBatchId = CASE
            WHEN a.ContentHash = s.ContentHash AND a.RowsLoaded = s.RowsLoaded
                THEN a.SnapshotBatchId
            ELSE @LoadBatchId
        END
        FROM @Sources AS s
        OUTER APPLY (
            SELECT TOP (1) a.ContentHash, a.RowsLoaded, a.SnapshotBatchId
            FROM bronze.LoadAudit AS a
            WHERE a.SourceFile = s.SourceFile AND a.ContentHash IS NOT NULL
            ORDER BY a.AuditSequence DESC
        ) AS a;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'country-codes.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.CountryCodes
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.CountryCodes AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'CountryCodes: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'owid-co2-data.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.OwidCO2
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.OwidCO2 AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'OwidCO2: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'owid-energy-data.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.OwidEnergy
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.OwidEnergy AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'OwidEnergy: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'historical_emissions.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.ClimateWatch
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.ClimateWatch AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'ClimateWatch: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'annual-temperature-anomalies.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.Temperature
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.Temperature AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'Temperature: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'Forest_Area.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.Forest
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.Forest AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'Forest: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'epa-sea-level.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.SeaLevel
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.SeaLevel AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'SeaLevel: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'N_seaice_extent_daily_v4.0.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.ArcticIce
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.ArcticIce AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'ArcticIce: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'natural-disasters-deaths.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.Disasters ([Entity], [Code], [Year], [Droughts], [Floods], [Storms], [Extreme temperatures], LoadBatchId, LoadedAt)
            SELECT s.[Entity], s.[Code], s.[Year], s.[Droughts], s.[Floods], s.[Storms], s.[Extreme temperatures], @LoadBatchId, @LoadedAt FROM staging.Disasters AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'Disasters: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'world-bank-income-groups.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.IncomeGroup
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.IncomeGroup AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'IncomeGroup: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'WorldBank_GDP_PPP_2021.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.WdiGdp
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.WdiGdp AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'WdiGdp: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'WorldBank_Electricity_Access.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.WdiElectricity
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.WdiElectricity AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'WdiElectricity: Staging and Bronze row counts differ.', 1;
        END;

        SELECT @Expected = RowsLoaded FROM @Sources
        WHERE SourceFile = 'ndgain_score.csv' AND SnapshotBatchId = @LoadBatchId;
        IF @@ROWCOUNT > 0
        BEGIN
            INSERT INTO bronze.NDGain
            SELECT s.*, @LoadBatchId, @LoadedAt FROM staging.NDGain AS s;
            SET @Copied = ROWCOUNT_BIG();
            IF @Copied <> @Expected
                THROW 51005, 'NDGain: Staging and Bronze row counts differ.', 1;
        END;

        INSERT INTO bronze.LoadAudit
            (LoadBatchId, SourceFile, SourcePath, LoadedAt, RowsLoaded, SnapshotBatchId, ContentHash)
        SELECT @LoadBatchId, SourceFile, @SourceFolder + SourceFile, @LoadedAt,
               RowsLoaded, SnapshotBatchId, ContentHash
        FROM @Sources;
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT SourceFile, RowsLoaded, LoadedAt, LoadBatchId,
       COALESCE(SnapshotBatchId, LoadBatchId) AS SnapshotBatchId,
       CASE WHEN COALESCE(SnapshotBatchId, LoadBatchId) = LoadBatchId
            THEN 'Archived' ELSE 'Reused' END AS SourceAction
FROM bronze.LoadAudit
WHERE LoadBatchId = @LoadBatchId
ORDER BY SourceFile;
GO

--------------------------------------------------
-- 3. Index snapshots by batch ID
--------------------------------------------------
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.CountryCodes') AND name = N'IX_CountryCodes_LoadBatchId'
)
    CREATE INDEX IX_CountryCodes_LoadBatchId ON bronze.CountryCodes (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.OwidCO2') AND name = N'IX_OwidCO2_LoadBatchId'
)
    CREATE INDEX IX_OwidCO2_LoadBatchId ON bronze.OwidCO2 (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.OwidEnergy') AND name = N'IX_OwidEnergy_LoadBatchId'
)
    CREATE INDEX IX_OwidEnergy_LoadBatchId ON bronze.OwidEnergy (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.ClimateWatch') AND name = N'IX_ClimateWatch_LoadBatchId'
)
    CREATE INDEX IX_ClimateWatch_LoadBatchId ON bronze.ClimateWatch (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.Temperature') AND name = N'IX_Temperature_LoadBatchId'
)
    CREATE INDEX IX_Temperature_LoadBatchId ON bronze.Temperature (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.Forest') AND name = N'IX_Forest_LoadBatchId'
)
    CREATE INDEX IX_Forest_LoadBatchId ON bronze.Forest (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.SeaLevel') AND name = N'IX_SeaLevel_LoadBatchId'
)
    CREATE INDEX IX_SeaLevel_LoadBatchId ON bronze.SeaLevel (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.ArcticIce') AND name = N'IX_ArcticIce_LoadBatchId'
)
    CREATE INDEX IX_ArcticIce_LoadBatchId ON bronze.ArcticIce (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.Disasters') AND name = N'IX_Disasters_LoadBatchId'
)
    CREATE INDEX IX_Disasters_LoadBatchId ON bronze.Disasters (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.IncomeGroup') AND name = N'IX_IncomeGroup_LoadBatchId'
)
    CREATE INDEX IX_IncomeGroup_LoadBatchId ON bronze.IncomeGroup (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.WdiGdp') AND name = N'IX_WdiGdp_LoadBatchId'
)
    CREATE INDEX IX_WdiGdp_LoadBatchId ON bronze.WdiGdp (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.WdiElectricity') AND name = N'IX_WdiElectricity_LoadBatchId'
)
    CREATE INDEX IX_WdiElectricity_LoadBatchId ON bronze.WdiElectricity (LoadBatchId);

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'bronze.NDGain') AND name = N'IX_NDGain_LoadBatchId'
)
    CREATE INDEX IX_NDGain_LoadBatchId ON bronze.NDGain (LoadBatchId);
