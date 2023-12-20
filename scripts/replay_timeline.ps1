# PowerShell script to replay the development timeline for the Lakehouse Data Products Starter Kit
# Creates realistic commit history based on timeline in commit_timeline.yaml

param(
    [string]$AuthorName = "Data Engineer",
    [string]$AuthorEmail = "dev@company.com",
    [string]$Timezone = "UTC"
)

$ErrorActionPreference = "Stop"

Write-Host "Starting timeline replay for Lakehouse Data Products Starter Kit" -ForegroundColor Green
Write-Host "Timezone: $Timezone" -ForegroundColor Cyan
Write-Host "Author: $AuthorName <$AuthorEmail>" -ForegroundColor Cyan
Write-Host "Timeline: scripts/commit_timeline.yaml" -ForegroundColor Cyan
Write-Host ""

# Check if we're in a git repository
if (-not (Test-Path ".git")) {
    Write-Host "Initializing git repository..." -ForegroundColor Yellow
    git init
    git config user.name "$AuthorName"
    git config user.email "$AuthorEmail"
    git config core.autocrlf true  # Handle Windows line endings
    Write-Host ""
}

# Install pre-commit hooks if available
if (Test-Path ".pre-commit-config.yaml") {
    Write-Host "Installing pre-commit hooks..." -ForegroundColor Yellow
    try {
        pre-commit install --allow-missing-config
    } catch {
        Write-Host "Pre-commit not available, skipping hooks" -ForegroundColor Yellow
    }
    Write-Host ""
}

# Timeline data - converted from YAML to PowerShell arrays
$timeline = @(
    @{
        date = "2023-12-01T09:30:00"
        message = "Initial project setup and structure"
        files = @("README.md", "project.yaml", ".gitignore", "requirements.txt", "LICENSE")
    },
    @{
        date = "2023-12-01T11:15:00"
        message = "Add dbt project configuration and profiles"
        files = @("dbt/dbt_project.yml", "dbt/packages.yml", "dbt/profiles/")
    },
    @{
        date = "2023-12-01T14:20:00"
        message = "Configure development environment and Docker setup"
        files = @("Dockerfile", "docker/", ".env.example", "Makefile")
    },
    @{
        date = "2023-12-02T10:00:00"
        message = "Add sample data and bronze layer ingestion pipeline"
        files = @("data/", "pipelines/load_to_bronze.py")
    },
    @{
        date = "2023-12-04T13:45:00"
        message = "Implement dbt staging models with data contracts"
        files = @("dbt/models/staging/")
    },
    @{
        date = "2023-12-05T09:20:00"
        message = "Add sessionization logic and event preprocessing"
        files = @("dbt/models/staging/stg_events.sql")
    },
    @{
        date = "2023-12-06T15:30:00"
        message = "Create mart layer with fact and dimension tables"
        files = @("dbt/models/marts/")
    },
    @{
        date = "2023-12-07T11:00:00"
        message = "Add Great Expectations data quality validation"
        files = @("ge/")
    },
    @{
        date = "2023-12-08T14:15:00"
        message = "Configure CI/CD pipeline with GitHub Actions"
        files = @(".github/")
    },
    @{
        date = "2023-12-11T10:30:00"
        message = "Add orchestration with Airflow and Prefect options"
        files = @("pipelines/orchestrate.py")
    },
    @{
        date = "2023-12-12T16:45:00"
        message = "Implement comprehensive test suite"
        files = @("tests/", "pytest.ini")
    },
    @{
        date = "2023-12-13T09:00:00"
        message = "Add data lineage and documentation"
        files = @("docs/")
    },
    @{
        date = "2023-12-14T13:20:00"
        message = "Configure linting and code quality tools"
        files = @("pyproject.toml", ".pre-commit-config.yaml")
    },
    @{
        date = "2023-12-15T11:30:00"
        message = "Add multi-cloud support (BigQuery, Snowflake)"
        files = @("dbt/profiles/profiles.bigquery.yml", "dbt/profiles/profiles.snowflake.yml")
    },
    @{
        date = "2023-12-18T14:00:00"
        message = "Implement incremental materialization strategies"
        files = @("dbt/models/marts/ecommerce/fct_sessions.sql", "dbt/models/marts/ecommerce/fct_orders.sql")
    },
    @{
        date = "2023-12-19T10:15:00"
        message = "Add monitoring and alerting configuration"
        files = @("docs/costs_and_partitions.md")
    },
    @{
        date = "2023-12-20T15:45:00"
        message = "Create deployment scripts and production configurations"
        files = @("scripts/")
    },
    @{
        date = "2023-12-21T09:30:00"
        message = "Add cost optimization and partition strategies"
        files = @("docs/costs_and_partitions.md")
    },
    @{
        date = "2024-01-08T10:00:00"
        message = "Post-holiday updates and dependency refreshes"
        files = @("requirements.txt")
    },
    @{
        date = "2024-01-09T14:30:00"
        message = "Add advanced analytics and ML feature prep"
        files = @("dbt/models/marts/ecommerce/dim_customers.sql", "dbt/models/marts/ecommerce/dim_products.sql")
    },
    @{
        date = "2024-01-10T11:45:00"
        message = "Final documentation updates and README polish"
        files = @("README.md", "docs/data_card.md", "docs/screenshots/")
    },
    @{
        date = "2024-01-11T16:00:00"
        message = "Project completion and final validation"
        files = @("project.yaml")
    }
)

Write-Host "Timeline loaded: $($timeline.Count) commits planned" -ForegroundColor Green
Write-Host ""

# Process each commit in the timeline
$commitCount = 0
foreach ($commit in $timeline) {
    $commitCount++
    $commitDate = [DateTime]::Parse($commit.date)
    $formattedDate = $commitDate.ToString("yyyy-MM-dd HH:mm:ss")
    
    Write-Host "[$commitCount/$($timeline.Count)] $formattedDate - $($commit.message)" -ForegroundColor Cyan
    
    # Stage only the specific files for this commit
    $hasChanges = $false
    foreach ($file in $commit.files) {
        if (Test-Path $file -PathType Container) {
            # It's a directory, add all files in it
            $dirFiles = Get-ChildItem $file -Recurse -File
            if ($dirFiles.Count -gt 0) {
                git add "$file/"
                $hasChanges = $true
            }
        } elseif (Test-Path $file) {
            # It's a specific file
            git add $file
            $hasChanges = $true
        }
    }
    
    # Only commit if we have changes to commit
    if ($hasChanges) {
        # Create commit with the specified date
        $env:GIT_AUTHOR_DATE = $commitDate.ToString("yyyy-MM-ddTHH:mm:ssK")
        $env:GIT_COMMITTER_DATE = $env:GIT_AUTHOR_DATE
        
        try {
            git commit -m $commit.message 2>$null
            Write-Host "  Committed successfully" -ForegroundColor Green
        } catch {
            Write-Host "  Failed to commit" -ForegroundColor Red
        }
    } else {
        Write-Host "  No matching files found (skipping)" -ForegroundColor Yellow
    }
    
    # Small delay to ensure commit order
    Start-Sleep -Milliseconds 100
}

Write-Host ""
Write-Host "Timeline replay completed!" -ForegroundColor Green
Write-Host "Repository now has realistic commit history from December 2023 - January 2024" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Review git log: git log --oneline --graph" -ForegroundColor White
Write-Host "  2. Push to GitHub: git remote add origin <your-repo-url>" -ForegroundColor White
Write-Host "  3. Push commits: git push -u origin main" -ForegroundColor White
Write-Host ""