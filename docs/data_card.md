# Data Card: Lakehouse Data Products Starter Kit

## Overview
This data card documents the datasets, transformations, and quality standards used in the Lakehouse Data Products Starter Kit.

**Last Updated**: 2024-01-11  
**Data Snapshot Date**: 2023-12-01  
**Random Seed**: 42 (for synthetic data generation)

## Data Sources

### 1. RetailRocket E-commerce Dataset
- **Source**: Synthetic dataset based on e-commerce patterns for demonstration
- **License**: CC0 1.0 Universal (Public Domain)
- **Description**: Simulated e-commerce website events for learning and demonstration
- **Volume**: ~20 sample events for demonstration
- **Time Range**: Sample data from December 2023
- **File**: `data/retailrocket/events.csv.gz`

#### Schema
| Column | Type | Description | Example |
|--------|------|-------------|---------|
| timestamp | bigint | Unix timestamp (ms) | 1425686400000 |
| visitorid | int | Unique visitor identifier | 257597 |
| event | string | Event type | view, addtocart, transaction |
| itemid | int | Product identifier | 417053 |
| transactionid | int | Transaction ID (for purchases) | 2568 |

### 2. Instacart Market Basket Analysis
- **Source**: Synthetic dataset based on grocery shopping patterns for demonstration
- **License**: Educational use - sample data for learning purposes
- **Description**: Sample grocery shopping data for learning analytics patterns
- **Volume**: ~21 sample orders, ~21 order items, ~20 products
- **Time Range**: Sample data from December 2023
- **Files**: 
  - `data/instacart/orders.csv.gz`
  - `data/instacart/order_products.csv.gz`
  - `data/instacart/products.csv.gz`
  - `data/instacart/aisles.csv.gz`
  - `data/instacart/departments.csv.gz`

#### Orders Schema
| Column | Type | Description |
|--------|------|-------------|
| order_id | int | Unique order identifier |
| user_id | int | Customer identifier |
| eval_set | string | Dataset split (train/test) |
| order_number | int | Sequence number for user |
| order_dow | int | Day of week (0-6) |
| order_hour_of_day | int | Hour of day (0-23) |
| days_since_prior_order | float | Days since last order |

#### Products Schema
| Column | Type | Description |
|--------|------|-------------|
| product_id | int | Unique product identifier |
| product_name | string | Product name |
| aisle_id | int | Aisle category |
| department_id | int | Department category |

### 3. Synthetic Support Tickets
- **Source**: Generated using Faker library with seed=42
- **License**: Generated data (no restrictions)
- **Description**: Realistic customer support tickets for analysis correlation
- **Volume**: ~10 tickets for demonstration
- **File**: `data/tickets/tickets.csv`

#### Schema
| Column | Type | Description |
|--------|------|-------------|
| ticket_id | string | Unique ticket identifier |
| user_id | int | Customer ID (matches Instacart) |
| created_at | timestamp | Ticket creation time |
| priority | string | low, medium, high, urgent |
| category | string | billing, product, delivery, other |
| status | string | open, in_progress, resolved, closed |
| description | string | Ticket description |

## Data Quality Standards

### Bronze Layer (Raw Data)
- **Completeness**: All source files must be present
- **Freshness**: Data loaded within 24 hours of generation
- **Schema**: Flexible schema, preserve original structure
- **Validation**: File format and basic type checking

### Silver Layer (Standardized)
- **Data Types**: Strict type enforcement via dbt contracts
- **Timestamps**: All times converted to UTC
- **Deduplication**: Remove duplicates by natural key + timestamp
- **Referential Integrity**: Foreign keys validated
- **Completeness**: Critical fields must not be null

### Gold Layer (Analytics-Ready)
- **Grain**: Clearly defined business entities
- **SCD Handling**: Proper slowly changing dimension tracking
- **Metrics**: Pre-calculated KPIs and aggregations
- **Documentation**: Full column and table documentation

## Data Contracts

### Event Data Contract
```yaml
event_time: timestamp (not_null, recent)
user_id: string (not_null, format: uuid_or_int)
session_id: string (not_null)
event_type: string (accepted_values: [view, cart, purchase])
item_id: string (not_null, exists_in_products)
price: decimal(10,2) (>= 0, < 10000)
```

### Order Data Contract
```yaml
order_id: string (not_null, unique)
user_id: string (not_null)
order_date: date (not_null, between: [2020-01-01, today])
total_amount: decimal(10,2) (>= 0)
item_count: int (>= 1, <= 100)
```

## Privacy & Compliance

### Personal Data Handling
- All user IDs are pseudonymized in source datasets
- No direct personal identifiers (names, emails, addresses)
- Compliant with demonstration/educational use cases
- Production deployments should implement additional privacy controls

### Data Retention
- Bronze: 2 years (configurable)
- Silver: 5 years (configurable)  
- Gold: 7 years (configurable)
- Aggregated metrics: Indefinite

## Known Limitations

1. **Sample Data**: Datasets are samples; production would have continuous streams
2. **Time Gaps**: Some periods may have sparse data
3. **Geographic Bias**: Instacart data is primarily US-based
4. **Synthetic Correlation**: Support tickets don't have true correlation with orders
5. **Currency**: All prices assumed to be in USD

## Transformation Logic

### Sessionization
Web events are sessionized using 30-minute timeout windows:
```sql
session_id = LAG(event_time) OVER (
  PARTITION BY user_id 
  ORDER BY event_time
) > INTERVAL '30 minutes'
```

### Customer Segmentation
Customers are segmented based on purchase behavior:
- **New**: First purchase within last 30 days
- **Active**: Purchase within last 90 days  
- **Dormant**: No purchase in 90+ days
- **Champion**: High frequency + high value

### Product Categories
Products are hierarchically categorized:
```
Department > Aisle > Product
Example: grocery > fruits > organic bananas
```

## Validation Reports

Quality validation reports are generated automatically:
- `docs/screenshots/bronze_validation.html`
- `docs/screenshots/silver_validation.html`
- `docs/screenshots/gold_validation.html`

## Contact

For questions about data sources, transformations, or quality issues:
- GitHub Issues: [lakehouse-data-products-starter/issues](https://github.com/dhied/lakehouse-data-products-starter/issues)
- Documentation: [dbt docs site](http://localhost:8080)

---

**Important**: This is demonstration data. Production deployments should implement proper data governance, privacy controls, and regulatory compliance measures.