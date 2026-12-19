# MetroEats | ALY 6600 Milestone 3

A BigQuery/dbt dimensional warehouse for the five original MetroEats source tables in `aly6600-510203.Milestone1`. The project reads raw data; do not overwrite Milestone1 or Milestone1_3nf.

## 1. Deploy in dbt Cloud
1. Extract this ZIP. Create an empty **private** GitHub repository (e.g. metroeats-dbt) and upload the contents of the `metro_eats_dbt` directory at repository root (the root must contain `dbt_project.yml`). Do not upload the source CSVs, credentials, local profiles, or access tokens. If the project already has a repo, use a new branch and merge only after tests pass.
2. Use dbt Core 1.10.5 or newer / a compatible dbt Cloud release track (generic tests use the nested arguments syntax). In dbt Cloud, create/connect a project using that repository and configure its BigQuery connection. Project: **aly6600-510203**. Development dataset: **Milestone3** (or your own development dataset). Location must match the actual source dataset, not an assumed region. The connection needs permission to read Milestone1, create/write the target dataset and run jobs. The example OAuth profile is for dbt Core, not Cloud.
3. Open the dbt development IDE, initialize the workspace and select your branch. In the command bar run each command in order:
   ```bash
   dbt debug
   dbt run --select staging
   dbt snapshot
   dbt run
   dbt test
   dbt docs generate
   ```
   On future runs, `dbt build` can execute the full DAG in dependency order. Stage first for the explicit snapshot command. Both snapshot tables must persist between runs; never full-refresh/drop them just to rerun.
4. Capture genuine screenshots of the successful **dbt run**, **dbt snapshot**, **dbt test** summary (zero errors/failures), and dbt lineage/DAG in Catalog or IDE. If a command fails, capture the error and fix the cause before submitting. No run screenshots are included in the package because no live dbt account has been accessed.
5. Run the three queries in `analyses/` via dbt preview (ref resolves your target), or the standalone `analytical_window_queries.sql` in BigQuery. Change the target dataset in the standalone SQL if your dev schema is not literally Milestone3. Save a screenshot showing SQL and result for each query.
6. Commit/push the branch and provide your actual GitHub repository link to Canvas. Grant the instructor read access if the repository is private. Never publish source records or secrets.

## 2. Model contract
- Five staging views: only casting, trimming, case normalization, renaming. Missing discounts/tips remain null.
- Intermediate views deduplicate source lines after standardizing them, synthesize a deterministic line fingerprint and ordinal, reconstruct order headers, resolve dimension keys and calculate the approved measures.
- Two SCD Type 2 snapshots (check strategy; no reliable source updated_at): customer loyalty tier; restaurant commission rate and active flag. One prehistory placeholder per natural ID prevents pretending the currently observed tier or commission was true in 2024. Effective intervals are half-open; snapshot capture timestamps are observation timestamps, not actual event dates. DATETIME is interpreted as UTC solely for this technical join because the true timezone is absent. Names/current-profile fields use Type 1. Removing master IDs entirely is not supported by this implementation: snapshot hard deletes are ignored and NOT NULL tests surface missing master descriptors; production would require a source deletion policy.
- Six conformed dimensions and two fact tables. fct_order_lines is a deduplicated line fact (5,008 initial rows); fct_orders is a separate order fact (2,600 rows). Do not join facts directly: aggregate independently before comparisons. Use line fact for amount and item questions; order fact for order/tip/cancellation counts.
- Quantity 99 remains in audit gross but contributes zero to validated and delivered gross. Cancelled lines remain in recorded/validated gross but not delivered amounts. Missing discount contributes zero *only* to estimated delivered net; do not interpret this as observed net revenue. Tip stays nullable and is recorded once per order (including cancelled orders; not necessarily paid).
- Menu catalog restaurant ID is audit-only, not an FK. Fact restaurant comes from the order. All restaurant IDs retained; 41/42 have no orders and are possible duplicates, not silently merged.
- Use the natural ID or current tier for retrospective cohort analyses; order-time loyalty is unknown for all pre-snapshot orders. The existing data has no actual historical versions. Initial dimension rows expected: customer 400, restaurant 84 (prehistory plus observed versions), items 150, drivers 30, dates 401, context 6.
- Source order_id + item_id is not unique. The content-derived line fingerprint is stable for an unchanged row but changes on correction; source lacks a true line ID. Ordinal can change when lines change.

## 3. DDL and tests
The standalone `star_schema_ddl.sql` is a design deliverable. **Do not pre-create or overwrite dbt-managed marts with it.** The BigQuery table build materialization creates the physical tables. DDL declares intended NOT NULL columns and unenforced PK/FK metadata. The runtime assurance is provided by dbt tests (127 generic tests plus nine singular business rules, with annotations). Schema contracts/constraints are documented here rather than enforced by dbt's CTAS. To use metadata constraints in a later production deployment, add them only after integrity checks pass and preserve them with appropriate materialization hooks.

## 4. Independent validation
`validation/validate_csv.py` reconstructs analogous marts from the five supplied CSVs and executes the three analytical queries in SQLite using only ref-name substitution. It independently evaluates the YAML test semantics and business invariants. It is not dbt execution, does not recreate dbt snapshot IDs and does not connect to BigQuery. Use Python with pandas and PyYAML:

```bash
python validation/validate_csv.py /path/to/five/csvs ./validation_results
```

The included aggregated local validation results are evidence of independent checking only. Initial independent validation: 140/140 checks pass (127 generic semantics, nine business rules, one simulated SCD change, three query executions).

## 5. Documentation and final defense
Read the separate Milestone 3 design report and ERD for the Kimball reasoning, attribute-level SCD decisions, Q&A and one-page Evolution Note #2. Update the evidence/report with your actual BigQuery/dbt execution results before submission. Defend the decisions in your own words; the code and design are a working draft for you to inspect, understand, and test.

Official documentation:
- https://docs.getdbt.com/docs/build/snapshots
- https://docs.getdbt.com/docs/build/data-tests
- https://docs.cloud.google.com/bigquery/docs/primary-foreign-keys
