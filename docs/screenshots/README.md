# Architecture Diagram Placeholder

This directory contains architecture diagrams and screenshots for the Lakehouse Data Products Starter Kit.

## Files

- `architecture.png` - System architecture overview
- `lineage.png` - dbt data lineage graph  
- `dashboard_example.png` - Sample dashboard screenshot
- `ge_validation_report.png` - Great Expectations validation results

## Generating Diagrams

To generate actual diagrams:

1. **dbt Lineage**: 
   ```bash
   dbt docs generate
   dbt docs serve
   # Screenshot the lineage graph at http://localhost:8080
   ```

2. **Architecture Diagram**: Use tools like:
   - draw.io
   - Lucidchart
   - PlantUML
   - Mermaid

3. **Great Expectations Reports**:
   ```bash
   great_expectations checkpoint run ge/checkpoints/bronze.yml
   # Reports generated in uncommitted/data_docs/
   ```

## Placeholder Content

For this demo, placeholder images would typically show:
- Data flow from bronze → silver → gold
- dbt model dependencies
- Great Expectations validation results
- Example analytics dashboard