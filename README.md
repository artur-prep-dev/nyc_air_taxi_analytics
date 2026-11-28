# NYC Air & Taxi Analytics

Course project for Itransition (Data Engineering group). Microsoft Fabric.

Made an app to see taxi trips, air quality and money data in one place. Period: January - March (2025).

Data I used:
- NYC yellow taxi trips
- Air quality from OpenAQ
- USD/EUR rate from ECB
- US GDP from World Bank

## How it works

It works with the medallion architecture:

- **Bronze** (`lh_bronze`) - raw data. Taxi files come with `pipeline_bronze`, ECB and World Bank with Dataflows Gen2, OpenAQ with `notebook_openaq`.
- **Silver** (`lh_silver`) - cleaned data. `notebook_silver` for taxi, `notebook_silver_sources` for the rest.
- **Gold** - `notebook_gold` makes a daily taxi table, then the star schema is built in the warehouse `wh_gold` with one procedure:

```sql
EXEC dbo.load_star_schema;
```

- **Report** - semantic model `sm_nyc_taxi_air` and report `r_nyc_taxi_air` with 4 pages.


## Star schema

![Model](images/model.png)

| Table | Rows | One row = |
|---|---|---|
| FactTaxiDaily | 21 536 | day + pickup zone |
| FactAirQualityDaily | 444 | day + sensor + pollutant |
| DimDate | 90 | day |
| DimZone | 265 | taxi zone |
| DimFX | 90 | day (USD for 1 EUR) |
| DimGDP | 66 | year |

Facts are connected to DimDate by `date_key`, taxi to DimZone by `zone_id`, DimFX to DimDate by date (1:1), DimGDP to DimDate by `year`.

ECB has no rates on weekends, so in DimFX every day takes the last known rate (Saturday and Sunday get Friday's rate).

Measures:
- `Avg Fare USD` = revenue / trips
- `Revenue USD` = sum of revenue
- `Revenue EUR` = every day's revenue divided by that day's rate, then summed

Stations:

| id | Station | Where | Measures |
|---|---|---|---|
| 384 | CCNY | Manhattan | PM2.5 |
| 628 | Maspeth | Queens | PM2.5 |
| 857 | Fort Lee Near Road | New Jersey | PM2.5, NO2 |
| 1122 | Jersey City | New Jersey | NO2 |

## Dashboards

1. **Mobility** - trips per day, average fare, top 10 pickup zones
2. **Air Quality** - PM2.5 and NO2 by day and station
3. **Mobility vs Air** - trips and PM2.5 on one chart
4. **Economic Impact** - revenue in USD and EUR, US GDP by year

![Mobility](images/mobility.png)

![Mobility vs Air](images/mobility_vs_air.png)

Fakts about the data:
- trips go up on working days and down on weekends, every week
- average fare is about $26.57
- most pickups are in Manhattan and at the airports
- PM2.5 does not follow this weekly pattern, so by day I don't see a strong link between taxis and PM2.5
- EUR revenue is a bit lower than USD because 1 EUR costs more than 1 USD

## Data dictionary

## FactTaxiDaily (one row = day + pickup zone)

| Column | Meaning |
|---|---|
| date_key | pickup date |
| zone_id | pickup zone (link to DimZone) |
| trips_count | number of trips |
| revenue_usd | sum of total_amount in USD |
| avg_distance | average trip distance in miles |

## FactTaxiHourly 

| Column | Meaning |
|---|---|
| date_key | pickup date |
| pickup_hour | hour of the day (0-23) |
| trips_count | number of trips in this hour |

## FactAirQualityDaily

| Column | Meaning |
|---|---|
| date_key | date of the measurement |
| location_id | OpenAQ station id |
| sensor_id | OpenAQ sensor id |
| parameter | pollutant: pm25 or no2 |
| value | daily average value |
| units | µg/m³ for PM2.5, ppm for NO2 |

## Lineage

- Taxi: TLC website --> pipeline_bronze --> lh_bronze/Files --> notebook_silver --> lh_silver.taxi_trips --> notebook_gold --> lh_gold.fact_taxi_daily / fact_taxi_hourly --> wh_gold (FactTaxiDaily, FactTaxiHourly) --> report
- Zones: TLC website --> pipeline_bronze --> lh_bronze/Files --> notebook_silver --> lh_silver.taxi_zones --> DimZone
- ECB: ECB API --> ecb_dataflow --> lh_bronze.ecb_fx_raw --> notebook_silver_sources --> lh_silver.fx_usd_eur --> DimFX
- World Bank: World Bank API --> worldbank_dataflow --> lh_bronze.worldbank_gdp_raw --> notebook_silver_sources --> lh_silver.gdp_usa --> DimGDP
- OpenAQ: OpenAQ API --> notebook_openaq --> lh_bronze.openaq_daily_raw --> notebook_silver_sources --> lh_silver.air_quality_daily --> FactAirQualityDaily

## Governance

- The OpenAQ key is only in a lakehouse file. It is not in the code and not in Git.
- Raw data stays in Bronze. Cleaning happens only in Silver.
- Data is refreshed every day at 12:00 by pipeline_main_and_scheduled.
- All code is in Git (branch main).
- The workspace is private.

## Limitations

- Only January - March 2025 (F2 capacity is small). More months can be added in the months parameter.
- Air quality is by station, not by taxi zone.
- OpenAQ is loaded with a notebook, not a Dataflow, so the API key does not go to Git.

## Cleaning

Taxi trips:
- only trips with `total_amount > 0`
- only pickups from 2025-01-01 to 2025-03-31 (files have some trips with wrong years)
- dropoff must be after pickup
- duplicates removed

Other sources: correct types (date, double, int) and duplicates removed.


## Security

The OpenAQ key is only in `lh_bronze/Files/secrets/openaq_key.txt`. It is not in the code and not in Git.

## How to run

Run pipeline_main_and_scheduled

OR

1. Bronze: `pipeline_bronze`, `ecb_dataflow`, `worldbank_dataflow`, `notebook_openaq`
2. Silver: `notebook_silver`, `notebook_silver_sources`
3. Gold: `notebook_gold`, then `EXEC dbo.load_star_schema;` in `wh_gold`
4. Refresh `sm_nyc_taxi_air`

## How to add more

- New taxi month: add the file to `pipeline_bronze` and run again.
- New station or pollutant: change `LOCATION_IDS` or `PARAMETERS` in the first cell of `notebook_openaq`.
