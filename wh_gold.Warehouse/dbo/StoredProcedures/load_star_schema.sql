CREATE   PROCEDURE dbo.load_star_schema
AS
BEGIN
    DROP TABLE IF EXISTS dbo.DimZone;
    CREATE TABLE dbo.DimZone AS
    SELECT
        LocationID AS zone_id,
        Borough AS borough,
        Zone AS zone_name,
        service_zone
    FROM lh_silver.dbo.taxi_zones;

    DROP TABLE IF EXISTS dbo.DimGDP;
    CREATE TABLE dbo.DimGDP AS
    SELECT year, country_id, country_name, gdp_usd
    FROM lh_silver.dbo.gdp_usa;

    DROP TABLE IF EXISTS dbo.DimDate;
    CREATE TABLE dbo.DimDate AS
    SELECT DISTINCT
        pickup_date AS date_key,
        YEAR(pickup_date) AS year,
        MONTH(pickup_date) AS month,
        DAY(pickup_date) AS day,
        DATEPART(WEEKDAY, pickup_date) AS weekday_number
    FROM lh_gold.dbo.fact_taxi_daily;

    DROP TABLE IF EXISTS dbo.DimFX;
    CREATE TABLE dbo.DimFX AS
    SELECT
        d.date_key,
        (SELECT TOP 1 f.usd_per_eur
         FROM lh_silver.dbo.fx_usd_eur AS f
         WHERE f.date <= d.date_key
         ORDER BY f.date DESC) AS usd_per_eur
    FROM dbo.DimDate AS d;

    DROP TABLE IF EXISTS dbo.FactTaxiDaily;
    CREATE TABLE dbo.FactTaxiDaily AS
    SELECT
        pickup_date AS date_key,
        PULocationID AS zone_id,
        trips_count,
        revenue AS revenue_usd,
        avg_distance
    FROM lh_gold.dbo.fact_taxi_daily;

    DROP TABLE IF EXISTS dbo.FactAirQualityDaily;
    CREATE TABLE dbo.FactAirQualityDaily AS
    SELECT
        date AS date_key,
        location_id,
        sensor_id,
        parameter,
        value,
        units
    FROM lh_silver.dbo.air_quality_daily;

    DROP TABLE IF EXISTS dbo.FactTaxiHourly;
    CREATE TABLE dbo.FactTaxiHourly AS
    SELECT
        pickup_date AS date_key,
        pickup_hour,
        trips_count
    FROM lh_gold.dbo.fact_taxi_hourly;
END;

GO