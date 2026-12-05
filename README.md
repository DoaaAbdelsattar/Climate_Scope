# 🌍 Climate Scope — Global Warming Analytics

![Climate Scope Infographic](Climate_ML_PrePowerBI/assets/infographic.png.png.png)

## 📌 Project Overview
**Climate Scope** is an end-to-end Data Analytics and Machine Learning project developed under the **Digital Egypt Pioneers Initiative (DEPI) — Professional Data Analysis Track**. It transforms 13 raw global climate CSV datasets into a structured three-layer Data Warehouse, predictive country profiles using Machine Learning, and interactive Power BI dashboards covering global climate indicators from **1998 to 2024**.

---

## 🏗️ Architecture & Data Workflow

![Data Workflow](Climate_ML_PrePowerBI/assets/workflow.png.png)

1. **Data Ingestion & Preprocessing (Python):**
   * Consolidated **13 raw CSV files** covering temperature anomalies, greenhouse gas emissions, sea levels, Arctic ice extent, forest area, and energy/vulnerability metrics.
   * Selected relevant columns, standardized schemas, and combined sources into a unified dataset.
2. **Data Warehouse (Medallion Architecture):**
   * **Bronze Layer:** Raw ingested data.
   * **Silver Layer:** Cleaned, validated, and standardized records.
   * **Gold Layer:** Business-ready analytical tables loaded via initial *Truncate & Load* followed by *Incremental Load*.
3. **Machine Learning Pipeline (Python Clustering):**
   * Trained an unsupervised clustering model to group **166 countries** into **4 distinct climate & energy profiles** (Stability ARI: `0.918`, Silhouette Score: `0.252`).
   * Froze predictions as a snapshot and stored outputs in a dedicated **Results Schema** separate from the main warehouse.
4. **Business Intelligence (Power BI):**
   * Connected Power Query to both the Gold Data Warehouse and the ML Results Schema.
   * Built star-schema data models and custom DAX measures to power a 6-page interactive report.

---

## 📊 Dashboard Showcase

### 1. Global Overview (1998–2024)
Tracks core planetary indicators including **2024 Temperature Anomaly (+0.72°C)**, **Greenhouse Gas Emissions (54K Mt CO₂e)**, **Sea Level Rise (+259 mm)**, **Arctic Sea Ice Minimum (4.35M km²)**, and global forest area decline.

![Global Overview Dashboard](Climate_ML_PrePowerBI/assets/dashboard_overview.png.png)

### 2. Emitters Landscape
Analyzes country-level responsibility across top total emitters, per-capita emitters, cumulative historical emissions since 1750, and emission shares across World Bank income groups.

![Emitters Landscape Dashboard](Climate_ML_PrePowerBI/assets/dashboard_emitters.png.png)

### 3. Beyond Emissions: Country Profiles (ML Integration)
Visualizes the 4 Machine Learning country clusters across a global map alongside median metrics for CO₂ per person, renewable energy share, and ND-GAIN climate vulnerability scores.

![Country Profiles Dashboard](Climate_ML_PrePowerBI/assets/dashboard_ml_profiles.png.png)

---

## 📂 Repository Structure

```text
Climate_Scope/
├── Climate_ML_PrePowerBI/    # Python scripts, ML clustering & assets folder
├── Climate_Project_5_Pages/  # Power BI report files (.pbix) & assets
├── source/                   # Data warehouse scripts & source files
└── README.md                 # Project documentation
