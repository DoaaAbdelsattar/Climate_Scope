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
   * Built star-schema data models and custom DAX measures to power a 8-page interactive report.

---
## 📊 Dashboards at a glance

| # | Page | Questions it answers |
|---|------|----------------------|
| 1 | **Global Overview** | Is the planet warming? Is sea level rising? Is Arctic ice shrinking? Are we losing forest? Which gases drive emissions? |
| 2 | **Emitters Landscape** | Who emits most in total, per person and cumulatively since 1750? Do richer countries emit more? |
| 3 | **Sources** | Which sectors and electricity sources drive emissions? Do cleaner grids emit less per person? |
| 4 | **Highest & lowest country** | How do the extremes behave: sectors, power mix, forest, disaster deaths, share of world CO₂? |
| 5 | **Country progress** | Which countries cut or increased emissions between two years, and how widespread is the change? |
| 6 | **Country transition** | Do GDP, total CO₂, renewable share and CO₂ per person move together? |
| 7 | **Beyond the ranking** | Which of the 4 ML profiles does each country belong to? |
| 8 | **Insights & Recommendations** | Key findings and what to do next. |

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
## 💡 Key Findings

1. **The planet's vital signs move together:** 2024 is the hottest year in the series (+0.72°C), sea level is up, Arctic ice is down, forest cover slid from about 32.5% to 31.1%.
2. **"Biggest emitter" depends on the lens:** total, per-person and cumulative rankings differ, and China overtakes the US in total emissions over time.
3. **Energy and the power grid are the main lever:** energy is 76.65% of emissions and electricity is still 63.62% fossil.
4. **Low emitters are the least prepared:** the lowest-emitting profile (0.28 t per person) also has the lowest ND-GAIN score (36.10).
5. **One policy does not fit all:** 4 profiles, with median CO₂ per person from 0.28 t to 7.87 t (ARI 0.918, Silhouette 0.252).
6. **Progress is uneven:** 2020–2024, 38 countries cut CO₂ per person by more than 5% while 46 increased by more than 5% (median +0.7%).

## ✅ Recommendations

1. Prioritise by the right metric (total, per person, cumulative) and report them side by side.
2. Decarbonise electricity first: replace coal and gas with solar and wind.
3. Tailor action to each country profile, use profiles as guides and avoid uniform targets.
4. Monitor decoupling and learn from leaders (for example the US: GDP +132.3% with total CO₂ −4.4% since 1990).
5. Fund adaptation where readiness is lowest, even when emissions are tiny.
6. Close data gaps (29 excluded countries), refresh annually and add forward-looking scenarios.

> Findings describe historical observations, not forecasts, and show associations, not causation. The ±5% band on Country progress is a display threshold, not a statistical test. Figures reflect the default slicer settings and change with filters or after a refresh.


## 📂 Repository Structure

```text
Climate_Scope/
├── Climate_ML_PrePowerBI/    # Python scripts, ML clustering & assets folder
├── Climate_Project_5_Pages/  # Power BI report files (.pbix) & assets
├── source/                   # Data warehouse scripts & source files
└── README.md                 # Project documentation
