# Airbnb ELT Pipeline — AWS, Snowflake & dbt

An end-to-end ELT data engineering project built with **AWS**, **Snowflake**, and **dbt**, implementing a **Bronze / Silver / Gold Medallion Architecture**, **One Big Table (OBT)** and **Star Schema** modeling, **ephemeral** intermediate models, and **SCD Type 2 snapshots**.

---

## Architecture

![Cloud Data Architecture](assets/architecture.jpg)

---

## Data Layers & Modeling

| Layer | Schema | Materialization | Description |
|---|---|---|---|
| **Staging (Source)** | `AIRBNB.STAGING` | External / Raw Tables | Raw Airbnb `bookings`, `hosts`, and `listings` ingested from AWS S3. |
| **Bronze** | `AIRBNB.BRONZE` | Incremental | Minimal-transformation ingestion from staging using `CREATED_AT` high-watermark filtering. |
| **Silver** | `AIRBNB.SILVER` | Incremental / Table | Cleansed and enriched datasets using custom Jinja macros (`multiply`, `tag`) and business categorizations (`RESPONSE_RATE_QUALITY`, `PRICE_PER_NIGHT_TAG`). |
| **Gold — OBT** | `AIRBNB.GOLD` | Table | `obt` joins `silver_bookings`, `silver_listing`, and `silver_hosts` into a single denormalized analytical table via a metadata-driven Jinja loop. |
| **Gold — Snapshots** | `AIRBNB.GOLD` | SCD Type 2 Snapshots | `dim_bookings`, `dim_hosts`, and `dim_listings` fed by ephemeral models (`models/gold/ephemeral/`) using `timestamp` strategy on `CREATED_AT` / `HOST_CREATED_AT` / `LISTING_CREATED_AT`. |
| **Gold — Fact** | `AIRBNB.GOLD` | Table | `fact` combines booking measures from `OBT` with `DIM_LISTINGS` and `DIM_HOSTS`. |

### Custom Macros & Tests
- [`multiply.sql`](aws_dbt_snowflake_project_/macros/multiply.sql) — Reusable rounded multiplication helper (`TOTAL_AMOUNT`).
- [`tag.sql`](aws_dbt_snowflake_project_/macros/tag.sql) — SQL `CASE` price-tier classifier (`low`, `medium`, `high`).
- [`trimmer.sql`](aws_dbt_snowflake_project_/macros/trimmer.sql) — String trimming and uppercasing macro.
- [`generate_schema_name.sql`](aws_dbt_snowflake_project_/macros/generate_schema_name.sql) — Routes models directly to custom schemas (`bronze`, `silver`, `gold`) without prefixing the default target schema.
- [`soucres_tests.sql`](aws_dbt_snowflake_project_/tests/soucres_tests.sql) — Singular data quality test (warning severity) checking `BOOKING_AMOUNT` thresholds on `staging.bookings`.

---

## Tech Stack

- **Cloud Storage / Ingestion:** AWS S3 → Snowflake Staging
- **Cloud Data Warehouse:** Snowflake (`AIRBNB` database)
- **Transformation & Modeling:** dbt Core (`1.12.7`) + `dbt-snowflake` (`1.12.5`)
- **Python & Dependency Management:** Python `3.12+` with `uv` (`pyproject.toml` / `uv.lock`)

---

## Project Structure

```text
AWS_DBT_SNOWFLAKE/
├── pyproject.toml
├── uv.lock
└── aws_dbt_snowflake_project_/
    ├── dbt_project.yml
    ├── analyses/
    ├── macros/
    │   ├── generate_schema_name.sql
    │   ├── multiply.sql
    │   ├── tag.sql
    │   └── trimmer.sql
    ├── models/
    │   ├── sources/sources.yml
    │   ├── bronze/
    │   ├── silver/
    │   └── gold/
    │       ├── ephemeral/
    │       ├── obt.sql
    │       └── fact.sql
    ├── snapshots/
    │   ├── dim_bookings.yml
    │   ├── dim_hosts.yml
    │   └── dim_listings.yml
    └── tests/
```

---

## Setup & Usage

### 1. Install dependencies
```powershell
uv sync
.venv\Scripts\Activate.ps1
```

### 2. Configure Snowflake profile
Create `aws_dbt_snowflake_project_/profiles.yml` (ignored by Git) or `~/.dbt/profiles.yml`:

```yaml
aws_dbt_snowflake_project_:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: "<SNOWFLAKE_ACCOUNT>"
      user: "<SNOWFLAKE_USER>"
      password: "{{ env_var('SNOWFLAKE_PASSWORD') }}"
      role: "ACCOUNTADMIN"
      warehouse: "COMPUTE_WH"
      database: "AIRBNB"
      schema: "dbt_schema"
      threads: 1
```

### 3. Run the dbt pipeline
```powershell
cd aws_dbt_snowflake_project_

dbt compile     # Compile models and validate Jinja/SQL
dbt run         # Build Bronze, Silver, and Gold models
dbt snapshot    # Execute SCD Type 2 snapshots (dim_bookings, dim_hosts, dim_listings)
dbt test        # Run singular and schema tests
dbt build       # Run models, snapshots, and tests together
```
