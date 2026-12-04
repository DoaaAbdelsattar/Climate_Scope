/* SQL Server 2017+. Execute the ENTIRE file after 04_Validate_Export.ipynb.
   Edit only @MLFolder below. SQL Server's service account needs read access.
   Each CSV is verified by its byte-level SHA-256 before any target is truncated.
   The 7 clustering/coverage result tables and metadata are replaced in one transaction.
   Driver, growth and anomaly tables from earlier runs are NOT touched by this file.
   Existing warehouse tables and report measures are never modified. */
USE [ClimateWarehouse_dw];
GO
DECLARE @MLFolder NVARCHAR(500) = N'D:\grad project DEPI\Climate_ML_PrePowerBI\runs\20261204T201551Z_eab21bc8\delivery\';
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'ClimateWarehouse_dw' THROW 52100, 'Wrong database.', 1;
IF OBJECT_ID(N'gold.DimCountry', N'U') IS NULL OR OBJECT_ID(N'gold.DimYear', N'U') IS NULL
    THROW 52101, 'Run warehouse files 01-04 first.', 1;
IF RIGHT(@MLFolder, 1) NOT IN (N'\', N'/') SET @MLFolder += N'\';
IF @MLFolder LIKE N'%REPLACE_WITH_RUN_ID%' THROW 52102, 'Edit the one @MLFolder line.', 1;

DECLARE @SQL NVARCHAR(MAX), @File NVARCHAR(200), @Digest VARBINARY(32), @Expected CHAR(64);
DECLARE @RunID VARCHAR(40), @Version VARCHAR(64), @LockResult INT;
DECLARE @Allowed TABLE (FileName NVARCHAR(200) PRIMARY KEY, TempName SYSNAME NOT NULL);
DROP TABLE IF EXISTS #Run, #Files, #R2, #R3, #R4, #R5, #R6, #R7, #R16;
CREATE TABLE #Run (
    [RunID] VARCHAR(40) NOT NULL,
    [SourceMode] VARCHAR(12) NOT NULL,
    [SnapshotUTC] DATETIME2(0) NOT NULL,
    [SnapshotSHA256] CHAR(64) NOT NULL,
    [NDGainSHA256] CHAR(64) NOT NULL,
    [InputRows] BIGINT NOT NULL,
    [InputCountries] INT NOT NULL,
    [FirstYear] SMALLINT NOT NULL,
    [LastYear] SMALLINT NOT NULL,
    [ProfileYear] SMALLINT NOT NULL,
    [ModelVersion] VARCHAR(64) NOT NULL,
    [ManifestSHA256] CHAR(64) NOT NULL,
    [FilesSHA256] CHAR(64) NOT NULL,
    [ExpectedFiles] INT NOT NULL);
CREATE TABLE #Files (FileName NVARCHAR(200) NOT NULL, [RowCount] BIGINT NOT NULL, SHA256 CHAR(64) NOT NULL);
CREATE TABLE #R2 (
    [Algorithm] NVARCHAR(40) NOT NULL,
    [Parameters] NVARCHAR(100) NOT NULL,
    [Groups] INT NOT NULL,
    [AssignedCountries] INT NOT NULL,
    [NoiseCountries] INT NOT NULL,
    [Silhouette] DECIMAL(28,10) NULL,
    [ARIWithKMeans] DECIMAL(28,10) NOT NULL
);
INSERT INTO @Allowed VALUES (N'clustering_algorithm_comparison.csv', N'#R2');
CREATE TABLE #R3 (
    [ISO3] CHAR(3) NOT NULL,
    [CountryName] NVARCHAR(160) NOT NULL,
    [CO2PerPerson] DECIMAL(28,10) NOT NULL,
    [CO2PerGDP] DECIMAL(28,10) NOT NULL,
    [Growth2013To2023Pct] DECIMAL(28,10) NOT NULL,
    [RenewablesElectricityPct] DECIMAL(28,10) NOT NULL,
    [NDGainScore] DECIMAL(28,10) NOT NULL,
    [ElectricityAccessPct] DECIMAL(28,10) NOT NULL,
    [WarmingCPerDecade] DECIMAL(28,10) NOT NULL,
    [ClusterID] INT NOT NULL,
    [ClusterName] NVARCHAR(160) NOT NULL
);
INSERT INTO @Allowed VALUES (N'clustering_features.csv', N'#R3');
CREATE TABLE #R4 (
    [ISO3] CHAR(3) NOT NULL,
    [CountryName] NVARCHAR(160) NOT NULL,
    [MissingOrInvalidInputs] NVARCHAR(1000) NOT NULL
);
INSERT INTO @Allowed VALUES (N'cluster_exclusions.csv', N'#R4');
CREATE TABLE #R5 (
    [ClusterID] INT NOT NULL,
    [ClusterName] NVARCHAR(160) NOT NULL,
    [Countries] INT NOT NULL,
    [CO2PerPerson] DECIMAL(28,10) NOT NULL,
    [CO2PerGDP] DECIMAL(28,10) NOT NULL,
    [Growth2013To2023Pct] DECIMAL(28,10) NOT NULL,
    [RenewablesElectricityPct] DECIMAL(28,10) NOT NULL,
    [NDGainScore] DECIMAL(28,10) NOT NULL,
    [ElectricityAccessPct] DECIMAL(28,10) NOT NULL,
    [WarmingCPerDecade] DECIMAL(28,10) NOT NULL
);
INSERT INTO @Allowed VALUES (N'cluster_profiles.csv', N'#R5');
CREATE TABLE #R6 (
    [K] INT NOT NULL,
    [Silhouette] DECIMAL(28,10) NULL,
    [MeanARI] DECIMAL(28,10) NOT NULL,
    [MinARI] DECIMAL(28,10) NOT NULL,
    [SmallestCluster] INT NOT NULL
);
INSERT INTO @Allowed VALUES (N'cluster_selection.csv', N'#R6');
CREATE TABLE #R7 (
    [Metric] NVARCHAR(80) NOT NULL,
    [MissingRows] INT NOT NULL,
    [MissingPct] DECIMAL(28,10) NOT NULL,
    [FirstValidYear] DECIMAL(28,10) NULL,
    [LastValidYear] DECIMAL(28,10) NULL
);
INSERT INTO @Allowed VALUES (N'data_coverage.csv', N'#R7');
CREATE TABLE #R16 (
    [ISO3] CHAR(3) NOT NULL,
    [ClusterID] INT NOT NULL,
    [ClusterName] NVARCHAR(160) NOT NULL,
    [ModelVersion] VARCHAR(64) NOT NULL
);
INSERT INTO @Allowed VALUES (N'ml_cluster_assignment.csv', N'#R16');

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC @LockResult = sys.sp_getapplock @Resource=N'ClimateMLResultsLoad',
        @LockMode='Exclusive', @LockOwner='Transaction', @LockTimeout=60000;
    IF @LockResult < 0 THROW 52103, 'Another ML load is running.', 1;
    SET @SQL = N'BULK INSERT #Run FROM ''' + REPLACE(@MLFolder + N'ml_run.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #Run) <> 1 THROW 52104, 'Expected one run-metadata row.', 1;
    IF EXISTS (SELECT 1 FROM #Run WHERE SourceMode <> 'sql' OR ModelVersion <> 'climate-ml-v2'
                OR ExpectedFiles <> 7 OR InputRows <= 0 OR InputCountries <= 0 OR ProfileYear <> 2023
                OR LEN(SnapshotSHA256) <> 64 OR LEN(NDGainSHA256) <> 64)
        THROW 52105, 'Invalid run contract, or this is an offline reference run.', 1;
    SELECT @RunID=RunID, @Version=ModelVersion, @Expected=FilesSHA256 FROM #Run;
    SET @SQL = N'SELECT @Value = HASHBYTES(''SHA2_256'', BulkColumn) FROM OPENROWSET(BULK '''
        + REPLACE(@MLFolder + N'ml_files.csv', N'''', N'''''') + N''', SINGLE_BLOB) AS B;';
    EXEC sys.sp_executesql @SQL, N'@Value varbinary(32) OUTPUT', @Value=@Digest OUTPUT;
    IF LOWER(CONVERT(VARCHAR(64), @Digest, 2)) <> LOWER(@Expected)
        THROW 52106, 'File manifest SHA-256 does not match run metadata.', 1;
    SET @SQL = N'BULK INSERT #Files FROM ''' + REPLACE(@MLFolder + N'ml_files.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #Files) <> 7
        OR EXISTS (SELECT FileName FROM #Files GROUP BY FileName HAVING COUNT_BIG(*) > 1)
        OR EXISTS (SELECT 1 FROM #Files f LEFT JOIN @Allowed a ON a.FileName=f.FileName WHERE a.FileName IS NULL)
        OR EXISTS (SELECT 1 FROM @Allowed a LEFT JOIN #Files f ON f.FileName=a.FileName WHERE f.FileName IS NULL)
        OR EXISTS (SELECT 1 FROM #Files WHERE [RowCount] < 0 OR LEN(SHA256) <> 64)
        THROW 52107, 'Missing, unexpected or duplicate result files.', 1;

    DECLARE VerifyFiles CURSOR LOCAL FAST_FORWARD FOR
        SELECT f.FileName, f.SHA256 FROM #Files f ORDER BY f.FileName;
    OPEN VerifyFiles;
    FETCH NEXT FROM VerifyFiles INTO @File, @Expected;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @Digest = NULL;
        SET @SQL = N'SELECT @Value = HASHBYTES(''SHA2_256'', BulkColumn) FROM OPENROWSET(BULK '''
            + REPLACE(@MLFolder + @File, N'''', N'''''') + N''', SINGLE_BLOB) AS B;';
        EXEC sys.sp_executesql @SQL, N'@Value varbinary(32) OUTPUT', @Value=@Digest OUTPUT;
        IF @Digest IS NULL OR LOWER(CONVERT(VARCHAR(64), @Digest, 2)) <> LOWER(@Expected)
            THROW 52108, 'Result SHA-256 mismatch: do not mix or edit deliveries.', 1;
        FETCH NEXT FROM VerifyFiles INTO @File, @Expected;
    END;
    CLOSE VerifyFiles;
    DEALLOCATE VerifyFiles;
    SET @SQL = N'BULK INSERT #R2 FROM ''' + REPLACE(@MLFolder + N'clustering_algorithm_comparison.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #R2) <> (SELECT [RowCount] FROM #Files WHERE FileName=N'clustering_algorithm_comparison.csv')
        THROW 52109, 'CSV row count mismatch: clustering_algorithm_comparison.csv.', 1;
    IF EXISTS (SELECT [Algorithm], [Parameters] FROM #R2 GROUP BY [Algorithm], [Parameters] HAVING COUNT_BIG(*) > 1)
        THROW 52110, 'Duplicate grain: clustering_algorithm_comparison.csv.', 1;
    IF OBJECT_ID(N'gold.MLClusteringAlgorithmComparison', N'U') IS NULL
    CREATE TABLE gold.MLClusteringAlgorithmComparison (
    [Algorithm] NVARCHAR(40) NOT NULL,
    [Parameters] NVARCHAR(100) NOT NULL,
    [Groups] INT NOT NULL,
    [AssignedCountries] INT NOT NULL,
    [NoiseCountries] INT NOT NULL,
    [Silhouette] DECIMAL(28,10) NULL,
    [ARIWithKMeans] DECIMAL(28,10) NOT NULL,
    CONSTRAINT PK_MLClusteringAlgorithmComparison PRIMARY KEY ([Algorithm], [Parameters])
    );
    SET @SQL = N'BULK INSERT #R3 FROM ''' + REPLACE(@MLFolder + N'clustering_features.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #R3) <> (SELECT [RowCount] FROM #Files WHERE FileName=N'clustering_features.csv')
        THROW 52109, 'CSV row count mismatch: clustering_features.csv.', 1;
    IF EXISTS (SELECT [ISO3] FROM #R3 GROUP BY [ISO3] HAVING COUNT_BIG(*) > 1)
        THROW 52110, 'Duplicate grain: clustering_features.csv.', 1;
    IF EXISTS (SELECT 1 FROM #R3 r WHERE NOT EXISTS (SELECT 1 FROM gold.DimCountry c WHERE c.ISO3=r.ISO3 AND c.EntityType='Country'))
        THROW 52111, 'Unmatched country ISO3: clustering_features.csv.', 1;
    IF OBJECT_ID(N'gold.MLClusterFeatures', N'U') IS NULL
    CREATE TABLE gold.MLClusterFeatures (
    [ISO3] CHAR(3) NOT NULL,
    [CountryName] NVARCHAR(160) NOT NULL,
    [CO2PerPerson] DECIMAL(28,10) NOT NULL,
    [CO2PerGDP] DECIMAL(28,10) NOT NULL,
    [Growth2013To2023Pct] DECIMAL(28,10) NOT NULL,
    [RenewablesElectricityPct] DECIMAL(28,10) NOT NULL,
    [NDGainScore] DECIMAL(28,10) NOT NULL,
    [ElectricityAccessPct] DECIMAL(28,10) NOT NULL,
    [WarmingCPerDecade] DECIMAL(28,10) NOT NULL,
    [ClusterID] INT NOT NULL,
    [ClusterName] NVARCHAR(160) NOT NULL,
    CONSTRAINT PK_MLClusterFeatures PRIMARY KEY ([ISO3])
    );
    SET @SQL = N'BULK INSERT #R4 FROM ''' + REPLACE(@MLFolder + N'cluster_exclusions.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #R4) <> (SELECT [RowCount] FROM #Files WHERE FileName=N'cluster_exclusions.csv')
        THROW 52109, 'CSV row count mismatch: cluster_exclusions.csv.', 1;
    IF EXISTS (SELECT [ISO3] FROM #R4 GROUP BY [ISO3] HAVING COUNT_BIG(*) > 1)
        THROW 52110, 'Duplicate grain: cluster_exclusions.csv.', 1;
    IF EXISTS (SELECT 1 FROM #R4 r WHERE NOT EXISTS (SELECT 1 FROM gold.DimCountry c WHERE c.ISO3=r.ISO3 AND c.EntityType='Country'))
        THROW 52111, 'Unmatched country ISO3: cluster_exclusions.csv.', 1;
    IF OBJECT_ID(N'gold.MLClusterExclusions', N'U') IS NULL
    CREATE TABLE gold.MLClusterExclusions (
    [ISO3] CHAR(3) NOT NULL,
    [CountryName] NVARCHAR(160) NOT NULL,
    [MissingOrInvalidInputs] NVARCHAR(1000) NOT NULL,
    CONSTRAINT PK_MLClusterExclusions PRIMARY KEY ([ISO3])
    );
    SET @SQL = N'BULK INSERT #R5 FROM ''' + REPLACE(@MLFolder + N'cluster_profiles.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #R5) <> (SELECT [RowCount] FROM #Files WHERE FileName=N'cluster_profiles.csv')
        THROW 52109, 'CSV row count mismatch: cluster_profiles.csv.', 1;
    IF EXISTS (SELECT [ClusterID] FROM #R5 GROUP BY [ClusterID] HAVING COUNT_BIG(*) > 1)
        THROW 52110, 'Duplicate grain: cluster_profiles.csv.', 1;
    IF OBJECT_ID(N'gold.MLClusterProfiles', N'U') IS NULL
    CREATE TABLE gold.MLClusterProfiles (
    [ClusterID] INT NOT NULL,
    [ClusterName] NVARCHAR(160) NOT NULL,
    [Countries] INT NOT NULL,
    [CO2PerPerson] DECIMAL(28,10) NOT NULL,
    [CO2PerGDP] DECIMAL(28,10) NOT NULL,
    [Growth2013To2023Pct] DECIMAL(28,10) NOT NULL,
    [RenewablesElectricityPct] DECIMAL(28,10) NOT NULL,
    [NDGainScore] DECIMAL(28,10) NOT NULL,
    [ElectricityAccessPct] DECIMAL(28,10) NOT NULL,
    [WarmingCPerDecade] DECIMAL(28,10) NOT NULL,
    CONSTRAINT PK_MLClusterProfiles PRIMARY KEY ([ClusterID])
    );
    SET @SQL = N'BULK INSERT #R6 FROM ''' + REPLACE(@MLFolder + N'cluster_selection.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #R6) <> (SELECT [RowCount] FROM #Files WHERE FileName=N'cluster_selection.csv')
        THROW 52109, 'CSV row count mismatch: cluster_selection.csv.', 1;
    IF EXISTS (SELECT [K] FROM #R6 GROUP BY [K] HAVING COUNT_BIG(*) > 1)
        THROW 52110, 'Duplicate grain: cluster_selection.csv.', 1;
    IF OBJECT_ID(N'gold.MLClusterSelection', N'U') IS NULL
    CREATE TABLE gold.MLClusterSelection (
    [K] INT NOT NULL,
    [Silhouette] DECIMAL(28,10) NULL,
    [MeanARI] DECIMAL(28,10) NOT NULL,
    [MinARI] DECIMAL(28,10) NOT NULL,
    [SmallestCluster] INT NOT NULL,
    CONSTRAINT PK_MLClusterSelection PRIMARY KEY ([K])
    );
    SET @SQL = N'BULK INSERT #R7 FROM ''' + REPLACE(@MLFolder + N'data_coverage.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #R7) <> (SELECT [RowCount] FROM #Files WHERE FileName=N'data_coverage.csv')
        THROW 52109, 'CSV row count mismatch: data_coverage.csv.', 1;
    IF EXISTS (SELECT [Metric] FROM #R7 GROUP BY [Metric] HAVING COUNT_BIG(*) > 1)
        THROW 52110, 'Duplicate grain: data_coverage.csv.', 1;
    IF OBJECT_ID(N'gold.MLDataCoverage', N'U') IS NULL
    CREATE TABLE gold.MLDataCoverage (
    [Metric] NVARCHAR(80) NOT NULL,
    [MissingRows] INT NOT NULL,
    [MissingPct] DECIMAL(28,10) NOT NULL,
    [FirstValidYear] DECIMAL(28,10) NULL,
    [LastValidYear] DECIMAL(28,10) NULL,
    CONSTRAINT PK_MLDataCoverage PRIMARY KEY ([Metric])
    );
    SET @SQL = N'BULK INSERT #R16 FROM ''' + REPLACE(@MLFolder + N'ml_cluster_assignment.csv', N'''', N'''''') + N''' WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0d0a'', CODEPAGE=''65001'', KEEPNULLS, MAXERRORS=0);';
    EXEC sys.sp_executesql @SQL;
    IF (SELECT COUNT_BIG(*) FROM #R16) <> (SELECT [RowCount] FROM #Files WHERE FileName=N'ml_cluster_assignment.csv')
        THROW 52109, 'CSV row count mismatch: ml_cluster_assignment.csv.', 1;
    IF EXISTS (SELECT [ISO3] FROM #R16 GROUP BY [ISO3] HAVING COUNT_BIG(*) > 1)
        THROW 52110, 'Duplicate grain: ml_cluster_assignment.csv.', 1;
    IF EXISTS (SELECT 1 FROM #R16 r WHERE NOT EXISTS (SELECT 1 FROM gold.DimCountry c WHERE c.ISO3=r.ISO3 AND c.EntityType='Country'))
        THROW 52111, 'Unmatched country ISO3: ml_cluster_assignment.csv.', 1;
    IF EXISTS (SELECT 1 FROM #R16 WHERE ModelVersion <> @Version) THROW 52113, 'Mixed model versions.', 1;
    IF OBJECT_ID(N'gold.MLClusterAssignment', N'U') IS NULL
    CREATE TABLE gold.MLClusterAssignment (
    [ISO3] CHAR(3) NOT NULL,
    [ClusterID] INT NOT NULL,
    [ClusterName] NVARCHAR(160) NOT NULL,
    [ModelVersion] VARCHAR(64) NOT NULL,
    CONSTRAINT PK_MLClusterAssignment PRIMARY KEY ([ISO3])
    );

    IF (SELECT COUNT_BIG(*) FROM #R16) = 0
        THROW 52114, 'Required results are empty.', 1;
    IF EXISTS (SELECT 1 FROM #R16 WHERE ClusterID NOT BETWEEN 1 AND 4)
        OR (SELECT COUNT(DISTINCT ClusterID) FROM #R16) <> 4
        THROW 52115, 'Invalid cluster IDs.', 1;
    IF EXISTS (SELECT ISO3 FROM #R16 INTERSECT SELECT ISO3 FROM #R4)
        OR (SELECT COUNT_BIG(*) FROM #R16) + (SELECT COUNT_BIG(*) FROM #R4)
            <> (SELECT InputCountries FROM #Run)
        THROW 52116, 'Cluster coverage does not reconcile.', 1;

    IF OBJECT_ID(N'gold.MLRunMetadata', N'U') IS NULL
    CREATE TABLE gold.MLRunMetadata (
    [RunID] VARCHAR(40) NOT NULL,
    [SourceMode] VARCHAR(12) NOT NULL,
    [SnapshotUTC] DATETIME2(0) NOT NULL,
    [SnapshotSHA256] CHAR(64) NOT NULL,
    [NDGainSHA256] CHAR(64) NOT NULL,
    [InputRows] BIGINT NOT NULL,
    [InputCountries] INT NOT NULL,
    [FirstYear] SMALLINT NOT NULL,
    [LastYear] SMALLINT NOT NULL,
    [ProfileYear] SMALLINT NOT NULL,
    [ModelVersion] VARCHAR(64) NOT NULL,
    [ManifestSHA256] CHAR(64) NOT NULL,
    [FilesSHA256] CHAR(64) NOT NULL,
    [ExpectedFiles] INT NOT NULL,
        LoadedAtUTC DATETIME2(0) NOT NULL CONSTRAINT DF_MLRun_LoadedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_MLRunMetadata PRIMARY KEY (RunID)
    );
    IF OBJECT_ID(N'gold.MLFileAudit', N'U') IS NULL
    CREATE TABLE gold.MLFileAudit (
        FileName NVARCHAR(200) NOT NULL PRIMARY KEY, [RowCount] BIGINT NOT NULL, SHA256 CHAR(64) NOT NULL
    );
    TRUNCATE TABLE gold.MLClusteringAlgorithmComparison;
    INSERT INTO gold.MLClusteringAlgorithmComparison ([Algorithm], [Parameters], [Groups], [AssignedCountries], [NoiseCountries], [Silhouette], [ARIWithKMeans]) SELECT [Algorithm], [Parameters], [Groups], [AssignedCountries], [NoiseCountries], [Silhouette], [ARIWithKMeans] FROM #R2;
    TRUNCATE TABLE gold.MLClusterFeatures;
    INSERT INTO gold.MLClusterFeatures ([ISO3], [CountryName], [CO2PerPerson], [CO2PerGDP], [Growth2013To2023Pct], [RenewablesElectricityPct], [NDGainScore], [ElectricityAccessPct], [WarmingCPerDecade], [ClusterID], [ClusterName]) SELECT [ISO3], [CountryName], [CO2PerPerson], [CO2PerGDP], [Growth2013To2023Pct], [RenewablesElectricityPct], [NDGainScore], [ElectricityAccessPct], [WarmingCPerDecade], [ClusterID], [ClusterName] FROM #R3;
    TRUNCATE TABLE gold.MLClusterExclusions;
    INSERT INTO gold.MLClusterExclusions ([ISO3], [CountryName], [MissingOrInvalidInputs]) SELECT [ISO3], [CountryName], [MissingOrInvalidInputs] FROM #R4;
    TRUNCATE TABLE gold.MLClusterProfiles;
    INSERT INTO gold.MLClusterProfiles ([ClusterID], [ClusterName], [Countries], [CO2PerPerson], [CO2PerGDP], [Growth2013To2023Pct], [RenewablesElectricityPct], [NDGainScore], [ElectricityAccessPct], [WarmingCPerDecade]) SELECT [ClusterID], [ClusterName], [Countries], [CO2PerPerson], [CO2PerGDP], [Growth2013To2023Pct], [RenewablesElectricityPct], [NDGainScore], [ElectricityAccessPct], [WarmingCPerDecade] FROM #R5;
    TRUNCATE TABLE gold.MLClusterSelection;
    INSERT INTO gold.MLClusterSelection ([K], [Silhouette], [MeanARI], [MinARI], [SmallestCluster]) SELECT [K], [Silhouette], [MeanARI], [MinARI], [SmallestCluster] FROM #R6;
    TRUNCATE TABLE gold.MLDataCoverage;
    INSERT INTO gold.MLDataCoverage ([Metric], [MissingRows], [MissingPct], [FirstValidYear], [LastValidYear]) SELECT [Metric], [MissingRows], [MissingPct], [FirstValidYear], [LastValidYear] FROM #R7;
    TRUNCATE TABLE gold.MLClusterAssignment;
    INSERT INTO gold.MLClusterAssignment ([ISO3], [ClusterID], [ClusterName], [ModelVersion]) SELECT [ISO3], [ClusterID], [ClusterName], [ModelVersion] FROM #R16;
    TRUNCATE TABLE gold.MLRunMetadata;
    INSERT INTO gold.MLRunMetadata ([RunID], [SourceMode], [SnapshotUTC], [SnapshotSHA256], [NDGainSHA256], [InputRows], [InputCountries], [FirstYear], [LastYear], [ProfileYear], [ModelVersion], [ManifestSHA256], [FilesSHA256], [ExpectedFiles]) SELECT [RunID], [SourceMode], [SnapshotUTC], [SnapshotSHA256], [NDGainSHA256], [InputRows], [InputCountries], [FirstYear], [LastYear], [ProfileYear], [ModelVersion], [ManifestSHA256], [FilesSHA256], [ExpectedFiles] FROM #Run;
    TRUNCATE TABLE gold.MLFileAudit;
    INSERT INTO gold.MLFileAudit (FileName, [RowCount], SHA256) SELECT FileName, [RowCount], SHA256 FROM #Files;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF CURSOR_STATUS('local', 'VerifyFiles') >= 0 CLOSE VerifyFiles;
    IF CURSOR_STATUS('local', 'VerifyFiles') >= -1 DEALLOCATE VerifyFiles;
    THROW;
END CATCH;

SELECT * FROM gold.MLRunMetadata;
SELECT * FROM gold.MLFileAudit ORDER BY FileName;
SELECT ISO3, COUNT_BIG(*) AS DuplicateRows FROM gold.MLClusterAssignment GROUP BY ISO3 HAVING COUNT_BIG(*) > 1;
SELECT a.ISO3 FROM gold.MLClusterAssignment a
WHERE NOT EXISTS (SELECT 1 FROM gold.DimCountry c WHERE c.ISO3=a.ISO3 AND c.EntityType='Country');
SELECT * FROM gold.MLClusterAssignment WHERE ClusterID IS NULL;
SELECT 'MLClusterAssignment' AS TableName, COUNT_BIG(*) AS RowsLoaded FROM gold.MLClusterAssignment;
