#!/usr/bin/env python3
"""
dbt Data Contracts Test Suite

Tests to verify that dbt models adhere to their defined contracts
and business rules.
"""

import os
import subprocess
import pytest
from pathlib import Path

# Test configuration
DBT_PROFILES_DIR = "dbt/profiles"
DBT_TARGET = "duckdb"
DBT_PROJECT_DIR = "dbt"


def run_dbt_command(command: list) -> subprocess.CompletedProcess:
    """Run a dbt command with proper environment setup."""
    env = os.environ.copy()
    env['DBT_PROFILES_DIR'] = DBT_PROFILES_DIR
    
    full_command = ['dbt'] + command + ['--target', DBT_TARGET]
    
    result = subprocess.run(
        full_command,
        capture_output=True,
        text=True,
        cwd=DBT_PROJECT_DIR,
        env=env
    )
    
    return result


class TestDataContracts:
    """Test data contracts and schema enforcement."""
    
    def test_staging_models_compile(self):
        """Test that all staging models compile successfully."""
        result = run_dbt_command(['compile', '--select', 'staging'])
        
        assert result.returncode == 0, f"Staging models failed to compile: {result.stderr}"
    
    def test_marts_models_compile(self):
        """Test that all marts models compile successfully."""
        result = run_dbt_command(['compile', '--select', 'marts'])
        
        assert result.returncode == 0, f"Marts models failed to compile: {result.stderr}"
    
    def test_staging_contracts_enforced(self):
        """Test that staging models with contracts enforce them properly."""
        result = run_dbt_command(['run', '--select', 'staging'])
        
        assert result.returncode == 0, f"Staging contracts enforcement failed: {result.stderr}"
    
    def test_all_tests_pass(self):
        """Test that all dbt tests pass."""
        result = run_dbt_command(['test'])
        
        # Check if there are any test failures
        if result.returncode != 0:
            # Parse the output to understand what failed
            output_lines = result.stdout.split('\n')
            failure_lines = [line for line in output_lines if 'FAIL' in line or 'ERROR' in line]
            
            pytest.fail(f"dbt tests failed:\n{chr(10).join(failure_lines)}\n\nFull output:\n{result.stdout}")
    
    def test_source_freshness(self):
        """Test that source data is within freshness thresholds."""
        result = run_dbt_command(['source', 'freshness'])
        
        # Freshness warnings are acceptable, but errors are not
        if result.returncode != 0:
            # Check if this is just warnings vs actual errors
            if 'ERROR' in result.stdout:
                pytest.fail(f"Source freshness check failed with errors: {result.stdout}")
    
    def test_model_schema_consistency(self):
        """Test that model schemas are consistent with expectations."""
        # Run docs generate to validate schema
        result = run_dbt_command(['docs', 'generate'])
        
        assert result.returncode == 0, f"Schema documentation generation failed: {result.stderr}"
        
        # Check that manifest.json was created
        manifest_path = Path(DBT_PROJECT_DIR) / "target" / "manifest.json"
        assert manifest_path.exists(), "dbt manifest.json was not generated"


class TestBusinessLogic:
    """Test business logic and data quality rules."""
    
    def test_no_negative_amounts(self):
        """Test that no orders have negative amounts."""
        result = run_dbt_command(['test', '--select', 'test_name:orders_have_positive_revenue'])
        
        assert result.returncode == 0, "Found orders with negative or zero amounts"
    
    def test_reasonable_session_durations(self):
        """Test that session durations are within reasonable bounds."""
        result = run_dbt_command(['test', '--select', 'test_name:sessions_have_reasonable_duration'])
        
        assert result.returncode == 0, "Found sessions with unreasonable durations"
    
    def test_customer_segment_consistency(self):
        """Test that customer segments align with order counts."""
        result = run_dbt_command(['test', '--select', 'test_name:customer_segments_are_consistent'])
        
        assert result.returncode == 0, "Found inconsistent customer segmentation"


class TestDataLineage:
    """Test data lineage and dependencies."""
    
    def test_lineage_completeness(self):
        """Test that all models have proper lineage."""
        result = run_dbt_command(['ls', '--select', '+fct_orders'])
        
        assert result.returncode == 0, "Failed to trace lineage for fct_orders"
        
        # Check that key dependencies are included
        output = result.stdout
        assert 'stg_orders' in output, "Missing stg_orders dependency"
        assert 'stg_order_products' in output, "Missing stg_order_products dependency"
        assert 'stg_products' in output, "Missing stg_products dependency"
    
    def test_no_circular_dependencies(self):
        """Test that there are no circular dependencies in the model graph."""
        result = run_dbt_command(['compile'])
        
        assert result.returncode == 0, f"Model compilation failed, possible circular dependency: {result.stderr}"


class TestPerformance:
    """Test model performance and efficiency."""
    
    def test_staging_models_run_fast(self):
        """Test that staging models complete within reasonable time."""
        import time
        
        start_time = time.time()
        result = run_dbt_command(['run', '--select', 'staging'])
        end_time = time.time()
        
        assert result.returncode == 0, f"Staging models failed to run: {result.stderr}"
        
        duration = end_time - start_time
        assert duration < 60, f"Staging models took too long to run: {duration:.2f} seconds"
    
    def test_marts_models_run_fast(self):
        """Test that mart models complete within reasonable time."""
        import time
        
        start_time = time.time()
        result = run_dbt_command(['run', '--select', 'marts'])
        end_time = time.time()
        
        assert result.returncode == 0, f"Mart models failed to run: {result.stderr}"
        
        duration = end_time - start_time
        assert duration < 120, f"Mart models took too long to run: {duration:.2f} seconds"


if __name__ == '__main__':
    # Run tests when script is executed directly
    pytest.main([__file__, '-v'])