/* Read-only post-load checks. Execute after 05_ML_Load.sql. */
USE [ClimateWarehouse_dw];
GO
SET NOCOUNT ON;
IF DB_NAME() <> N'ClimateWarehouse_dw' THROW 52200, 'Wrong database.', 1;
IF OBJECT_ID(N'gold.MLRunMetadata', N'U') IS NULL THROW 52201, 'Run 05_ML_Load.sql first.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLRunMetadata) <> 1 THROW 52202, 'Expected one current ML run.', 1;
IF EXISTS (SELECT 1 FROM gold.MLRunMetadata WHERE SourceMode <> 'sql') THROW 52203, 'Not a SQL-origin run.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLFileAudit) <> 18
    THROW 52205, 'The loaded file-audit set is incomplete.', 1;
SELECT * FROM gold.MLRunMetadata;
SELECT COUNT_BIG(*) AS CurrentGoldInputRows, COUNT(DISTINCT c.ISO3) AS CurrentGoldCountries,
       MIN(f.YearKey) AS FirstYear, MAX(f.YearKey) AS LastYear,
       N'7,019 rows / 195 countries are reference counts, not future hard requirements' AS ReferenceNote
FROM gold.FactCountryYear f JOIN gold.DimCountry c ON c.CountryKey=f.CountryKey
WHERE c.EntityType='Country' AND c.ISO3 IS NOT NULL AND f.YearKey >= 1990;
IF (SELECT COUNT_BIG(*) FROM gold.MLAnomalyReview) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'anomaly_review.csv')
    THROW 52204, 'Loaded row count changed: MLAnomalyReview.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLAnomalyThresholds) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'anomaly_thresholds.csv')
    THROW 52204, 'Loaded row count changed: MLAnomalyThresholds.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLClusteringAlgorithmComparison) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'clustering_algorithm_comparison.csv')
    THROW 52204, 'Loaded row count changed: MLClusteringAlgorithmComparison.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLClusterFeatures) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'clustering_features.csv')
    THROW 52204, 'Loaded row count changed: MLClusterFeatures.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLClusterExclusions) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'cluster_exclusions.csv')
    THROW 52204, 'Loaded row count changed: MLClusterExclusions.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLClusterProfiles) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'cluster_profiles.csv')
    THROW 52204, 'Loaded row count changed: MLClusterProfiles.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLClusterSelection) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'cluster_selection.csv')
    THROW 52204, 'Loaded row count changed: MLClusterSelection.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLDataCoverage) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'data_coverage.csv')
    THROW 52204, 'Loaded row count changed: MLDataCoverage.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLDriverDiagnostics) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'driver_diagnostics.csv')
    THROW 52204, 'Loaded row count changed: MLDriverDiagnostics.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLDriverIntervals) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'driver_intervals.csv')
    THROW 52204, 'Loaded row count changed: MLDriverIntervals.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLDriverScenarios) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'driver_scenarios.csv')
    THROW 52204, 'Loaded row count changed: MLDriverScenarios.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLDriverSensitivity) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'driver_sensitivity.csv')
    THROW 52204, 'Loaded row count changed: MLDriverSensitivity.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLGrowthErrorBySize) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'growth_error_by_emitter_size.csv')
    THROW 52204, 'Loaded row count changed: MLGrowthErrorBySize.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLGrowthTestMetrics) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'growth_test_metrics.csv')
    THROW 52204, 'Loaded row count changed: MLGrowthTestMetrics.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLGrowthTimeSplit) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'growth_time_split.csv')
    THROW 52204, 'Loaded row count changed: MLGrowthTimeSplit.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLAnomaly) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'ml_anomaly.csv')
    THROW 52204, 'Loaded row count changed: MLAnomaly.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLClusterAssignment) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'ml_cluster_assignment.csv')
    THROW 52204, 'Loaded row count changed: MLClusterAssignment.', 1;
IF (SELECT COUNT_BIG(*) FROM gold.MLDriverCoefficients) <> (SELECT [RowCount] FROM gold.MLFileAudit WHERE FileName=N'ml_driver_coefficients.csv')
    THROW 52204, 'Loaded row count changed: MLDriverCoefficients.', 1;
SELECT ISO3, COUNT_BIG(*) AS DuplicateRows FROM gold.MLClusterAssignment GROUP BY ISO3 HAVING COUNT_BIG(*) > 1;
SELECT a.ISO3 FROM gold.MLClusterAssignment a WHERE NOT EXISTS
    (SELECT 1 FROM gold.DimCountry c WHERE c.ISO3=a.ISO3 AND c.EntityType='Country');
SELECT * FROM gold.MLClusterAssignment WHERE ClusterID IS NULL;
SELECT p.ClusterID, p.ClusterName, p.Countries, COUNT(a.ISO3) AS AssignmentRows
FROM gold.MLClusterProfiles p LEFT JOIN gold.MLClusterAssignment a ON a.ClusterID=p.ClusterID
GROUP BY p.ClusterID, p.ClusterName, p.Countries;
SELECT
    [Rule],
    TestMAE_pp,
    TestRMSE_pp,
    TestR2_Growth
FROM gold.MLGrowthTestMetrics;
SELECT SUM(CONVERT(BIGINT, IsAnomaly)) AS FlaggedCountryYears, COUNT_BIG(*) AS EvaluatedCountryYears
FROM gold.MLAnomaly;
SELECT N'Pre-Power-BI SQL checks completed. Review MLRunMetadata for the run and snapshot date.' AS Result;
