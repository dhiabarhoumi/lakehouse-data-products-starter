FROM python:3.10-slim

# Install system dependencies
RUN apt-get update && apt-get install -y \
    gcc \
    g++ \
    make \
    git \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Set working directory
WORKDIR /app

# Copy requirements and install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY . .

# Create necessary directories
RUN mkdir -p object_store/bronze warehouses/duckdb logs

# Set environment variables
ENV PYTHONPATH=/app
ENV DBT_PROFILES_DIR=/app/dbt/profiles
ENV WAREHOUSE=duckdb

# Install dbt dependencies
RUN cd dbt && dbt deps --profiles-dir profiles --target duckdb

# Expose port for dbt docs
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 \
    CMD python -c "import duckdb; print('OK')" || exit 1

# Default command
CMD ["python", "pipelines/orchestrate.py"]

# Labels for metadata
LABEL org.opencontainers.image.title="Lakehouse Data Products Starter Kit"
LABEL org.opencontainers.image.description="Production-ready data platform with dbt, Great Expectations, and modern data stack"
LABEL org.opencontainers.image.version="1.0.0"
LABEL org.opencontainers.image.vendor="Data Engineering Team"