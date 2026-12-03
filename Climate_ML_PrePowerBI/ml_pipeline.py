"""Run-scoped input integrity, extraction, and model-output validation.

No model training runs on import. All CSVs use UTF-8 BOM and Windows CRLF.
"""
from __future__ import annotations

from contextlib import closing
from datetime import datetime, timezone
import csv
import hashlib
import importlib.metadata as metadata
import json
import os
from pathlib import Path
import re
import shutil
import uuid

import numpy as np
import pandas as pd

CONTRACT_VERSION = "ml-country-year-v2"
MODEL_VERSION = "climate-ml-v2"
COLUMNS = ["ISO3", "CountryName", "YearKey", "Population", "GDP2021PPP",
           "TerritorialCO2Mt", "ElectricityGenerationTWh", "RenewablesElectricityPct",
           "ElectricityAccessPct", "TemperatureAnomalyC", "NDGainScore"]
LIBRARIES = ["numpy", "pandas", "matplotlib", "scipy", "scikit-learn", "statsmodels"]
NOTEBOOKS = {
    "00_EDA_Insights.ipynb": ["data_coverage.csv"],
    "01_Country_Clustering.ipynb": ["ml_cluster_assignment.csv", "cluster_profiles.csv",
        "cluster_exclusions.csv", "cluster_selection.csv", "clustering_algorithm_comparison.csv",
        "clustering_features.csv"],
    "02_Country_Driver_Model.ipynb": ["ml_driver_coefficients.csv", "driver_intervals.csv",
        "driver_scenarios.csv", "driver_sensitivity.csv", "driver_diagnostics.csv"],
    "03_CO2_Growth_Anomalies.ipynb": ["ml_anomaly.csv", "anomaly_review.csv",
        "growth_time_split.csv", "growth_test_metrics.csv", "growth_error_by_emitter_size.csv",
        "anomaly_thresholds.csv"],
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def utc_now():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def sha256(path):
    h = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def source_hashes(root):
    """Ignore notebook outputs so opening/saving a notebook doesn't change its code identity."""
    root = Path(root)
    result = {}
    for name in NOTEBOOKS:
        nb = json.loads((root / name).read_text(encoding="utf-8"))
        material = [[c["cell_type"], "".join(c.get("source", []))] for c in nb["cells"]]
        result[name] = hashlib.sha256(json.dumps(material, ensure_ascii=False).encode()).hexdigest()
    for name in ["ml_pipeline.py", "csv_contracts.py", "sql/00_Create_ML_View.sql"]:
        result[name] = sha256(root / name)
    return result


def runtime_versions():
    return {name: metadata.version(name) for name in LIBRARIES}


def write_json(path, obj, exclusive=False):
    path = Path(path)
    with path.open("x" if exclusive else "w", encoding="utf-8", newline="\n") as stream:
        json.dump(obj, stream, ensure_ascii=False, indent=2, allow_nan=False)
        stream.write("\n")


def write_csv(frame, path):
    frame.to_csv(path, index=False, encoding="utf-8-sig", lineterminator="\r\n",
                 float_format="%.8f", na_rep="")


def inspect_csv(path):
    path = Path(path)
    raw = path.read_bytes()
    require(raw.startswith(b"\xef\xbb\xbf"), f"Missing UTF-8 BOM: {path.name}")
    require(raw.count(b"\n") == raw.count(b"\r\n") == raw.count(b"\r"),
            f"Unexpected CSV line endings: {path.name}")
    with path.open(encoding="utf-8-sig", newline="") as stream:
        rows = list(csv.reader(stream, strict=True))
    require(bool(rows), f"Empty CSV: {path.name}")
    require(len(set(rows[0])) == len(rows[0]), f"Duplicate columns: {path.name}")
    require(all(len(row) == len(rows[0]) for row in rows[1:]), f"CSV shape mismatch: {path.name}")
    return {"sha256": sha256(path), "rows": len(rows) - 1, "columns": rows[0]}


def validate_panel(panel):
    panel = panel.copy()
    require(panel.columns.tolist() == COLUMNS, "The 11-column input contract has changed.")
    require(not panel.empty, "The input dataset is empty.")
    require(panel["ISO3"].notna().all(), "NULL ISO3.")
    panel["ISO3"] = panel["ISO3"].astype(str).str.strip().str.upper()
    require(panel["ISO3"].str.fullmatch(r"[A-Z]{3}").all(), "Invalid ISO3.")
    require(panel["CountryName"].notna().all(), "NULL CountryName.")
    require(panel["CountryName"].astype(str).str.strip().ne("").all(), "Empty CountryName.")
    for col in COLUMNS[2:]:
        panel[col] = pd.to_numeric(panel[col], errors="raise")
        require(np.isfinite(panel[col].dropna().astype(float)).all(), f"Non-finite {col}.")
    require(panel.YearKey.notna().all(), "Missing YearKey.")
    require(panel.YearKey.between(1990, 9999).all() and panel.YearKey.mod(1).eq(0).all(),
            "Invalid YearKey.")
    panel["YearKey"] = panel.YearKey.astype(int)
    require(not panel.duplicated(["ISO3", "YearKey"]).any(), "Duplicate ISO3 + YearKey.")
    require(panel.groupby("ISO3")["CountryName"].nunique().le(1).all(), "Ambiguous country names.")
    for col in ["Population", "GDP2021PPP", "TerritorialCO2Mt", "ElectricityGenerationTWh"]:
        require(panel[col].dropna().ge(0).all(), f"Negative {col}.")
    for col in ["RenewablesElectricityPct", "ElectricityAccessPct", "NDGainScore"]:
        require(panel[col].dropna().between(0, 100).all(), f"Out-of-range {col}.")
    # The current models deliberately use fixed, documented history windows.
    require(set(range(2005, 2024)).issubset(set(panel.YearKey)), "Required 2005-2023 years missing.")
    return panel.sort_values(["ISO3", "YearKey"]).reset_index(drop=True)


def sql_extract(config):
    """Read committed Gold input in one SERIALIZABLE transaction. Run after 04 finishes."""
    import pyodbc

    require(config["database"] == "ClimateWarehouse_dw", "Unexpected database in config.json.")
    require(config["driver"] in pyodbc.drivers(), "Install the configured Microsoft ODBC driver.")
    query = ("SELECT " + ", ".join(f"[{c}]" for c in COLUMNS)
             + " FROM gold.vw_ML_CountryYear ORDER BY ISO3, YearKey;")
    connection_string = (
        f"DRIVER={{{config['driver']}}};SERVER={config['server']};"
        "DATABASE=ClimateWarehouse_dw;Trusted_Connection=yes;Encrypt=yes;"
        f"TrustServerCertificate={'yes' if config.get('trust_server_certificate', True) else 'no'};"
    )
    with closing(pyodbc.connect(connection_string, timeout=15, autocommit=False)) as connection:
        try:
            # pyodbc configures statement timeouts on the connection, before cursor creation.
            connection.timeout = 120
            with closing(connection.cursor()) as cursor:
                cursor.execute("SET TRANSACTION ISOLATION LEVEL SERIALIZABLE; SET LOCK_TIMEOUT 60000;")
                cursor.execute("SELECT DB_NAME(), CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')), "
                               "CONVERT(nvarchar(128), SERVERPROPERTY('ProductVersion')), "
                               "OBJECT_DEFINITION(OBJECT_ID(N'gold.vw_ML_CountryYear'));")
                database, server, version, definition = cursor.fetchone()
                require(database == "ClimateWarehouse_dw", "Wrong database connection.")
                require(definition is not None, "Create the view and grant VIEW DEFINITION permission.")
                cursor.execute(query)
                panel = pd.DataFrame.from_records([tuple(row) for row in cursor.fetchall()],
                                                  columns=[item[0] for item in cursor.description])
            connection.commit()
        except Exception:
            connection.rollback()
            raise
    return panel, {"source_mode": "sql", "server": server, "database": database,
                   "sql_server_version": version, "view": "gold.vw_ML_CountryYear",
                   "view_definition_sha256": hashlib.sha256(definition.encode("utf-8")).hexdigest(),
                   "query": query, "isolation": "SERIALIZABLE"}


def create_run(root, source_mode="sql"):
    root = Path(root).resolve()
    start = utc_now()
    if source_mode == "sql":
        config = json.loads((root / "config.json").read_text())
        panel, source = sql_extract(config)
    elif source_mode == "reference":
        # This path is only for offline testing, and SQL publishing explicitly rejects it.
        original = json.loads((root / "reference/provenance.json").read_text())
        path = root / "reference/country_year_snapshot.csv"
        require(sha256(path) == original["snapshot_sha256"], "Reference input hash mismatch.")
        panel = pd.read_csv(path, encoding="utf-8-sig")
        source = {"source_mode": "reference", "source": original["source"],
                  "original_provenance": original}
    else:
        raise ValueError("source_mode must be sql or reference.")
    panel = validate_panel(panel)
    ndgain = root / "reference/ndgain_score.csv"
    reference_meta = json.loads((root / "reference/provenance.json").read_text())
    require(sha256(ndgain) == reference_meta["ndgain_file_sha256"], "ND-GAIN reference hash mismatch.")
    run_id = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ_") + uuid.uuid4().hex[:8]
    run = root / "runs" / run_id
    (run / "data").mkdir(parents=True, exist_ok=False)
    (run / "results/figures").mkdir(parents=True)
    (run / "receipts").mkdir()
    path = run / "data/country_year_snapshot.csv"
    write_csv(panel, path)
    shutil.copyfile(ndgain, run / "data/ndgain_score.csv")
    versions = runtime_versions()
    write_json(run / "data/runtime_versions.json", versions, exclusive=True)
    provenance = {
        **source, "RunID": run_id, "contract_version": CONTRACT_VERSION,
        "model_version": MODEL_VERSION, "extraction_started_utc": start,
        "extracted_at_utc": utc_now(), "rows": len(panel), "countries": panel.ISO3.nunique(),
        "years": [int(panel.YearKey.min()), int(panel.YearKey.max())],
        "snapshot_sha256": sha256(path), "ndgain_file_sha256": sha256(run / "data/ndgain_score.csv"),
        "ndgain_source": reference_meta["ndgain_source"], "random_seeds": {"clustering": 42},
        "runtime_versions": versions, "code_hashes": source_hashes(root),
        "analysis_windows": {"profiles": 2023, "co2_growth": [2013, 2023],
                             "warming": [2005, 2023], "driver": [1990, 2024],
                             "validation": [2018, 2019], "test": [2020, 2024]},
        "missing_policy": "Preserve missing; model-specific complete cases. ND-GAIN fallback is frozen.",
        "baseline_reference_counts": {"rows": 7019, "countries": 195},
    }
    write_json(run / "data/provenance.json", provenance, exclusive=True)
    write_json(run / "input_manifest.json", {
        "RunID": run_id, "files": {p.name: sha256(p) for p in sorted((run / "data").iterdir())}
    }, exclusive=True)
    # A new run never overwrites earlier input files. This pointer selects the working run only.
    pointer_tmp = root / ("active_run_" + uuid.uuid4().hex + ".tmp")
    write_json(pointer_tmp, {"RunID": run_id}, exclusive=True)
    os.replace(pointer_tmp, root / "active_run.json")
    print(f"Created {source_mode} run {run_id}: {len(panel):,} rows, {panel.ISO3.nunique()} countries")
    print(f"Input SHA-256: {provenance['snapshot_sha256']}")
    return run_id


def resolve_run(root, run_id=None):
    root = Path(root).resolve()
    if run_id is None:
        run_id = json.loads((root / "active_run.json").read_text())["RunID"]
    require(re.fullmatch(r"[0-9]{8}T[0-9]{6}Z_[a-f0-9]{8}", str(run_id)) is not None, "Invalid RunID.")
    run = root / "runs" / run_id
    require(run.is_dir(), "Run folder not found. Run 00_Extract_Snapshot.ipynb first.")
    return run


def verify_inputs(root, run_id=None):
    root = Path(root).resolve()
    run = resolve_run(root, run_id)
    manifest = json.loads((run / "input_manifest.json").read_text())
    require(manifest["RunID"] == run.name, "Input RunID mismatch.")
    require(set(manifest["files"]) == {"country_year_snapshot.csv", "ndgain_score.csv",
                                       "provenance.json", "runtime_versions.json"}, "Unexpected input manifest.")
    for name, digest in manifest["files"].items():
        require(sha256(run / "data" / name) == digest, f"Input modified: {name}. Create a new run.")
    meta = json.loads((run / "data/provenance.json").read_text())
    require(meta["RunID"] == run.name and meta["model_version"] == MODEL_VERSION, "Run version mismatch.")
    require(meta["snapshot_sha256"] == manifest["files"]["country_year_snapshot.csv"], "Snapshot hash mismatch.")
    require(meta["ndgain_file_sha256"] == manifest["files"]["ndgain_score.csv"], "ND-GAIN hash mismatch.")
    require(meta["code_hashes"] == source_hashes(root), "Notebook/helper code changed. Extract a new run.")
    require(meta["runtime_versions"] == runtime_versions(), "Library versions changed. Extract a new run.")
    return run, meta


def load_run_inputs(root, run_id=None):
    run, meta = verify_inputs(root, run_id)
    require(not (run / "output_manifest.json").exists(),
            "This run is finalized. Extract a new run before rerunning model notebooks.")
    panel = validate_panel(pd.read_csv(run / "data/country_year_snapshot.csv", encoding="utf-8-sig"))
    require(len(panel) == meta["rows"] and panel.ISO3.nunique() == meta["countries"], "Scope mismatch.")
    print(f"RunID: {run.name} | source: {meta['source_mode']} | extracted: {meta['extracted_at_utc']}")
    print(f"{len(panel):,} country-years | {panel.ISO3.nunique()} countries | "
          f"{panel.YearKey.min()}-{panel.YearKey.max()}")
    return panel, run, meta


def finish_notebook(root, run_id, notebook):
    require(notebook in NOTEBOOKS, "Unknown notebook.")
    run, meta = verify_inputs(root, run_id)
    require(not (run / "output_manifest.json").exists(), "This run is finalized. Extract a new run to rerun models.")
    records = {name: inspect_csv(run / "results" / name) for name in NOTEBOOKS[notebook]}
    write_json(run / "receipts" / (notebook + ".json"), {
        "RunID": run.name, "notebook": notebook, "model_version": MODEL_VERSION,
        "snapshot_sha256": meta["snapshot_sha256"], "completed_at_utc": utc_now(), "files": records,
    })
    print(f"Verified outputs for {notebook} | RunID {run.name}")


def validate_results(root, run_id=None):
    run, meta = verify_inputs(root, run_id)
    records = {}
    for notebook, expected in NOTEBOOKS.items():
        path = run / "receipts" / (notebook + ".json")
        require(path.is_file(), f"Run {notebook} to completion first.")
        receipt = json.loads(path.read_text())
        require(receipt["RunID"] == run.name and receipt["snapshot_sha256"] == meta["snapshot_sha256"],
                "Mixed-run notebook receipt.")
        require(receipt["model_version"] == MODEL_VERSION and set(receipt["files"]) == set(expected),
                "Unexpected receipt contract.")
        for name in expected:
            actual = inspect_csv(run / "results" / name)
            require(actual == receipt["files"][name], f"Output modified or from a different run: {name}")
            records[name] = actual
    tables = {name: pd.read_csv(run / "results" / name, encoding="utf-8-sig") for name in records}
    from csv_contracts import CONTRACTS
    require(set(tables) == set(CONTRACTS), "Unexpected result-file set.")
    for name, table in tables.items():
        spec = CONTRACTS[name]
        require(table.columns.tolist() == [c[0] for c in spec["columns"]], f"Column contract changed: {name}")
        require(not table.duplicated(spec["keys"]).any(), f"Duplicate output grain: {name}")
        for col, _, nullable in spec["columns"]:
            if not nullable:
                require(table[col].notna().all(), f"Missing required output: {name}.{col}")
        for col in table.select_dtypes(include="number"):
            require(np.isfinite(table[col].dropna()).all(), f"Non-finite result: {name}.{col}")
    panel = pd.read_csv(run / "data/country_year_snapshot.csv")
    countries = set(panel.ISO3)
    keys = set(map(tuple, panel[["ISO3", "YearKey"]].to_numpy()))
    for name, table in tables.items():
        if "ISO3" in table:
            require(set(table.ISO3) <= countries, f"Unknown country in {name}")
        if "ISO3" in table and "YearKey" in table:
            require(set(map(tuple, table[["ISO3", "YearKey"]].to_numpy())) <= keys,
                    f"Unknown country-year in {name}")
    assignment = tables["ml_cluster_assignment.csv"]
    exclusion = tables["cluster_exclusions.csv"]
    features = tables["clustering_features.csv"]
    require(set(assignment.ISO3).isdisjoint(set(exclusion.ISO3)) and
            set(assignment.ISO3) | set(exclusion.ISO3) == countries, "Cluster coverage does not reconcile.")
    require(set(assignment.ClusterID) == {1, 2, 3, 4}, "Expected four cluster IDs.")
    require(set(features.ISO3) == set(assignment.ISO3), "Cluster feature coverage mismatch.")
    merged = assignment.merge(features, on="ISO3", suffixes=("_a", "_f"), validate="one_to_one")
    require(merged.ClusterID_a.eq(merged.ClusterID_f).all() and
            merged.ClusterName_a.eq(merged.ClusterName_f).all(), "Cluster assignment/features mismatch.")
    profile = tables["cluster_profiles.csv"]
    require(assignment.groupby("ClusterID").size().to_dict() == profile.set_index("ClusterID").Countries.to_dict(),
            "Cluster sizes do not reconcile.")
    for col in [c for c in features if c not in ["ISO3", "CountryName", "ClusterID", "ClusterName"]]:
        actual = features.groupby("ClusterID")[col].median().sort_index()
        reported = profile.set_index("ClusterID")[col].sort_index()
        require(np.allclose(actual, reported, atol=2e-8, rtol=1e-7), f"Median profile mismatch: {col}")
    coefficients = tables["ml_driver_coefficients.csv"]
    require(set(coefficients.DriverName) == {"LogGDPPerCapita", "RenewablesSharePct", "LogElectricityPerCapita"},
            "Driver contract mismatch.")
    require(coefficients.StdError.ge(0).all(), "Negative standard error.")
    intervals = tables["driver_intervals.csv"].set_index("DriverName")
    require(np.allclose(coefficients.set_index("DriverName").loc[intervals.index, "Coefficient"],
                        intervals.Coefficient), "Driver coefficient mismatch.")
    require(intervals.CI95Low.le(intervals.Coefficient).all() and
            intervals.Coefficient.le(intervals.CI95High).all(), "Invalid coefficient interval.")
    anomaly = tables["ml_anomaly.csv"]
    review = tables["anomaly_review.csv"]
    require(anomaly.IsAnomaly.isin([0, 1]).all(), "Invalid anomaly flag.")
    require(review.PriorCO2Mt.gt(0).all() and review.TerritorialCO2Mt.ge(0).all(), "Invalid growth denominator.")
    require(np.allclose(review.ActualGrowth, 100 * (review.TerritorialCO2Mt / review.PriorCO2Mt - 1),
                        atol=2e-6, rtol=1e-7), "Actual growth does not reconcile.")
    expected_flag = (review.ActualGrowth - review.ExpectedGrowth).abs() > review.Threshold_pp
    require(expected_flag.astype(int).eq(review.IsAnomaly).all(), "Anomaly flag mismatch.")
    a = anomaly.sort_values(["ISO3", "YearKey"]).reset_index(drop=True)
    b = review[a.columns].sort_values(["ISO3", "YearKey"]).reset_index(drop=True)
    require(a.equals(b), "Anomaly CSV and review table disagree.")
    for name in ["ml_cluster_assignment.csv", "ml_driver_coefficients.csv", "ml_anomaly.csv"]:
        require(tables[name].ModelVersion.eq(MODEL_VERSION).all(), "Mixed model versions.")
    return run, meta, records, tables


def finalize_run(root, run_id=None):
    root = Path(root).resolve()
    run, meta, records, tables = validate_results(root, run_id)
    manifest = {"RunID": run.name, "source_mode": meta["source_mode"], "model_version": MODEL_VERSION,
                "snapshot_sha256": meta["snapshot_sha256"], "files": records,
                "validated_at_utc": utc_now()}
    manifest_path = run / "output_manifest.json"
    if manifest_path.exists():
        existing = json.loads(manifest_path.read_text())
        require(existing["files"] == records and existing["RunID"] == run.name, "Finalized results changed.")
        delivery = run / "delivery"
        require(delivery.is_dir(), "Finalized delivery is missing.")
        for name, record in existing["files"].items():
            require(sha256(delivery / name) == record["sha256"], f"Delivery modified: {name}")
        for name, digest in existing["delivery_metadata"].items():
            require(sha256(delivery / name) == digest, f"Delivery metadata modified: {name}")
        print(f"Already finalized and verified: {delivery}")
        return delivery
    # Prepare privately, and expose the delivery only after every file is written and verified.
    temp = run / (".delivery_" + uuid.uuid4().hex)
    temp.mkdir()
    try:
        for name in records:
            shutil.copyfile(run / "results" / name, temp / name)
        file_rows = pd.DataFrame([{"FileName": name, "RowCount": item["rows"], "SHA256": item["sha256"]}
                                  for name, item in sorted(records.items())])
        write_csv(file_rows, temp / "ml_files.csv")
        # SQL Server datetime2 parses this UTC value; the column name retains its time zone.
        stamp = meta["extracted_at_utc"].replace("+00:00", "")
        run_row = pd.DataFrame([{
            "RunID": run.name, "SourceMode": meta["source_mode"], "SnapshotUTC": stamp,
            "SnapshotSHA256": meta["snapshot_sha256"], "NDGainSHA256": meta["ndgain_file_sha256"],
            "InputRows": meta["rows"], "InputCountries": meta["countries"],
            "FirstYear": meta["years"][0], "LastYear": meta["years"][1],
            "ProfileYear": 2023, "ModelVersion": MODEL_VERSION,
            "ManifestSHA256": hashlib.sha256(json.dumps(records, sort_keys=True).encode()).hexdigest(),
            "FilesSHA256": sha256(temp / "ml_files.csv"), "ExpectedFiles": len(records),
        }])
        write_csv(run_row, temp / "ml_run.csv")
        shutil.copyfile(run / "data/provenance.json", temp / "provenance.json")
        for name, record in records.items():
            require(sha256(temp / name) == record["sha256"], "Delivery copy hash mismatch.")
        manifest["delivery_metadata"] = {name: sha256(temp / name)
            for name in ["ml_files.csv", "ml_run.csv", "provenance.json"]}
        delivery = run / "delivery"
        require(not delivery.exists(), "Delivery folder already exists without a final manifest.")
        os.replace(temp, delivery)
        write_json(manifest_path, manifest, exclusive=True)
    except Exception:
        if temp.exists():
            shutil.rmtree(temp)
        raise
    print(f"VALIDATED: {len(records)} result CSVs | RunID {run.name}")
    print(f"SQL delivery folder: {delivery}")
    if meta["source_mode"] != "sql":
        print("REFERENCE TEST ONLY: 05_ML_Load.sql will reject this delivery.")
    print("Change ONE @MLFolder line in sql/05_ML_Load.sql to the delivery folder shown above.")
    return delivery
