#!/usr/bin/env python3
"""
Orchestration Pipeline

Supports both Airflow and Prefect orchestration frameworks.
Choose framework via ORCH environment variable.
"""

import os
from datetime import datetime, timedelta
from typing import Dict, Any

from dotenv import load_dotenv

# Load environment variables
load_dotenv()

ORCH = os.getenv('ORCH', 'airflow').lower()

if ORCH == 'airflow':
    from airflow import DAG
    from airflow.operators.python import PythonOperator
    from airflow.operators.bash import BashOperator
    from airflow.models import Variable
    
elif ORCH == 'prefect':
    from prefect import flow, task
    from prefect.task_runners import SequentialTaskRunner
    import subprocess

# Common configuration
DEFAULT_ARGS = {
    'owner': 'data-engineering',
    'depends_on_past': False,
    'start_date': datetime(2025, 1, 15),
    'email_on_failure': False,
    'email_on_retry': False,
    'retries': 1,
    'retry_delay': timedelta(minutes=5),
}

# Task definitions
def run_bronze_load(**context):
    """Load raw data to bronze layer."""
    import subprocess
    
    cmd = [
        'python', 'pipelines/load_to_bronze.py',
        '--events', 'data/retailrocket/events.csv.gz',
        '--orders', 'data/instacart/orders.csv.gz', 
        '--order_products', 'data/instacart/order_products.csv.gz',
        '--products', 'data/instacart/products.csv.gz',
        '--aisles', 'data/instacart/aisles.csv.gz',
        '--departments', 'data/instacart/departments.csv.gz',
        '--tickets', 'data/tickets/tickets.csv',
        '--out', 'object_store/bronze/'
    ]
    
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        raise Exception(f"Bronze load failed: {result.stderr}")
    
    print(f"Bronze load completed: {result.stdout}")


def run_ge_checkpoint(checkpoint_name: str):
    """Run Great Expectations checkpoint."""
    def _run_checkpoint(**context):
        import subprocess
        
        cmd = ['great_expectations', 'checkpoint', 'run', f'ge/checkpoints/{checkpoint_name}.yml']
        result = subprocess.run(cmd, capture_output=True, text=True)
        
        if result.returncode != 0:
            raise Exception(f"GE checkpoint {checkpoint_name} failed: {result.stderr}")
        
        print(f"GE checkpoint {checkpoint_name} passed: {result.stdout}")
    
    return _run_checkpoint


def run_dbt_command(command: str, select: str = None):
    """Run dbt command with optional model selection."""
    def _run_dbt(**context):
        import subprocess
        import os
        
        # Set dbt environment
        env = os.environ.copy()
        env['DBT_PROFILES_DIR'] = 'dbt/profiles'
        
        cmd = ['dbt', command, '--target', 'duckdb']
        if select:
            cmd.extend(['--select', select])
        
        result = subprocess.run(cmd, env=env, capture_output=True, text=True)
        
        if result.returncode != 0:
            raise Exception(f"dbt {command} failed: {result.stderr}")
        
        print(f"dbt {command} completed: {result.stdout}")
    
    return _run_dbt


def run_freshness_check(**context):
    """Check data freshness SLOs."""
    import subprocess
    import os
    
    env = os.environ.copy()
    env['DBT_PROFILES_DIR'] = 'dbt/profiles'
    
    cmd = ['dbt', 'source', 'freshness', '--target', 'duckdb']
    result = subprocess.run(cmd, env=env, capture_output=True, text=True)
    
    if result.returncode != 0:
        raise Exception(f"Freshness check failed: {result.stderr}")
    
    print(f"Freshness check passed: {result.stdout}")


# Airflow DAG Definition
if ORCH == 'airflow':
    
    dag = DAG(
        'lakehouse_daily',
        default_args=DEFAULT_ARGS,
        description='Daily lakehouse data pipeline',
        schedule_interval='0 2 * * *',  # Run daily at 2 AM
        catchup=False,
        tags=['lakehouse', 'data-engineering'],
    )
    
    # Task 1: Load bronze data
    bronze_load = PythonOperator(
        task_id='load_bronze',
        python_callable=run_bronze_load,
        dag=dag,
    )
    
    # Task 2: Validate bronze layer
    bronze_validation = PythonOperator(
        task_id='validate_bronze',
        python_callable=run_ge_checkpoint('bronze'),
        dag=dag,
    )
    
    # Task 3: Transform to silver layer
    silver_transform = PythonOperator(
        task_id='transform_silver',
        python_callable=run_dbt_command('build', 'staging'),
        dag=dag,
    )
    
    # Task 4: Validate silver layer
    silver_validation = PythonOperator(
        task_id='validate_silver',
        python_callable=run_ge_checkpoint('silver'),
        dag=dag,
    )
    
    # Task 5: Build gold marts
    gold_build = PythonOperator(
        task_id='build_gold',
        python_callable=run_dbt_command('build', 'marts'),
        dag=dag,
    )
    
    # Task 6: Run all tests
    run_tests = PythonOperator(
        task_id='run_tests',
        python_callable=run_dbt_command('test'),
        dag=dag,
    )
    
    # Task 7: Generate documentation
    generate_docs = PythonOperator(
        task_id='generate_docs',
        python_callable=run_dbt_command('docs', 'generate'),
        dag=dag,
    )
    
    # Task 8: Check freshness SLOs
    freshness_check = PythonOperator(
        task_id='check_freshness',
        python_callable=run_freshness_check,
        dag=dag,
    )
    
    # Define task dependencies
    bronze_load >> bronze_validation >> silver_transform >> silver_validation
    silver_validation >> gold_build >> run_tests >> generate_docs
    generate_docs >> freshness_check

# Prefect Flow Definition  
elif ORCH == 'prefect':
    
    @task
    def bronze_load_task():
        """Load raw data to bronze layer."""
        run_bronze_load()
    
    @task  
    def bronze_validation_task():
        """Validate bronze layer with Great Expectations."""
        run_ge_checkpoint('bronze')()
    
    @task
    def silver_transform_task():
        """Transform data to silver layer."""
        run_dbt_command('build', 'staging')()
    
    @task
    def silver_validation_task():
        """Validate silver layer with Great Expectations."""
        run_ge_checkpoint('silver')()
    
    @task
    def gold_build_task():
        """Build gold marts."""
        run_dbt_command('build', 'marts')()
    
    @task
    def test_task():
        """Run all dbt tests."""
        run_dbt_command('test')()
    
    @task
    def docs_task():
        """Generate dbt documentation."""
        run_dbt_command('docs', 'generate')()
    
    @task
    def freshness_task():
        """Check data freshness SLOs."""
        run_freshness_check()
    
    @flow(
        name="lakehouse-daily-flow",
        task_runner=SequentialTaskRunner(),
        description="Daily lakehouse data pipeline"
    )
    def LhFlow():
        """Main Prefect flow for daily data pipeline."""
        
        # Execute tasks in sequence
        bronze_result = bronze_load_task()
        bronze_validation_result = bronze_validation_task(wait_for=[bronze_result])
        silver_result = silver_transform_task(wait_for=[bronze_validation_result])
        silver_validation_result = silver_validation_task(wait_for=[silver_result])
        gold_result = gold_build_task(wait_for=[silver_validation_result])
        test_result = test_task(wait_for=[gold_result])
        docs_result = docs_task(wait_for=[test_result])
        freshness_result = freshness_task(wait_for=[docs_result])
        
        return {
            'bronze_loaded': bronze_result,
            'silver_transformed': silver_result, 
            'gold_built': gold_result,
            'tests_passed': test_result,
            'docs_generated': docs_result,
            'freshness_checked': freshness_result
        }


# CLI entry point
if __name__ == '__main__':
    if ORCH == 'prefect':
        # Run the Prefect flow
        result = LhFlow()
        print(f"Pipeline completed with result: {result}")
    else:
        print("For Airflow, this DAG should be placed in the Airflow DAGs directory")
        print("Run: airflow dags list | grep lakehouse_daily")