setup:
	python -m venv .venv && .\.venv\Scripts\activate && pip install -r requirements.txt

land:
	python pipelines/load_to_bronze.py --events data/retailrocket/events.csv.gz --orders data/instacart/orders.csv.gz --order_products data/instacart/order_products.csv.gz --products data/instacart/products.csv.gz --aisles data/instacart/aisles.csv.gz --departments data/instacart/departments.csv.gz --tickets data/tickets/tickets.csv --out object_store/bronze/

ge-bronze:
	great_expectations checkpoint run ge/checkpoints/bronze.yml

dbt-silver:
	set DBT_PROFILES_DIR=dbt/profiles && dbt build --select staging --target duckdb

ge-silver:
	great_expectations checkpoint run ge/checkpoints/silver.yml

dbt-gold:
	set DBT_PROFILES_DIR=dbt/profiles && dbt build --select marts --target duckdb

docs:
	set DBT_PROFILES_DIR=dbt/profiles && dbt docs generate

serve-docs:
	set DBT_PROFILES_DIR=dbt/profiles && dbt docs serve

freshness:
	set DBT_PROFILES_DIR=dbt/profiles && dbt source freshness --target duckdb

all:
	$(MAKE) land && $(MAKE) ge-bronze && $(MAKE) dbt-silver && $(MAKE) ge-silver && $(MAKE) dbt-gold && $(MAKE) docs && $(MAKE) freshness

test:
	pytest -q --maxfail=1 --disable-warnings --cov=.

clean:
	if exist object_store rmdir /s /q object_store
	if exist warehouses\duckdb\database.duckdb del warehouses\duckdb\database.duckdb
	if exist dbt\target rmdir /s /q dbt\target
	if exist dbt\dbt_packages rmdir /s /q dbt\dbt_packages

.PHONY: setup land ge-bronze dbt-silver ge-silver dbt-gold docs serve-docs freshness all test clean