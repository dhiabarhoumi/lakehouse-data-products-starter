#!/usr/bin/env python3
"""
Bronze Data Loading Pipeline

Loads raw data files into the bronze layer as partitioned parquet files.
Supports local filesystem and cloud storage backends.
"""

import argparse
import gzip
import logging
import os
from datetime import datetime
from pathlib import Path
from typing import Optional

import pandas as pd
import pyarrow as pa
import pyarrow.parquet as pq
from dotenv import load_dotenv

# Load environment variables
load_dotenv()

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


def load_csv_with_metadata(file_path: str, source_name: str) -> pd.DataFrame:
    """Load CSV file and add metadata columns."""
    try:
        # Handle gzipped files
        if file_path.endswith('.gz'):
            with gzip.open(file_path, 'rt') as f:
                df = pd.read_csv(f)
        else:
            df = pd.read_csv(file_path)
        
        # Add metadata columns
        df['ingest_ts'] = datetime.now()
        df['source_file'] = os.path.basename(file_path)
        df['source_name'] = source_name
        
        # Add hash for duplicate detection
        df['hash_raw'] = pd.util.hash_pandas_object(df[df.columns[:-3]], index=False)
        
        logger.info(f"Loaded {len(df)} rows from {file_path}")
        return df
        
    except Exception as e:
        logger.error(f"Failed to load {file_path}: {e}")
        raise


def save_partitioned_parquet(df: pd.DataFrame, output_path: str, 
                           partition_cols: list, table_name: str):
    """Save DataFrame as partitioned parquet files."""
    try:
        full_path = Path(output_path) / table_name
        full_path.mkdir(parents=True, exist_ok=True)
        
        # Convert to PyArrow table for better control
        table = pa.Table.from_pandas(df)
        
        # Write partitioned dataset
        pq.write_to_dataset(
            table,
            root_path=str(full_path),
            partition_cols=partition_cols,
            compression='snappy',
            use_dictionary=True,
            write_statistics=True
        )
        
        logger.info(f"Saved {len(df)} rows to {full_path} partitioned by {partition_cols}")
        
    except Exception as e:
        logger.error(f"Failed to save {table_name}: {e}")
        raise


def process_events(events_file: str, output_path: str):
    """Process RetailRocket events data."""
    if not events_file:
        logger.warning("No events file provided, skipping")
        return
        
    df = load_csv_with_metadata(events_file, 'retailrocket_events')
    
    # Convert timestamp to datetime and extract date for partitioning
    df['event_time'] = pd.to_datetime(df['timestamp'], unit='ms')
    df['event_date'] = df['event_time'].dt.date
    
    # Rename columns for consistency
    df = df.rename(columns={
        'visitorid': 'user_id',
        'event': 'event_type',
        'itemid': 'item_id',
        'transactionid': 'transaction_id'
    })
    
    # Convert event types to standard format
    event_type_mapping = {
        'view': 'view',
        'addtocart': 'cart', 
        'transaction': 'purchase'
    }
    df['event_type'] = df['event_type'].map(event_type_mapping)
    
    save_partitioned_parquet(df, output_path, ['event_date'], 'events')


def process_orders(orders_file: str, output_path: str):
    """Process Instacart orders data.""" 
    if not orders_file:
        logger.warning("No orders file provided, skipping")
        return
        
    df = load_csv_with_metadata(orders_file, 'instacart_orders')
    
    # Create synthetic order_date for partitioning (since original data doesn't have dates)
    # In production, this would be the actual order timestamp
    base_date = datetime(2025, 1, 15)
    df['order_date'] = pd.date_range(
        start=base_date, 
        periods=len(df), 
        freq='6H'  # One order every 6 hours for demo
    ).date
    
    save_partitioned_parquet(df, output_path, ['order_date'], 'orders')


def process_order_products(order_products_file: str, output_path: str):
    """Process Instacart order products data."""
    if not order_products_file:
        logger.warning("No order_products file provided, skipping")
        return
        
    df = load_csv_with_metadata(order_products_file, 'instacart_order_products')
    
    # Add synthetic date (in production, join with orders table for actual date)
    base_date = datetime(2025, 1, 15)
    df['order_date'] = pd.date_range(
        start=base_date,
        periods=len(df),
        freq='6H'
    ).date
    
    save_partitioned_parquet(df, output_path, ['order_date'], 'order_products')


def process_products(products_file: str, output_path: str):
    """Process Instacart products data."""
    if not products_file:
        logger.warning("No products file provided, skipping")
        return
        
    df = load_csv_with_metadata(products_file, 'instacart_products')
    
    # Products are dimension data, no partitioning needed
    full_path = Path(output_path) / 'products'
    full_path.mkdir(parents=True, exist_ok=True)
    
    df.to_parquet(
        full_path / 'products.parquet',
        compression='snappy',
        index=False
    )
    
    logger.info(f"Saved {len(df)} products to {full_path}")


def process_aisles(aisles_file: str, output_path: str):
    """Process Instacart aisles data."""
    if not aisles_file:
        logger.warning("No aisles file provided, skipping")
        return
        
    df = load_csv_with_metadata(aisles_file, 'instacart_aisles')
    
    full_path = Path(output_path) / 'aisles'
    full_path.mkdir(parents=True, exist_ok=True)
    
    df.to_parquet(
        full_path / 'aisles.parquet',
        compression='snappy', 
        index=False
    )
    
    logger.info(f"Saved {len(df)} aisles to {full_path}")


def process_departments(departments_file: str, output_path: str):
    """Process Instacart departments data."""
    if not departments_file:
        logger.warning("No departments file provided, skipping")
        return
        
    df = load_csv_with_metadata(departments_file, 'instacart_departments')
    
    full_path = Path(output_path) / 'departments'
    full_path.mkdir(parents=True, exist_ok=True)
    
    df.to_parquet(
        full_path / 'departments.parquet',
        compression='snappy',
        index=False
    )
    
    logger.info(f"Saved {len(df)} departments to {full_path}")


def process_tickets(tickets_file: str, output_path: str):
    """Process synthetic support tickets data."""
    if not tickets_file:
        logger.warning("No tickets file provided, skipping")
        return
        
    df = load_csv_with_metadata(tickets_file, 'synthetic_tickets')
    
    # Convert created_at to datetime and extract date for partitioning
    df['created_at'] = pd.to_datetime(df['created_at'])
    df['created_date'] = df['created_at'].dt.date
    
    save_partitioned_parquet(df, output_path, ['created_date'], 'tickets')


def main():
    """Main entry point for bronze data loading."""
    parser = argparse.ArgumentParser(description='Load raw data to bronze layer')
    parser.add_argument('--events', help='Path to events CSV file')
    parser.add_argument('--orders', help='Path to orders CSV file')
    parser.add_argument('--order_products', help='Path to order_products CSV file')
    parser.add_argument('--products', help='Path to products CSV file')
    parser.add_argument('--aisles', help='Path to aisles CSV file')
    parser.add_argument('--departments', help='Path to departments CSV file')
    parser.add_argument('--tickets', help='Path to tickets CSV file')
    parser.add_argument('--out', required=True, help='Output directory for bronze layer')
    
    args = parser.parse_args()
    
    logger.info("Starting bronze data loading pipeline")
    
    try:
        # Create output directory
        Path(args.out).mkdir(parents=True, exist_ok=True)
        
        # Process each data source
        process_events(args.events, args.out)
        process_orders(args.orders, args.out)
        process_order_products(args.order_products, args.out)
        process_products(args.products, args.out)
        process_aisles(args.aisles, args.out)
        process_departments(args.departments, args.out)
        process_tickets(args.tickets, args.out)
        
        logger.info("Bronze data loading completed successfully")
        
    except Exception as e:
        logger.error(f"Bronze data loading failed: {e}")
        raise


if __name__ == '__main__':
    main()