/*
Climate Warehouse | Staging (simple SQL)
01. Run this file first. Edit the source directory in this file if it moves.
    In SSMS use Replace All for the folder path, including the last backslash.
*/

USE master;
GO
IF DB_ID(N'ClimateWarehouse_dw') IS NULL
    CREATE DATABASE ClimateWarehouse_dw;
GO

USE ClimateWarehouse_dw;
GO

IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;
IF SCHEMA_ID(N'staging') IS NULL EXEC(N'CREATE SCHEMA staging AUTHORIZATION dbo');
GO
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

--------------------------------------------------
-- 1. Create the raw CSV tables
--------------------------------------------------
-- country-codes.csv
IF OBJECT_ID(N'staging.CountryCodes', N'U') IS NULL
CREATE TABLE staging.[CountryCodes] (
    [FIFA] NVARCHAR(512) NULL,
    [Dial] NVARCHAR(512) NULL,
    [ISO3166-1-Alpha-3] NVARCHAR(512) NULL,
    [MARC] NVARCHAR(512) NULL,
    [is_independent] NVARCHAR(512) NULL,
    [GAUL] NVARCHAR(512) NULL,
    [FIPS] NVARCHAR(512) NULL,
    [WMO] NVARCHAR(512) NULL,
    [ISO3166-1-Alpha-2] NVARCHAR(512) NULL,
    [ITU] NVARCHAR(512) NULL,
    [IOC] NVARCHAR(512) NULL,
    [DS] NVARCHAR(512) NULL,
    [UNTERM Spanish Formal] NVARCHAR(512) NULL,
    [Global Code] NVARCHAR(512) NULL,
    [Intermediate Region Code] NVARCHAR(512) NULL,
    [official_name_fr] NVARCHAR(512) NULL,
    [UNTERM French Short] NVARCHAR(512) NULL,
    [ISO4217-currency_name] NVARCHAR(512) NULL,
    [UNTERM Russian Formal] NVARCHAR(512) NULL,
    [UNTERM English Short] NVARCHAR(512) NULL,
    [ISO4217-currency_alphabetic_code] NVARCHAR(512) NULL,
    [Small Island Developing States (SIDS)] NVARCHAR(512) NULL,
    [UNTERM Spanish Short] NVARCHAR(512) NULL,
    [ISO4217-currency_numeric_code] NVARCHAR(512) NULL,
    [UNTERM Chinese Formal] NVARCHAR(512) NULL,
    [UNTERM French Formal] NVARCHAR(512) NULL,
    [UNTERM Russian Short] NVARCHAR(512) NULL,
    [M49] NVARCHAR(512) NULL,
    [Sub-region Code] NVARCHAR(512) NULL,
    [Region Code] NVARCHAR(512) NULL,
    [official_name_ar] NVARCHAR(512) NULL,
    [ISO4217-currency_minor_unit] NVARCHAR(512) NULL,
    [UNTERM Arabic Formal] NVARCHAR(512) NULL,
    [UNTERM Chinese Short] NVARCHAR(512) NULL,
    [Land Locked Developing Countries (LLDC)] NVARCHAR(512) NULL,
    [Intermediate Region Name] NVARCHAR(512) NULL,
    [official_name_es] NVARCHAR(512) NULL,
    [UNTERM English Formal] NVARCHAR(512) NULL,
    [official_name_cn] NVARCHAR(512) NULL,
    [official_name_en] NVARCHAR(512) NULL,
    [ISO4217-currency_country_name] NVARCHAR(512) NULL,
    [Least Developed Countries (LDC)] NVARCHAR(512) NULL,
    [Region Name] NVARCHAR(512) NULL,
    [UNTERM Arabic Short] NVARCHAR(512) NULL,
    [Sub-region Name] NVARCHAR(512) NULL,
    [official_name_ru] NVARCHAR(512) NULL,
    [Global Name] NVARCHAR(512) NULL,
    [Capital] NVARCHAR(512) NULL,
    [Continent] NVARCHAR(512) NULL,
    [TLD] NVARCHAR(512) NULL,
    [Languages] NVARCHAR(512) NULL,
    [Geoname ID] NVARCHAR(512) NULL,
    [CLDR display name] NVARCHAR(512) NULL,
    [EDGAR] NVARCHAR(512) NULL,
    [wikidata_id] NVARCHAR(512) NULL
);

-- owid-co2-data.csv
IF OBJECT_ID(N'staging.OwidCO2', N'U') IS NULL
CREATE TABLE staging.[OwidCO2] (
    [country] NVARCHAR(512) NULL,
    [year] NVARCHAR(512) NULL,
    [iso_code] NVARCHAR(512) NULL,
    [population] NVARCHAR(512) NULL,
    [gdp] NVARCHAR(512) NULL,
    [cement_co2] NVARCHAR(512) NULL,
    [cement_co2_per_capita] NVARCHAR(512) NULL,
    [co2] NVARCHAR(512) NULL,
    [co2_growth_abs] NVARCHAR(512) NULL,
    [co2_growth_prct] NVARCHAR(512) NULL,
    [co2_including_luc] NVARCHAR(512) NULL,
    [co2_including_luc_growth_abs] NVARCHAR(512) NULL,
    [co2_including_luc_growth_prct] NVARCHAR(512) NULL,
    [co2_including_luc_per_capita] NVARCHAR(512) NULL,
    [co2_including_luc_per_gdp] NVARCHAR(512) NULL,
    [co2_including_luc_per_unit_energy] NVARCHAR(512) NULL,
    [co2_per_capita] NVARCHAR(512) NULL,
    [co2_per_gdp] NVARCHAR(512) NULL,
    [co2_per_unit_energy] NVARCHAR(512) NULL,
    [coal_co2] NVARCHAR(512) NULL,
    [coal_co2_per_capita] NVARCHAR(512) NULL,
    [consumption_co2] NVARCHAR(512) NULL,
    [consumption_co2_per_capita] NVARCHAR(512) NULL,
    [consumption_co2_per_gdp] NVARCHAR(512) NULL,
    [cumulative_cement_co2] NVARCHAR(512) NULL,
    [cumulative_co2] NVARCHAR(512) NULL,
    [cumulative_co2_including_luc] NVARCHAR(512) NULL,
    [cumulative_coal_co2] NVARCHAR(512) NULL,
    [cumulative_flaring_co2] NVARCHAR(512) NULL,
    [cumulative_gas_co2] NVARCHAR(512) NULL,
    [cumulative_luc_co2] NVARCHAR(512) NULL,
    [cumulative_oil_co2] NVARCHAR(512) NULL,
    [cumulative_other_co2] NVARCHAR(512) NULL,
    [energy_per_capita] NVARCHAR(512) NULL,
    [energy_per_gdp] NVARCHAR(512) NULL,
    [flaring_co2] NVARCHAR(512) NULL,
    [flaring_co2_per_capita] NVARCHAR(512) NULL,
    [gas_co2] NVARCHAR(512) NULL,
    [gas_co2_per_capita] NVARCHAR(512) NULL,
    [ghg_excluding_lucf_per_capita] NVARCHAR(512) NULL,
    [ghg_per_capita] NVARCHAR(512) NULL,
    [land_use_change_co2] NVARCHAR(512) NULL,
    [land_use_change_co2_per_capita] NVARCHAR(512) NULL,
    [methane] NVARCHAR(512) NULL,
    [methane_per_capita] NVARCHAR(512) NULL,
    [nitrous_oxide] NVARCHAR(512) NULL,
    [nitrous_oxide_per_capita] NVARCHAR(512) NULL,
    [oil_co2] NVARCHAR(512) NULL,
    [oil_co2_per_capita] NVARCHAR(512) NULL,
    [other_co2_per_capita] NVARCHAR(512) NULL,
    [other_industry_co2] NVARCHAR(512) NULL,
    [primary_energy_consumption] NVARCHAR(512) NULL,
    [share_global_cement_co2] NVARCHAR(512) NULL,
    [share_global_co2] NVARCHAR(512) NULL,
    [share_global_co2_including_luc] NVARCHAR(512) NULL,
    [share_global_coal_co2] NVARCHAR(512) NULL,
    [share_global_cumulative_cement_co2] NVARCHAR(512) NULL,
    [share_global_cumulative_co2] NVARCHAR(512) NULL,
    [share_global_cumulative_co2_including_luc] NVARCHAR(512) NULL,
    [share_global_cumulative_coal_co2] NVARCHAR(512) NULL,
    [share_global_cumulative_flaring_co2] NVARCHAR(512) NULL,
    [share_global_cumulative_gas_co2] NVARCHAR(512) NULL,
    [share_global_cumulative_luc_co2] NVARCHAR(512) NULL,
    [share_global_cumulative_oil_co2] NVARCHAR(512) NULL,
    [share_global_cumulative_other_co2] NVARCHAR(512) NULL,
    [share_global_flaring_co2] NVARCHAR(512) NULL,
    [share_global_gas_co2] NVARCHAR(512) NULL,
    [share_global_luc_co2] NVARCHAR(512) NULL,
    [share_global_oil_co2] NVARCHAR(512) NULL,
    [share_global_other_co2] NVARCHAR(512) NULL,
    [share_of_temperature_change_from_ghg] NVARCHAR(512) NULL,
    [temperature_change_from_ch4] NVARCHAR(512) NULL,
    [temperature_change_from_co2] NVARCHAR(512) NULL,
    [temperature_change_from_ghg] NVARCHAR(512) NULL,
    [temperature_change_from_n2o] NVARCHAR(512) NULL,
    [total_ghg] NVARCHAR(512) NULL,
    [total_ghg_excluding_lucf] NVARCHAR(512) NULL,
    [trade_co2] NVARCHAR(512) NULL,
    [trade_co2_share] NVARCHAR(512) NULL
);

-- owid-energy-data.csv
IF OBJECT_ID(N'staging.OwidEnergy', N'U') IS NULL
CREATE TABLE staging.[OwidEnergy] (
    [country] NVARCHAR(512) NULL,
    [year] NVARCHAR(512) NULL,
    [iso_code] NVARCHAR(512) NULL,
    [population] NVARCHAR(512) NULL,
    [gdp] NVARCHAR(512) NULL,
    [biofuel_cons_change_pct] NVARCHAR(512) NULL,
    [biofuel_cons_change_twh] NVARCHAR(512) NULL,
    [biofuel_cons_per_capita] NVARCHAR(512) NULL,
    [biofuel_consumption] NVARCHAR(512) NULL,
    [biofuel_elec_per_capita] NVARCHAR(512) NULL,
    [biofuel_electricity] NVARCHAR(512) NULL,
    [biofuel_share_elec] NVARCHAR(512) NULL,
    [biofuel_share_energy] NVARCHAR(512) NULL,
    [carbon_intensity_elec] NVARCHAR(512) NULL,
    [coal_cons_change_pct] NVARCHAR(512) NULL,
    [coal_cons_change_twh] NVARCHAR(512) NULL,
    [coal_cons_per_capita] NVARCHAR(512) NULL,
    [coal_consumption] NVARCHAR(512) NULL,
    [coal_elec_per_capita] NVARCHAR(512) NULL,
    [coal_electricity] NVARCHAR(512) NULL,
    [coal_prod_change_pct] NVARCHAR(512) NULL,
    [coal_prod_change_twh] NVARCHAR(512) NULL,
    [coal_prod_per_capita] NVARCHAR(512) NULL,
    [coal_production] NVARCHAR(512) NULL,
    [coal_share_elec] NVARCHAR(512) NULL,
    [coal_share_energy] NVARCHAR(512) NULL,
    [electricity_demand] NVARCHAR(512) NULL,
    [electricity_demand_per_capita] NVARCHAR(512) NULL,
    [electricity_generation] NVARCHAR(512) NULL,
    [electricity_share_energy] NVARCHAR(512) NULL,
    [energy_cons_change_pct] NVARCHAR(512) NULL,
    [energy_cons_change_twh] NVARCHAR(512) NULL,
    [energy_per_capita] NVARCHAR(512) NULL,
    [energy_per_gdp] NVARCHAR(512) NULL,
    [fossil_cons_change_pct] NVARCHAR(512) NULL,
    [fossil_cons_change_twh] NVARCHAR(512) NULL,
    [fossil_elec_per_capita] NVARCHAR(512) NULL,
    [fossil_electricity] NVARCHAR(512) NULL,
    [fossil_energy_per_capita] NVARCHAR(512) NULL,
    [fossil_fuel_consumption] NVARCHAR(512) NULL,
    [fossil_share_elec] NVARCHAR(512) NULL,
    [fossil_share_energy] NVARCHAR(512) NULL,
    [gas_cons_change_pct] NVARCHAR(512) NULL,
    [gas_cons_change_twh] NVARCHAR(512) NULL,
    [gas_consumption] NVARCHAR(512) NULL,
    [gas_elec_per_capita] NVARCHAR(512) NULL,
    [gas_electricity] NVARCHAR(512) NULL,
    [gas_energy_per_capita] NVARCHAR(512) NULL,
    [gas_prod_change_pct] NVARCHAR(512) NULL,
    [gas_prod_change_twh] NVARCHAR(512) NULL,
    [gas_prod_per_capita] NVARCHAR(512) NULL,
    [gas_production] NVARCHAR(512) NULL,
    [gas_share_elec] NVARCHAR(512) NULL,
    [gas_share_energy] NVARCHAR(512) NULL,
    [greenhouse_gas_emissions] NVARCHAR(512) NULL,
    [hydro_cons_change_pct] NVARCHAR(512) NULL,
    [hydro_cons_change_twh] NVARCHAR(512) NULL,
    [hydro_consumption] NVARCHAR(512) NULL,
    [hydro_elec_per_capita] NVARCHAR(512) NULL,
    [hydro_electricity] NVARCHAR(512) NULL,
    [hydro_energy_per_capita] NVARCHAR(512) NULL,
    [hydro_share_elec] NVARCHAR(512) NULL,
    [hydro_share_energy] NVARCHAR(512) NULL,
    [low_carbon_cons_change_pct] NVARCHAR(512) NULL,
    [low_carbon_cons_change_twh] NVARCHAR(512) NULL,
    [low_carbon_consumption] NVARCHAR(512) NULL,
    [low_carbon_elec_per_capita] NVARCHAR(512) NULL,
    [low_carbon_electricity] NVARCHAR(512) NULL,
    [low_carbon_energy_per_capita] NVARCHAR(512) NULL,
    [low_carbon_share_elec] NVARCHAR(512) NULL,
    [low_carbon_share_energy] NVARCHAR(512) NULL,
    [net_elec_imports] NVARCHAR(512) NULL,
    [net_elec_imports_share_demand] NVARCHAR(512) NULL,
    [nuclear_cons_change_pct] NVARCHAR(512) NULL,
    [nuclear_cons_change_twh] NVARCHAR(512) NULL,
    [nuclear_consumption] NVARCHAR(512) NULL,
    [nuclear_elec_per_capita] NVARCHAR(512) NULL,
    [nuclear_electricity] NVARCHAR(512) NULL,
    [nuclear_energy_per_capita] NVARCHAR(512) NULL,
    [nuclear_share_elec] NVARCHAR(512) NULL,
    [nuclear_share_energy] NVARCHAR(512) NULL,
    [oil_cons_change_pct] NVARCHAR(512) NULL,
    [oil_cons_change_twh] NVARCHAR(512) NULL,
    [oil_consumption] NVARCHAR(512) NULL,
    [oil_elec_per_capita] NVARCHAR(512) NULL,
    [oil_electricity] NVARCHAR(512) NULL,
    [oil_energy_per_capita] NVARCHAR(512) NULL,
    [oil_prod_change_pct] NVARCHAR(512) NULL,
    [oil_prod_change_twh] NVARCHAR(512) NULL,
    [oil_prod_per_capita] NVARCHAR(512) NULL,
    [oil_production] NVARCHAR(512) NULL,
    [oil_share_elec] NVARCHAR(512) NULL,
    [oil_share_energy] NVARCHAR(512) NULL,
    [other_renewable_consumption] NVARCHAR(512) NULL,
    [other_renewable_electricity] NVARCHAR(512) NULL,
    [other_renewable_exc_biofuel_electricity] NVARCHAR(512) NULL,
    [other_renewables_cons_change_pct] NVARCHAR(512) NULL,
    [other_renewables_cons_change_twh] NVARCHAR(512) NULL,
    [other_renewables_elec_per_capita] NVARCHAR(512) NULL,
    [other_renewables_elec_per_capita_exc_biofuel] NVARCHAR(512) NULL,
    [other_renewables_energy_per_capita] NVARCHAR(512) NULL,
    [other_renewables_share_elec] NVARCHAR(512) NULL,
    [other_renewables_share_elec_exc_biofuel] NVARCHAR(512) NULL,
    [other_renewables_share_energy] NVARCHAR(512) NULL,
    [per_capita_electricity] NVARCHAR(512) NULL,
    [primary_energy_consumption] NVARCHAR(512) NULL,
    [renewables_cons_change_pct] NVARCHAR(512) NULL,
    [renewables_cons_change_twh] NVARCHAR(512) NULL,
    [renewables_consumption] NVARCHAR(512) NULL,
    [renewables_elec_per_capita] NVARCHAR(512) NULL,
    [renewables_electricity] NVARCHAR(512) NULL,
    [renewables_energy_per_capita] NVARCHAR(512) NULL,
    [renewables_share_elec] NVARCHAR(512) NULL,
    [renewables_share_energy] NVARCHAR(512) NULL,
    [solar_cons_change_pct] NVARCHAR(512) NULL,
    [solar_cons_change_twh] NVARCHAR(512) NULL,
    [solar_consumption] NVARCHAR(512) NULL,
    [solar_elec_per_capita] NVARCHAR(512) NULL,
    [solar_electricity] NVARCHAR(512) NULL,
    [solar_energy_per_capita] NVARCHAR(512) NULL,
    [solar_share_elec] NVARCHAR(512) NULL,
    [solar_share_energy] NVARCHAR(512) NULL,
    [wind_cons_change_pct] NVARCHAR(512) NULL,
    [wind_cons_change_twh] NVARCHAR(512) NULL,
    [wind_consumption] NVARCHAR(512) NULL,
    [wind_elec_per_capita] NVARCHAR(512) NULL,
    [wind_electricity] NVARCHAR(512) NULL,
    [wind_energy_per_capita] NVARCHAR(512) NULL,
    [wind_share_elec] NVARCHAR(512) NULL,
    [wind_share_energy] NVARCHAR(512) NULL
);

-- historical_emissions.csv
IF OBJECT_ID(N'staging.ClimateWatch', N'U') IS NULL
CREATE TABLE staging.[ClimateWatch] (
    [ISO] NVARCHAR(512) NULL,
    [Country] NVARCHAR(512) NULL,
    [Data source] NVARCHAR(512) NULL,
    [Sector] NVARCHAR(512) NULL,
    [Gas] NVARCHAR(512) NULL,
    [Unit] NVARCHAR(512) NULL,
    [2023] NVARCHAR(512) NULL,
    [2022] NVARCHAR(512) NULL,
    [2021] NVARCHAR(512) NULL,
    [2020] NVARCHAR(512) NULL,
    [2019] NVARCHAR(512) NULL,
    [2018] NVARCHAR(512) NULL,
    [2017] NVARCHAR(512) NULL,
    [2016] NVARCHAR(512) NULL,
    [2015] NVARCHAR(512) NULL,
    [2014] NVARCHAR(512) NULL,
    [2013] NVARCHAR(512) NULL,
    [2012] NVARCHAR(512) NULL,
    [2011] NVARCHAR(512) NULL,
    [2010] NVARCHAR(512) NULL,
    [2009] NVARCHAR(512) NULL,
    [2008] NVARCHAR(512) NULL,
    [2007] NVARCHAR(512) NULL,
    [2006] NVARCHAR(512) NULL,
    [2005] NVARCHAR(512) NULL,
    [2004] NVARCHAR(512) NULL,
    [2003] NVARCHAR(512) NULL,
    [2002] NVARCHAR(512) NULL,
    [2001] NVARCHAR(512) NULL,
    [2000] NVARCHAR(512) NULL,
    [1999] NVARCHAR(512) NULL,
    [1998] NVARCHAR(512) NULL,
    [1997] NVARCHAR(512) NULL,
    [1996] NVARCHAR(512) NULL,
    [1995] NVARCHAR(512) NULL,
    [1994] NVARCHAR(512) NULL,
    [1993] NVARCHAR(512) NULL,
    [1992] NVARCHAR(512) NULL,
    [1991] NVARCHAR(512) NULL,
    [1990] NVARCHAR(512) NULL
);

-- annual-temperature-anomalies.csv
IF OBJECT_ID(N'staging.Temperature', N'U') IS NULL
CREATE TABLE staging.[Temperature] (
    [Entity] NVARCHAR(512) NULL,
    [Code] NVARCHAR(512) NULL,
    [Year] NVARCHAR(512) NULL,
    [Temperature anomaly] NVARCHAR(512) NULL
);

-- Forest_Area.csv
IF OBJECT_ID(N'staging.Forest', N'U') IS NULL
CREATE TABLE staging.[Forest] (
    [country] NVARCHAR(512) NULL,
    [iso3] NVARCHAR(512) NULL,
    [year] NVARCHAR(512) NULL,
    [forest_pct] NVARCHAR(512) NULL
);

-- epa-sea-level.csv
IF OBJECT_ID(N'staging.SeaLevel', N'U') IS NULL
CREATE TABLE staging.[SeaLevel] (
    [Year] NVARCHAR(512) NULL,
    [CSIRO Adjusted Sea Level] NVARCHAR(512) NULL,
    [Lower Error Bound] NVARCHAR(512) NULL,
    [Upper Error Bound] NVARCHAR(512) NULL,
    [NOAA Adjusted Sea Level] NVARCHAR(512) NULL
);

-- N_seaice_extent_daily_v4.0.csv
IF OBJECT_ID(N'staging.ArcticIce', N'U') IS NULL
CREATE TABLE staging.[ArcticIce] (
    [Year] NVARCHAR(512) NULL,
    [Month] NVARCHAR(512) NULL,
    [Day] NVARCHAR(512) NULL,
    [Extent] NVARCHAR(512) NULL,
    [Missing] NVARCHAR(512) NULL,
    [Source Data] NVARCHAR(512) NULL
);

-- natural-disasters-deaths.csv | four selected hazard types.
IF OBJECT_ID(N'staging.Disasters', N'U') IS NULL
CREATE TABLE staging.[Disasters] (
    [Entity] NVARCHAR(512) NULL,
    [Code] NVARCHAR(512) NULL,
    [Year] NVARCHAR(512) NULL,
    [Droughts] NVARCHAR(512) NULL,
    [Floods] NVARCHAR(512) NULL,
    [Storms] NVARCHAR(512) NULL,
    [Extreme temperatures] NVARCHAR(512) NULL
);

-- world-bank-income-groups.csv
IF OBJECT_ID(N'staging.IncomeGroup', N'U') IS NULL
CREATE TABLE staging.[IncomeGroup] (
    [Entity] NVARCHAR(512) NULL,
    [Code] NVARCHAR(512) NULL,
    [Year] NVARCHAR(512) NULL,
    [World Bank's income classification] NVARCHAR(512) NULL
);

-- WorldBank_GDP_PPP_2021.csv
IF OBJECT_ID(N'staging.WdiGdp', N'U') IS NULL
CREATE TABLE staging.[WdiGdp] (
    [Country Name] NVARCHAR(512) NULL,
    [Country Code] NVARCHAR(512) NULL,
    [Indicator Name] NVARCHAR(512) NULL,
    [Indicator Code] NVARCHAR(512) NULL,
    [1990] NVARCHAR(512) NULL,
    [1991] NVARCHAR(512) NULL,
    [1992] NVARCHAR(512) NULL,
    [1993] NVARCHAR(512) NULL,
    [1994] NVARCHAR(512) NULL,
    [1995] NVARCHAR(512) NULL,
    [1996] NVARCHAR(512) NULL,
    [1997] NVARCHAR(512) NULL,
    [1998] NVARCHAR(512) NULL,
    [1999] NVARCHAR(512) NULL,
    [2000] NVARCHAR(512) NULL,
    [2001] NVARCHAR(512) NULL,
    [2002] NVARCHAR(512) NULL,
    [2003] NVARCHAR(512) NULL,
    [2004] NVARCHAR(512) NULL,
    [2005] NVARCHAR(512) NULL,
    [2006] NVARCHAR(512) NULL,
    [2007] NVARCHAR(512) NULL,
    [2008] NVARCHAR(512) NULL,
    [2009] NVARCHAR(512) NULL,
    [2010] NVARCHAR(512) NULL,
    [2011] NVARCHAR(512) NULL,
    [2012] NVARCHAR(512) NULL,
    [2013] NVARCHAR(512) NULL,
    [2014] NVARCHAR(512) NULL,
    [2015] NVARCHAR(512) NULL,
    [2016] NVARCHAR(512) NULL,
    [2017] NVARCHAR(512) NULL,
    [2018] NVARCHAR(512) NULL,
    [2019] NVARCHAR(512) NULL,
    [2020] NVARCHAR(512) NULL,
    [2021] NVARCHAR(512) NULL,
    [2022] NVARCHAR(512) NULL,
    [2023] NVARCHAR(512) NULL,
    [2024] NVARCHAR(512) NULL,
    [2025] NVARCHAR(512) NULL
);

-- WorldBank_Electricity_Access.csv
IF OBJECT_ID(N'staging.WdiElectricity', N'U') IS NULL
CREATE TABLE staging.[WdiElectricity] (
    [Country Name] NVARCHAR(512) NULL,
    [Country Code] NVARCHAR(512) NULL,
    [Indicator Name] NVARCHAR(512) NULL,
    [Indicator Code] NVARCHAR(512) NULL,
    [1990] NVARCHAR(512) NULL,
    [1991] NVARCHAR(512) NULL,
    [1992] NVARCHAR(512) NULL,
    [1993] NVARCHAR(512) NULL,
    [1994] NVARCHAR(512) NULL,
    [1995] NVARCHAR(512) NULL,
    [1996] NVARCHAR(512) NULL,
    [1997] NVARCHAR(512) NULL,
    [1998] NVARCHAR(512) NULL,
    [1999] NVARCHAR(512) NULL,
    [2000] NVARCHAR(512) NULL,
    [2001] NVARCHAR(512) NULL,
    [2002] NVARCHAR(512) NULL,
    [2003] NVARCHAR(512) NULL,
    [2004] NVARCHAR(512) NULL,
    [2005] NVARCHAR(512) NULL,
    [2006] NVARCHAR(512) NULL,
    [2007] NVARCHAR(512) NULL,
    [2008] NVARCHAR(512) NULL,
    [2009] NVARCHAR(512) NULL,
    [2010] NVARCHAR(512) NULL,
    [2011] NVARCHAR(512) NULL,
    [2012] NVARCHAR(512) NULL,
    [2013] NVARCHAR(512) NULL,
    [2014] NVARCHAR(512) NULL,
    [2015] NVARCHAR(512) NULL,
    [2016] NVARCHAR(512) NULL,
    [2017] NVARCHAR(512) NULL,
    [2018] NVARCHAR(512) NULL,
    [2019] NVARCHAR(512) NULL,
    [2020] NVARCHAR(512) NULL,
    [2021] NVARCHAR(512) NULL,
    [2022] NVARCHAR(512) NULL,
    [2023] NVARCHAR(512) NULL,
    [2024] NVARCHAR(512) NULL
);

-- ndgain_score.csv (ND-GAIN Country Index)
IF OBJECT_ID(N'staging.NDGain', N'U') IS NULL
CREATE TABLE staging.[NDGain] (
    [ISO3] NVARCHAR(512) NULL,
    [Name] NVARCHAR(512) NULL,
    [1995] NVARCHAR(512) NULL,
    [1996] NVARCHAR(512) NULL,
    [1997] NVARCHAR(512) NULL,
    [1998] NVARCHAR(512) NULL,
    [1999] NVARCHAR(512) NULL,
    [2000] NVARCHAR(512) NULL,
    [2001] NVARCHAR(512) NULL,
    [2002] NVARCHAR(512) NULL,
    [2003] NVARCHAR(512) NULL,
    [2004] NVARCHAR(512) NULL,
    [2005] NVARCHAR(512) NULL,
    [2006] NVARCHAR(512) NULL,
    [2007] NVARCHAR(512) NULL,
    [2008] NVARCHAR(512) NULL,
    [2009] NVARCHAR(512) NULL,
    [2010] NVARCHAR(512) NULL,
    [2011] NVARCHAR(512) NULL,
    [2012] NVARCHAR(512) NULL,
    [2013] NVARCHAR(512) NULL,
    [2014] NVARCHAR(512) NULL,
    [2015] NVARCHAR(512) NULL,
    [2016] NVARCHAR(512) NULL,
    [2017] NVARCHAR(512) NULL,
    [2018] NVARCHAR(512) NULL,
    [2019] NVARCHAR(512) NULL,
    [2020] NVARCHAR(512) NULL,
    [2021] NVARCHAR(512) NULL,
    [2022] NVARCHAR(512) NULL,
    [2023] NVARCHAR(512) NULL,
    [2024] NVARCHAR(512) NULL
);

IF OBJECT_ID(N'staging.LoadState', N'U') IS NULL
CREATE TABLE staging.[LoadState] (
    [StateId] TINYINT NOT NULL CHECK (StateId = 1),
    [LoadBatchId] UNIQUEIDENTIFIER NOT NULL,
    [LoadedAt] DATETIME2(0) NOT NULL,
    [SourceFolder] NVARCHAR(1800) NOT NULL,
    PRIMARY KEY ([StateId])
);
GO

--------------------------------------------------
-- 2. Reload the 13 CSVs
--------------------------------------------------
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'ClimateWarehouse_dw'
    THROW 51000, 'Database context is not ClimateWarehouse_dw. Run 01_Staging_Refresh.sql first.', 1;

DECLARE @LoadBatchId UNIQUEIDENTIFIER = NEWID();
DECLARE @LoadedAt DATETIME2(0) = SYSUTCDATETIME();
DECLARE @SourceFolder NVARCHAR(1800) = N'D:\grad project DEPI\source\selected_columns\';
DECLARE @SourceCounts TABLE (SourceFile VARCHAR(100) PRIMARY KEY, RowsLoaded BIGINT);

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

TRUNCATE TABLE staging.CountryCodes;

BULK INSERT staging.CountryCodes
FROM 'D:\grad project DEPI\source\selected_columns\country-codes.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.OwidCO2;

BULK INSERT staging.OwidCO2
FROM 'D:\grad project DEPI\source\selected_columns\owid-co2-data.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.OwidEnergy;

BULK INSERT staging.OwidEnergy
FROM 'D:\grad project DEPI\source\selected_columns\owid-energy-data.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.ClimateWatch;

BULK INSERT staging.ClimateWatch
FROM 'D:\grad project DEPI\source\selected_columns\historical_emissions.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.Temperature;

BULK INSERT staging.Temperature
FROM 'D:\grad project DEPI\source\selected_columns\annual-temperature-anomalies.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.Forest;

BULK INSERT staging.Forest
FROM 'D:\grad project DEPI\source\selected_columns\Forest_Area.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.SeaLevel;

BULK INSERT staging.SeaLevel
FROM 'D:\grad project DEPI\source\selected_columns\epa-sea-level.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.ArcticIce;

BULK INSERT staging.ArcticIce
FROM 'D:\grad project DEPI\source\selected_columns\N_seaice_extent_daily_v4.0.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

-- A seven-column input buffer also supports an existing legacy-width raw table.
DROP TABLE IF EXISTS #ClimateDisasterInput;
CREATE TABLE #ClimateDisasterInput (
    [Entity] NVARCHAR(512) NULL,
    [Code] NVARCHAR(512) NULL,
    [Year] NVARCHAR(512) NULL,
    [Droughts] NVARCHAR(512) NULL,
    [Floods] NVARCHAR(512) NULL,
    [Storms] NVARCHAR(512) NULL,
    [Extreme temperatures] NVARCHAR(512) NULL
);

TRUNCATE TABLE staging.Disasters;

BULK INSERT #ClimateDisasterInput
FROM 'D:\grad project DEPI\source\selected_columns\natural-disasters-deaths.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

-- Explicit columns preserve the current CSV positions across existing installations.
INSERT INTO staging.Disasters ([Entity], [Code], [Year], [Droughts], [Floods], [Storms], [Extreme temperatures])
SELECT [Entity], [Code], [Year], [Droughts], [Floods], [Storms], [Extreme temperatures] FROM #ClimateDisasterInput;
DROP TABLE #ClimateDisasterInput;


TRUNCATE TABLE staging.IncomeGroup;

BULK INSERT staging.IncomeGroup
FROM 'D:\grad project DEPI\source\selected_columns\world-bank-income-groups.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.WdiGdp;

BULK INSERT staging.WdiGdp
FROM 'D:\grad project DEPI\source\selected_columns\WorldBank_GDP_PPP_2021.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

TRUNCATE TABLE staging.WdiElectricity;

BULK INSERT staging.WdiElectricity
FROM 'D:\grad project DEPI\source\selected_columns\WorldBank_Electricity_Access.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);


TRUNCATE TABLE staging.NDGain;

BULK INSERT staging.NDGain
FROM 'D:\grad project DEPI\source\selected_columns\ndgain_score.csv'
WITH (
    FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK, MAXERRORS = 0
);

--------------------------------------------------
-- 3. Check counts and publish the batch
--------------------------------------------------
INSERT INTO @SourceCounts (SourceFile, RowsLoaded)
SELECT 'country-codes.csv', COUNT_BIG(*) FROM staging.CountryCodes
UNION ALL
SELECT 'owid-co2-data.csv', COUNT_BIG(*) FROM staging.OwidCO2
UNION ALL
SELECT 'owid-energy-data.csv', COUNT_BIG(*) FROM staging.OwidEnergy
UNION ALL
SELECT 'historical_emissions.csv', COUNT_BIG(*) FROM staging.ClimateWatch
UNION ALL
SELECT 'annual-temperature-anomalies.csv', COUNT_BIG(*) FROM staging.Temperature
UNION ALL
SELECT 'Forest_Area.csv', COUNT_BIG(*) FROM staging.Forest
UNION ALL
SELECT 'epa-sea-level.csv', COUNT_BIG(*) FROM staging.SeaLevel
UNION ALL
SELECT 'N_seaice_extent_daily_v4.0.csv', COUNT_BIG(*) FROM staging.ArcticIce
UNION ALL
SELECT 'natural-disasters-deaths.csv', COUNT_BIG(*) FROM staging.Disasters
UNION ALL
SELECT 'world-bank-income-groups.csv', COUNT_BIG(*) FROM staging.IncomeGroup
UNION ALL
SELECT 'WorldBank_GDP_PPP_2021.csv', COUNT_BIG(*) FROM staging.WdiGdp
UNION ALL
SELECT 'WorldBank_Electricity_Access.csv', COUNT_BIG(*) FROM staging.WdiElectricity
UNION ALL
SELECT 'ndgain_score.csv', COUNT_BIG(*) FROM staging.NDGain;

IF EXISTS (SELECT 1 FROM @SourceCounts WHERE RowsLoaded = 0)
    THROW 51004, 'A selected_columns input had no data rows.', 1;

UPDATE staging.LoadState
SET LoadBatchId = @LoadBatchId, LoadedAt = @LoadedAt, SourceFolder = @SourceFolder
WHERE StateId = 1;

IF @@ROWCOUNT = 0
    INSERT INTO staging.LoadState (StateId, LoadBatchId, LoadedAt, SourceFolder)
    VALUES (1, @LoadBatchId, @LoadedAt, @SourceFolder);

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT SourceFile, RowsLoaded, @LoadBatchId AS LoadBatchId
FROM @SourceCounts
ORDER BY SourceFile;
