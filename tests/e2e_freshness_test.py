#!/usr/bin/env python3
"""
End-to-End Freshness Test

Tests the complete data pipeline from bronze to gold and validates
freshness SLOs are met.
"""

import os
import json
import subprocess
from datetime import datetime, timedelta
from pathlib import Path
import pytest


class TestFreshnessSLO:
    """Test data freshness Service Level Objectives."""
    
    def setup_method(self):
        """Setup test environment."""
        self.dbt_profiles_dir = "dbt/profiles"
        self.dbt_target = "duckdb"
        self.dbt_project_dir = "dbt"
        
        # SLO thresholds (from project.yaml)
        self.freshness_slo_minutes = 15
        self.test_pass_rate_threshold = 99.0
    
    def run_dbt_command(self, command: list) -> subprocess.CompletedProcess:
        """Run a dbt command with proper environment setup."""
        env = os.environ.copy()
        env['DBT_PROFILES_DIR'] = self.dbt_profiles_dir
        
        full_command = ['dbt'] + command + ['--target', self.dbt_target]
        
        result = subprocess.run(
            full_command,
            capture_output=True,
            text=True,
            cwd=self.dbt_project_dir,
            env=env
        )
        
        return result
    
    def test_source_freshness_slo(self):
        """Test that source data meets freshness SLO."""
        result = self.run_dbt_command(['source', 'freshness', '--output', 'json'])
        
        if result.returncode != 0:
            pytest.fail(f"Source freshness check failed: {result.stderr}")
        
        # Parse freshness results
        try:
            freshness_results = []
            for line in result.stdout.split('\n'):
                if line.strip().startswith('{') and 'freshness' in line:
                    freshness_results.append(json.loads(line))
            
            # Check each source for freshness violations
            violations = []
            for result_line in freshness_results:
                if result_line.get('type') == 'source_freshness':
                    data = result_line.get('data', {})
                    status = data.get('status')
                    source_name = data.get('unique_id', 'unknown')
                    
                    if status == 'error':
                        violations.append(f"{source_name}: freshness ERROR (exceeds SLO)")
                    elif status == 'warn':
                        # Check if warning exceeds our SLO
                        max_loaded_at = data.get('max_loaded_at')
                        if max_loaded_at:
                            try:
                                loaded_time = datetime.fromisoformat(max_loaded_at.replace('Z', '+00:00'))
                                time_diff = datetime.now() - loaded_time.replace(tzinfo=None)
                                if time_diff.total_seconds() / 60 > self.freshness_slo_minutes:
                                    violations.append(f"{source_name}: exceeds {self.freshness_slo_minutes}min SLO")
                            except Exception:
                                pass  # Skip parsing errors
            
            if violations:
                pytest.fail(f"Freshness SLO violations:\n" + "\n".join(violations))
                
        except Exception as e:
            # If JSON parsing fails, check for obvious errors in output
            if 'ERROR' in result.stdout:
                pytest.fail(f"Freshness check found errors: {result.stdout}")
    
    def test_end_to_end_pipeline_freshness(self):
        """Test complete pipeline execution and measure total latency."""
        start_time = datetime.now()
        
        # Run the complete pipeline
        steps = [
            (['run', '--select', 'staging'], "Silver layer transformation"),
            (['run', '--select', 'marts'], "Gold layer transformation"),
            (['test'], "Data quality tests")
        ]
        
        for command, description in steps:
            result = self.run_dbt_command(command)
            if result.returncode != 0:
                pytest.fail(f"{description} failed: {result.stderr}")
        
        end_time = datetime.now()
        total_duration = (end_time - start_time).total_seconds() / 60
        
        # Pipeline should complete within SLO
        pipeline_slo_minutes = 30  # Allow more time for full pipeline
        if total_duration > pipeline_slo_minutes:
            pytest.fail(f"Pipeline took {total_duration:.1f} minutes, exceeds {pipeline_slo_minutes}min SLO")
    
    def test_data_quality_pass_rate(self):
        """Test that data quality tests meet pass rate SLO."""
        result = self.run_dbt_command(['test', '--output', 'json'])
        
        # Parse test results
        total_tests = 0
        passed_tests = 0
        failed_tests = []
        
        try:
            for line in result.stdout.split('\n'):
                if line.strip().startswith('{') and 'test' in line:
                    test_result = json.loads(line)
                    if test_result.get('type') == 'test':
                        total_tests += 1
                        data = test_result.get('data', {})
                        status = data.get('status')
                        test_name = data.get('unique_id', 'unknown')
                        
                        if status == 'pass':
                            passed_tests += 1
                        else:
                            failed_tests.append(f"{test_name}: {status}")
        
        except Exception:
            # Fallback to checking return code if JSON parsing fails
            if result.returncode == 0:
                # All tests passed
                pass_rate = 100.0
            else:
                # Some tests failed, but we can't determine exact rate
                pytest.fail(f"Some tests failed, cannot determine exact pass rate: {result.stdout}")
                return
        
        if total_tests > 0:
            pass_rate = (passed_tests / total_tests) * 100
            
            if pass_rate < self.test_pass_rate_threshold:
                pytest.fail(
                    f"Test pass rate {pass_rate:.1f}% below SLO of {self.test_pass_rate_threshold}%\n"
                    f"Failed tests:\n" + "\n".join(failed_tests)
                )
        else:
            pytest.fail("No tests found to evaluate pass rate")
    
    def test_bronze_to_gold_latency(self):
        """Test latency from bronze ingestion to gold availability."""
        # This is a simplified test - in production, you'd check actual timestamps
        # from the data pipeline to measure true end-to-end latency
        
        start_time = datetime.now()
        
        # Simulate bronze data load (would be actual pipeline trigger in production)
        result = self.run_dbt_command(['run', '--select', 'staging'])
        if result.returncode != 0:
            pytest.fail(f"Bronze to silver transformation failed: {result.stderr}")
        
        # Run gold layer
        result = self.run_dbt_command(['run', '--select', 'marts'])
        if result.returncode != 0:
            pytest.fail(f"Silver to gold transformation failed: {result.stderr}")
        
        end_time = datetime.now()
        transformation_latency = (end_time - start_time).total_seconds() / 60
        
        # Transformation should complete within SLO
        transformation_slo_minutes = 10
        if transformation_latency > transformation_slo_minutes:
            pytest.fail(
                f"Bronze to gold transformation took {transformation_latency:.1f} minutes, "
                f"exceeds {transformation_slo_minutes}min SLO"
            )
    
    def test_documentation_freshness(self):
        """Test that documentation is up to date."""
        # Generate fresh documentation
        result = self.run_dbt_command(['docs', 'generate'])
        
        if result.returncode != 0:
            pytest.fail(f"Documentation generation failed: {result.stderr}")
        
        # Check that key documentation files exist and are recent
        docs_files = [
            Path(self.dbt_project_dir) / "target" / "manifest.json",
            Path(self.dbt_project_dir) / "target" / "catalog.json"
        ]
        
        for file_path in docs_files:
            if not file_path.exists():
                pytest.fail(f"Documentation file missing: {file_path}")
            
            # Check file age
            file_age = datetime.now() - datetime.fromtimestamp(file_path.stat().st_mtime)
            if file_age.total_seconds() > 3600:  # 1 hour
                pytest.fail(f"Documentation file is stale: {file_path}")


if __name__ == '__main__':
    # Run tests when script is executed directly
    pytest.main([__file__, '-v'])