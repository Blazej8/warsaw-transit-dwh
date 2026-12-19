Markdown# Warsaw Public Transport Analytical Data Warehouse (ETL & SQL Performance Lab)

An end-to-end analytical data warehouse and SQL query optimization project built on real-time Warsaw Public Transport (WTP) GTFS-RT vehicle telemetry.

## Architecture & Data Flow

1. **Ingestion (`etl/collector.py`):** Streams live GPS positions of Warsaw buses and trams from the public GTFS Realtime feed (`vehicles.pb`) into a raw staging table (`staging_raw_positions`).
2. **Transformation & Enrichment (`etl/transformer.py`):** Deduplicates raw readings, filters out geographic outliers, calculates vehicle speed (`km/h`) between consecutive pings using SQL window functions (`LAG()`) and the Haversine formula, and loads clean records into a Star Schema.
3. **Data Warehouse (`sql/01_schema.sql`):** PostgreSQL 16 running in Docker, modeled as a Star Schema (`fact_positions`, `dim_lines`, `dim_vehicles`).
4. **Performance Benchmarking (`sql/03_indexes.sql`, `benchmarks/explain_results.md`):** Demonstrates query execution optimization across **3,000,000+ rows** using composite functional covering indexes (`INCLUDE`).

## Database Schema (Star Schema)

```mermaid
erDiagram
    dim_lines ||--o{ fact_positions : "has"
    dim_vehicles ||--o{ fact_positions : "generates"

    dim_lines {
        int line_id PK
        varchar line_number UK
        varchar vehicle_type
    }

    dim_vehicles {
        int vehicle_id PK
        varchar vehicle_number UK
        varchar brigade
    }

    fact_positions {
        bigint position_id PK
        int line_id FK
        int vehicle_id FK
        double latitude
        double longitude
        numeric speed_kmh
        timestamp gps_timestamp
    }
SQL Performance Benchmark (3M Rows)Tested on an analytical query calculating average speeds per line during morning rush hours (07:00–09:00) over a 3-day window (full execution plans available in benchmarks/explain_results.md):MetricBefore (No Indexes)After (Covering Index)ImprovementScan MethodParallel Seq ScanIndex Only Scan (Heap Fetches: 0)Full scan eliminatedExecution Time178.58 ms33.68 ms5.3x fasterBuffers Read (I/O)28,099 pages (~220 MB)1,589 pages (~12.4 MB)94.3% less disk I/OProject StructurePlaintextWarsaw_Transit_DWH/
├── benchmarks/
│   └── explain_results.md      # Full EXPLAIN (ANALYZE, BUFFERS) comparison
├── etl/
│   ├── collector.py            # Live GTFS-RT ingestion script
│   ├── transformer.py          # SQL-based cleaning, LAG() speed calculation & loading
│   └── requirements.txt        # Python dependencies
├── sql/
│   ├── 01_schema.sql           # Star Schema DDL
│   ├── 02_seed_mock_data.sql   # 3,000,000-row benchmark data generator
│   ├── 03_indexes.sql          # Functional & covering indexes
│   └── 04_analytics.sql        # Business intelligence queries
├── .env.example                # Environment variables template
├── .gitignore                  # Ignores local .env and Python cache
└── docker-compose.yml          # PostgreSQL 16 container setup
How to Run Locally1. Start PostgreSQL in DockerCreate a .env file based on .env.example and start the database container:Bashdocker compose up -d
2. Install Python Dependencies & Collect Live DataBashpip install -r etl/requirements.txt
python etl/collector.py
(Press Ctrl+C after collecting a sample, then run the ETL transformation):Bashpython etl/transformer.py
3. Generate 3M Rows & Run BenchmarksBashGet-Content sql/02_seed_mock_data.sql | docker exec -i warsaw_transit_db psql -U admin -d warsaw_transit
Get-Content sql/03_indexes.sql | docker exec -i warsaw_transit_db psql -U admin -d warsaw_transit

---

### Ważne przed wrzuceniem na GitHub: stwórz `.env.example` i `.gitignore`
Zanim wyślesz projekt na GitHuba, utwórz jeszcze dwa małe pliki w głównym folderze (obok `docker-compose.yml`), żeby nikt nie zobaczył Twojego hasła z `.env`:

1. **`.gitignore`** (wklej):
```text
.env
__pycache__/
*.pyc
.env.example (wklej – to jest bezpieczny szablon dla rekrutera):Fragment koduPOSTGRES_USER=admin
POSTGRES_PASSWORD=change_me_in_local_env
POSTGRES_DB=warsaw_transit