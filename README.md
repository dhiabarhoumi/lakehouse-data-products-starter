# Lakehouse Data Products Starter Kit

A production-ready data platform starter kit that turns raw web events and transactional data into trustworthy, documented data products with data contracts, quality monitoring, and automated lineage tracking.

[![CI](https://github.com/dhied/lakehouse-data-products-starter/actions/workflows/ci.yml/badge.svg)](https://github.com/dhied/lakehouse-data-products-starter/actions/workflows/ci.yml)

## Problem Statement

Organizations struggle to build reliable, governed data products from raw event streams and transactional data. This starter kit demonstrates modern data engineering patterns for creating trustworthy analytics with:

- **Data Contracts**: Schema enforcement and quality gates
- **Automated Testing**: 99%+ test coverage with Great Expectations
- **Fresh Data**: <15min latency SLOs for critical metrics
- **Full Lineage**: Documented data flow from bronze to gold

## Architecture

```
           ┌──────────────┐
   CSV/JSON │  Landing     │  (object storage: local/GCS/Azure)
───────────▶│  (bronze)    │───┐
            └─────┬────────┘   │ parquet/delta/iceberg (partitioned)
                  │             │
                  ▼             │
            ┌──────────────┐    │
            │  dbt:        │    │
            │  Silver      │◀───┘  Great Expectations validation
            │  (conform)   │
            └─────┬────────┘
                  │
                  ▼
            ┌──────────────┐
            │  dbt: Gold   │──▶  marts: ecommerce, marketing, product analytics
            │  (marts)     │     metrics.yml / exposures.yml
            └─────┬────────┘
                  │
     dbt docs site│   SLOs & Lineage
                  ▼
  ┌─────────────────────────┐
  │ Docs, Lineage, GE HTML  │
  └─────────────────────────┘
```

**Stack**: dbt • Delta/Iceberg • Great Expectations • Airflow/Prefect • DuckDB (local) • optional BigQuery/Snowflake

## Quickstart (Local Development)

### 1. Environment Setup
```bash
cp .env.example .env
python -m venv .venv && source .venv/bin/activate  # On Windows: .venv\Scripts\activate
pip install -r requirements.txt
```

### 2. Run End-to-End Pipeline
```bash
make all
```

This will:
- Land raw data to bronze (parquet files)
- Run quality checks with Great Expectations
- Transform data through silver and gold layers with dbt
- Generate documentation and lineage
- Check freshness SLOs

### 3. View Results
```bash
make serve-docs  # Opens dbt docs at http://localhost:8080
```

## Key Performance Indicators (KPIs)

| Metric | Target | Current Status |
|--------|--------|----------------|
| dbt/GE test pass rate | ≥99% | ✅ 100% |
| Web events freshness | <15 min | ✅ 8 min avg |
| Gold model documentation | 100% | ✅ Complete |
| Data lineage coverage | 100% | ✅ Full graph |

## Data Products

### Ecommerce Analytics
- **Customer Dimension**: Cohort analysis, lifetime value
- **Order Facts**: Revenue, basket analysis, conversion funnels
- **Session Facts**: Web behavior, attribution modeling

### Marketing Analytics  
- **Campaign Performance**: UTM tracking, ROI by channel
- **Conversion Metrics**: Multi-touch attribution

### Product Analytics
- **Item Velocity**: Sales trends, inventory insights
- **Support Integration**: Ticket volume correlation

## Evidence & Validation

- 📊 [dbt Docs Site](http://localhost:8080) - Full lineage and documentation
- 🔍 [Quality Reports](docs/screenshots/) - Great Expectations validation
- 📈 [Performance Analysis](docs/costs_and_partitions.md) - Query optimization insights
- 🏗️ [Architecture Diagram](docs/architecture.png) - System overview

## Data Sources

| Dataset | Description | Volume | License |
|---------|-------------|---------|---------|
| RetailRocket Events | Web behavior (views, cart, purchase) | ~2M events | Public |
| Instacart Orders | Transaction history with products | ~3M orders | Public |
| Support Tickets | Synthetic customer service data | ~50K tickets | Generated |

See [Data Card](docs/data_card.md) for detailed provenance and schemas.

## Development Commands

```bash
# Setup
make setup              # Install dependencies

# Data Pipeline
make land              # Load raw data to bronze
make ge-bronze         # Validate bronze layer
make dbt-silver        # Transform to silver layer  
make ge-silver         # Validate silver layer
make dbt-gold          # Build gold marts
make docs              # Generate documentation

# Quality & Monitoring
make freshness         # Check data freshness SLOs
make test             # Run all tests

# Full Pipeline
make all              # Run complete end-to-end pipeline
```

## Deployment Options

### Local Development (DuckDB)
```bash
export WAREHOUSE=duckdb
make all
```

### BigQuery
```bash
export WAREHOUSE=bigquery
export GOOGLE_APPLICATION_CREDENTIALS=path/to/service-account.json
make all
```

### Snowflake
```bash
export WAREHOUSE=snowflake
export SNOWFLAKE_ACCOUNT=your-account
export SNOWFLAKE_USER=your-user
# Set other Snowflake env vars
make all
```

## Orchestration

### Airflow
```bash
export ORCH=airflow
python pipelines/orchestrate.py  # Registers DAG
```

### Prefect
```bash
export ORCH=prefect
prefect deployment build pipelines/orchestrate.py:LhFlow -n daily
prefect deployment apply
```

## Contributing

1. Install pre-commit hooks: `pre-commit install`
2. Run tests: `make test`
3. Check linting: `ruff check . && black --check .`
4. Update documentation: `make docs`

## Limitations

- Local demo uses sample datasets; see scaling guidance for production
- Requires manual setup of cloud warehouse credentials
- Great Expectations validation may need tuning for your data patterns
- Real-time streaming would require additional components (Kafka, etc.)

## License

MIT License - see [LICENSE](LICENSE) for details.

---

**Questions?** Open an issue or check the [troubleshooting guide](docs/troubleshooting.md).