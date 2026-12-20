# MetroEats Food Delivery Analytics

**ALY 6600 — Data Warehousing & Querying | Final Project, Milestone 4**  
**Jean Bosco Bihinda | Northeastern University | December 2026**

MetroEats is an end-to-end dimensional analytics project that transforms five course-provided food-delivery source tables into a tested BigQuery warehouse using dbt, then connects Power BI to the dimensional marts through DirectQuery. The project supports decisions about sales, restaurant partnerships, order cancellations, menu performance, and customer segmentation.

**Repository:** [jbbihinda/metroeats-dbt](https://github.com/jbbihinda/metroeats-dbt)

## Contents

1. [Business problem and project evolution](#1-business-problem-and-project-evolution)
2. [Data sources and profiling](#2-data-sources-and-profiling)
3. [Dimensional model](#3-dimensional-model)
4. [Slowly changing dimensions (SCD)](#4-slowly-changing-dimensions-scd)
5. [dbt pipeline and DAG](#5-dbt-pipeline-and-dag)
6. [Testing and reconciliation](#6-testing-and-reconciliation)
7. [Power BI dashboard](#7-power-bi-dashboard)
8. [Findings and recommendations](#8-findings-and-recommendations)
9. [Assumptions and limitations](#9-assumptions-and-limitations)
10. [Reproduce the project](#10-reproduce-the-project)
11. [Repository structure and references](#11-repository-structure-and-references)

## 1. Business problem and project evolution

MetroEats managers need a consistent way to monitor delivered gross sales, order activity and operational reliability. Raw order data repeats order-level values on multiple item lines and contains anomalous quantities and duplicate records. Simply summing the raw data would overstate sales and tips; using current customer or restaurant attributes as if they were historical would misrepresent past transactions.

The primary stakeholders are executive management, restaurant partnership managers, operations managers and analytics teams. The central question is: **Where should MetroEats focus its sales and operational improvement efforts, using validated transaction data?**

| Milestone | Deliverable and purpose |
|---|---|
| M1 | Source profiling, data quality assessment, strict third-normal-form (3NF) model and Design Decision Log established the source grain and identified anomalies. |
| M2 | Analytical SQL, normalized/flat query comparison and Evolution Note #1 explored business questions and the trade-off between integrity and analytical simplicity. |
| M3 | Kimball dimensional design, separate fact grains, dbt transformations, SCD snapshots, tests and analytical window queries converted the decisions into a reproducible warehouse. |
| M4 | Interactive Power BI report queries the dimensional marts, communicates reconciled measures, and connects business insights to specific actions. |

The M2 normalized-versus-flat comparison reduced four joins to zero across three comparative queries (41 versus 34 SQL lines). This demonstrated reduced query complexity, not a measured runtime or cost improvement. M3 retains reusable dimensions and historical keys rather than duplicating full descriptors throughout a flat table.

## 2. Data sources and profiling

Source: five MetroEats CSV extracts supplied for the course and loaded into **Google BigQuery**, project `aly6600-510203`, dataset `Milestone1`. The extract covers January 2024 through the incomplete February 2025 reporting period. The prior normalized dataset, `Milestone1_3nf`, is preserved; dbt reads the original source tables and writes to `Milestone3`.

| Raw source table | Initial rows | Grain / contents |
|---|---:|---|
| `fp_orders` | 5,011 | Order item line; selling price, quantity, discount, order status and repeated order attributes |
| `fp_customers` | 200 | Customer master; identity, profile geography and loyalty |
| `fp_restaurants` | 42 | Restaurant master; branch, cuisine, location, commission rate and active flag |
| `fp_menu_items` | 150 | Menu item catalog; category, base price and catalog restaurant ID |
| `fp_drivers` | 30 | Driver master; identity, vehicle, region and status |
| **Total** | **5,433** | Five source tables |

The data contains 2,600 distinct orders. Keys/identifiers use appropriate integer or string types; monetary values in the warehouse are BigQuery NUMERIC; ZIP codes remain STRING to preserve leading zeros; source order timestamps are DATETIME without a documented timezone.

### Profiling decisions that shape the final report

- **Duplicates:** Three confirmed duplicate lines are removed after type and label standardization. There are 23 repeated order/item pairs, so `order_id + item_id` is not a valid line key. The line fingerprint is a deterministic hash of standardized content, with a deterministic within-order ordinal.
- **Anomalous quantities:** 62 quantity-99 lines are retained with a quality flag. These lines account for approximately 46.8% of raw line gross. They contribute zero to validated gross and delivered measures until their meaning is confirmed.
- **Tips:** Tips are order-level, repeated on raw item lines. The companion order fact stores each tip once; missing tips remain NULL, not zero.
- **Discounts:** 782 deduplicated lines have missing discounts. Only the estimated delivered-net measure assumes zero for missing discounts; the original NULL and flag are preserved.
- **Restaurant attribution:** 4,880 of 5,008 deduplicated lines have an order restaurant different from the menu-catalog restaurant. Actual order restaurant controls sales attribution. All 42 restaurant IDs are retained; IDs 41/42 have no orders and are possible duplicates, not proven merges.
- **Historical context:** Signup dates and current active/loyalty fields cannot establish transaction-time status. This motivates observed SCD history and explicit unknown prehistory.
- **Partial month:** February 2025 is incomplete. The monthly chart excludes incomplete periods using the date dimension; overall KPIs retain all source-period transactions.

## 3. Dimensional model

The Kimball four-step approach selected food-ordering and delivery assignment as the business process, declared the grains, identified dimensions, and defined additive measures. The warehouse is a fact constellation: two stars sharing conformed dimensions.

**Fact grains:** one deduplicated menu-item line per row in `fct_order_lines`; one unique order per row in `fct_orders`. The companion fact prevents fan-out of order counts and tips. The degenerate `order_id` supports traceability, but the facts must not be directly joined before independent aggregation.

```mermaid
flowchart LR
  C[dim_customer] --> L[fct_order_lines]
  C --> O[fct_orders]
  R[dim_restaurant] --> L
  R --> O
  D[dim_date] --> L
  D --> O
  V[dim_driver] --> L
  V --> O
  X[dim_order_context] --> L
  X --> O
  M[dim_menu_item] --> L
```

All 11 relationships are one-to-many from the matching dimension surrogate key to the fact foreign key. There is no fact-to-fact or menu-to-restaurant dimension relationship. In Power BI, relationships are active, with single-direction filtering from dimension to fact.

| Mart in `Milestone3` | Primary key | Initial verified rows | Analytical purpose |
|---|---|---:|---|
| `dim_customer` | `customer_key` | 400 | Customer identity, current/observed loyalty and profile |
| `dim_restaurant` | `restaurant_key` | 84 | Restaurant branch, brand, cuisine, city and contract context |
| `dim_menu_item` | `menu_item_key` | 150 | Item, category, current reference price, price band |
| `dim_driver` | `driver_key` | 30 | Driver identity and current master descriptors |
| `dim_date` | `date_key` | 401 | Calendar year, quarter, month, date and partial-month flag |
| `dim_order_context` | `context_key` | 6 | Payment and status combination (junk dimension) |
| `fct_order_lines` | `order_line_key` | 5,008 | Line-grain quantity, selling price, gross, discount, quality flags |
| `fct_orders` | `order_key` | 2,600 | Order-grain order counts, cancellations and recorded tips |

Customer and restaurant counts include one unknown-prehistory member and one initially observed version per natural ID. Counts can grow with new SCD versions.

### Measurement contract

| Measure / column | Source and interpretation |
|---|---|
| Recorded gross | Line total after deduplication; includes cancellation and anomalous lines for audit |
| Validated gross | Recorded gross except flagged quantity-99 lines; cancellation still included |
| Delivered gross | Non-anomalous recorded gross only for delivered orders; zero otherwise |
| Estimated delivered net | Delivered gross minus known line discount, assuming zero for missing discounts; not actual net revenue |
| Order count / cancelled count | 1 per order / 1 per cancelled order, respectively, from `fct_orders` |
| Cancellation rate | Sum of cancelled order count divided by sum of order count; recalculate under the current filter context |
| Recorded tip | Nullable tip once per order, including cancelled orders; not necessarily paid |

Quantities and monetary totals at their correct grain are additive. Unit price, cancellation rate, average order value and average tip are non-additive; recompute ratios from base totals. Order counts derived from line data are not additive across item categories. The item dimension filters only the line fact, so item-level order reach requires a distinct-order computation at the line grain, not the separate order-count measure.

The full [ERD](MetroEats_Star_Schema_ERD.pdf), [DBML](star_schema.dbml) and [design DDL](star_schema_ddl.sql) document keys and cardinalities. BigQuery PK/FK metadata is not enforced; the dbt tests validate integrity. The design DDL is for documentation, not a script to overwrite dbt-managed marts.

## 4. Slowly changing dimensions (SCD)

| Dimension / attributes | Strategy | Rationale |
|---|---|---|
| Customer natural ID | Type 0 | Maintain stable identity |
| Customer loyalty tier | Type 2 | Preserve observed tier changes rather than overwriting history |
| Current loyalty tier, name, geography and signup date | Type 1 | Correct current master descriptors; current-tier cohort analysis is retrospective |
| Restaurant natural ID | Type 0 | Retain distinct restaurant identities |
| Restaurant commission rate and active flag | Type 2 | Preserve observed contract/status changes without repricing historical sales |
| Restaurant name, brand, cuisine, location and current rate/status | Type 1 | Current descriptors; not historical values |
| Menu item and driver natural IDs | Type 0 | Stable source identity |
| Menu catalog and driver descriptors | Type 1 | Correct current attributes; historical selling price is on the line fact |
| Calendar and payment/status combination | Type 0 except coverage flag | Deterministic calendar and immutable context combinations; update partial-period flag as extract coverage changes |

`snap_customer` uses the check strategy on `loyalty_tier` with `customer_id` as unique key. `snap_restaurant` checks `commission_rate` and `is_active` using `restaurant_id`. No reliable source `updated_at` is available. Each dimension has version-specific surrogate keys, `effective_at`, `expiration_at`, `is_current` and `history_known`.

Facts resolve the matching version using natural ID and a half-open interval: `effective_at <= order_timestamp < expiration_at`. The timestamp is interpreted in UTC only for technical interval comparisons. Before the first snapshot, an explicit prehistory row represents unknown historical loyalty/contract values. Current fields are copied across versions to support retrospective segmentation without falsely backdating loyalty or commission values. For example, after an observed Bronze-to-Silver change, prior transactions stay tied to their original version; a current-Silver cohort can still include those earlier transactions.

Snapshots are observations, not known effective dates of business changes. Preserve the snapshot tables between runs. A master-ID deletion policy is not implemented; hard deletes are ignored by the snapshots and missing master descriptors can surface as test failures.

## 5. dbt pipeline and DAG

Project name: `metro_eats`. Warehouse: BigQuery. Source references are confined to staging via `source('metroeats_raw', ...)`; downstream dependencies use `ref()`. The 17 transformation models comprise five staging views, four intermediate views and eight mart tables, plus two persisted snapshot nodes.

| Layer | Models | Transformation responsibilities |
|---|---|---|
| Sources | Five `fp_*` tables | Read-only original source |
| Staging (views) | `stg_orders`, `stg_customers`, `stg_restaurants`, `stg_menu_items`, `stg_drivers` | Cast, trim, normalize labels and rename; retain unknown discounts/tips |
| Intermediate (views) | `int_order_lines`, `int_order_headers`, `int_order_keys`, `int_line_metrics` | Deduplication and fingerprinting, header reconstruction, SCD key resolution, validated business measures |
| Snapshots | `snap_customer`, `snap_restaurant` | Persist observed Type 2 history |
| Marts (tables) | Six `dim_*` and two `fct_*` models above | BI-ready facts and conformed dimensions |
| Analytics/reporting | `analyses/q1.sql`, `q2.sql`, `q3.sql`, Power BI | Window-function analyses and interactive business reporting |

```mermaid
flowchart TD
  RO[Raw orders] --> SO[stg_orders] --> IL[int_order_lines] --> IH[int_order_headers]
  RC[Raw customers] --> SC[stg_customers] --> SPC[snap_customer] --> DC[dim_customer]
  SC --> DC
  RR[Raw restaurants] --> SR[stg_restaurants] --> SPR[snap_restaurant] --> DR[dim_restaurant]
  SR --> DR
  RM[Raw menu items] --> SM[stg_menu_items] --> DM[dim_menu_item]
  RV[Raw drivers] --> SV[stg_drivers] --> DV[dim_driver]
  IH --> DD[dim_date]
  IH --> DX[dim_order_context]
  IH --> IK[int_order_keys]
  DC --> IK
  DR --> IK
  DV --> IK
  DD --> IK
  DX --> IK
  IK --> FO[fct_orders]
  IK --> LM[int_line_metrics]
  IL --> LM
  DM --> LM
  LM --> FL[fct_order_lines]
  FO --> BI[Power BI / DirectQuery]
  FL --> BI
```

This diagram represents model dependencies (rather than the fact-to-dimension cardinalities). See the full [DAG design](MetroEats_DAG_Design.pdf) and [Graphviz definition](dag_design.dot). The dbt lineage observed in the Milestone 3 execution report confirms source-to-mart dependencies.

### Analytical SQL

The three queries in `analyses/` and the standalone [analytical window SQL](analytical_window_queries.sql) demonstrate analytical use of the marts:

| Query | Method | Result / interpretation |
|---|---|---|
| [Q1](analyses/q1.sql) | `DENSE_RANK()` by complete month | 39 results; top restaurant leadership shifts across months. Ties share ranks. |
| [Q2](analyses/q2.sql) | `SUM() OVER`, calendar-year partition and cumulative frame | 13 complete-month rows; 2024 delivered gross $78,706.64; January 2025 $6,894.72. |
| [Q3](analyses/q3.sql) | `LAG()` by current loyalty cohort and month | 39 rows, three cohorts over 13 complete months; prior-month changes motivate investigation, not causal claims. |

## 6. Testing and reconciliation

Tests are business controls, not only checks of syntax. The 127 generic tests and nine singular tests protect uniqueness, NULL constraints, accepted values, referential integrity, fact grain and measure definitions.

| Test | Business risk addressed |
|---|---|
| `unique` on dimension/fact keys | Duplicate keys inflate sales or create join fan-out. |
| `not_null` on fact foreign keys | Missing dimension assignments undercount customer, restaurant or item reports. |
| `accepted_values` on loyalty and order context | Invalid or inconsistent labels produce misleading segments. |
| `relationships` on fact-to-dimension foreign keys | Orphan records cannot be reliably attributed to stakeholders. |
| `header_consistency`, `order_key_resolution` | Conflicting order attributes or multiple/no version matches misattribute orders and tips. |
| `line_grain_conservation`, `line_reconciliation` | Row loss, duplicate lines or changes in gross amounts invalidate financial totals. |
| `delivered_measure_rule` | Cancelled and quantity-99 lines must contribute zero to delivered sales. |
| `tip_order_reconciliation`, `fact_order_measure_rule` | Prevent tip overstatement and preserve correct order counts. |
| `customer_scd_intervals`, `restaurant_scd_intervals` | No overlapping/gapped versions; valid unknown prehistory and correct interval alignment. |

Detailed annotations are in `models/staging/staging.yml`, `models/marts/marts.yml` and `tests/custom_tests.yml`.

**Execution evidence (December 18, 2026):** as recorded in the final Milestone 3 report, staging 5/5 (6.9 seconds), snapshots 2/2 (8.8 seconds), model run 17/17 (17.0 seconds) and data tests 136/136 (43.9 seconds), with zero errors or warnings. BigQuery reconciliation agreed with all 17 independent reconciliation metrics and eight initial mart row counts. These are recorded run results, not a guarantee of future execution.

The separate [independent validation summary](validation_results/summary.json) reports 140/140 local Python/SQLite checks: 127 generic-test semantics, nine business rules, one simulated SCD change and three query executions. This checks equivalent logic against the original CSVs and is not a second live dbt run.

| Reconciliation metric | Verified initial value |
|---|---:|
| Raw lines / deduplicated lines | 5,011 / 5,008 |
| Raw gross / deduplicated recorded gross | $182,668.14 / $182,644.89 |
| Quantity-99 lines retained | 62 |
| Validated gross | $97,121.76 |
| Delivered gross | **$86,160.56** |
| Estimated delivered net | $81,739.56 |
| Distinct orders / cancelled orders | 2,600 / 297 |
| Missing discounts / catalog restaurant mismatches | 782 / 4,880 |
| Tip total repeated on raw lines / order-grain recorded tips | $12,702.50 / $6,587.50 |
| Orders with recorded tip | 2,140 of 2,600 (82.31%) |

To verify the dashboard's unfiltered totals directly in BigQuery without joining facts:

```sql
WITH sales AS (
  SELECT SUM(delivered_gross_amount) AS delivered_gross,
         SUM(delivered_net_amount_est) AS estimated_delivered_net
  FROM `aly6600-510203.Milestone3.fct_order_lines`
),
orders AS (
  SELECT SUM(order_count) AS total_orders,
         SUM(cancelled_order_count) AS cancelled_orders
  FROM `aly6600-510203.Milestone3.fct_orders`
)
SELECT sales.*, orders.*,
       ROUND(100 * SAFE_DIVIDE(cancelled_orders, total_orders), 2)
         AS cancellation_rate_pct
FROM sales CROSS JOIN orders;
```

## 7. Power BI dashboard

**MetroEats Business Performance Dashboard** — Power BI Desktop, native Google BigQuery connector in DirectQuery mode. The report retrieves six dimensions and two facts from the `Milestone3` dataset, not from the raw tables. The screenshot below shows the recovered report successfully rendering the original unfiltered KPIs and all five analytical views.

![MetroEats Business Performance Dashboard with five analytical views, four KPI cards and three interactive slicers](docs/metroeats_dashboard.webp)

*Dashboard evidence, December 19, 2026. The screenshot shows the desktop editing view; exact numeric KPI values are reconciled above. The student should save the final PBIX and validate slicer behavior before submission.*

### Measures (DAX)

```dax
Delivered Gross Sales = SUM(fct_order_lines[delivered_gross_amount])

Estimated Delivered Net Sales = SUM(fct_order_lines[delivered_net_amount_est])

Total Orders = SUM(fct_orders[order_count])

Cancelled Orders = SUM(fct_orders[cancelled_order_count])

Cancellation Rate = DIVIDE([Cancelled Orders], [Total Orders])
```

The four headline KPIs use actual warehouse measures: delivered gross sales **$86,160.56**, total orders **2,600**, cancelled orders **297**, cancellation rate **11.42%**. The fifth measure is used as a tooltip, clearly labeled estimated net. Format gross/net as US currency, counts as whole numbers and rate as a percentage.

### Interactive views and business questions

| View | Question and business decision | Fields and design choices |
|---|---|---|
| Monthly Delivered Gross Sales — Complete Months | Which complete months show weaker sales, and should management investigate the drivers of those changes? | `dim_date.month_start` and line-fact delivered gross; visual-level `is_partial_month = False`. Order and cancellation measures in tooltips. |
| Top 10 Restaurants by Delivered Gross Sales | Which partners generate the largest delivered sales and deserve retention attention? | Restaurant name and line-fact delivered gross; descending ranking, Top N = 10 by sales; order-level tooltips. |
| Cancellation Rate by Cuisine | Which cuisine segments merit an operational investigation? | Restaurant cuisine and order-fact cancellation rate; fixed overall historical reference line of 11.42%, with order-count and cancellation-count tooltips for volume context. |
| Delivered Gross Sales by Menu Category | Which items' categories warrant promotion or bundling opportunities? | `dim_menu_item.item_category` and line-fact delivered gross; estimated delivered net tooltip. No misleading order-grain breakdown by item category. |
| Historical Orders by Current Loyalty Tier | How is historical order activity distributed across today's customer loyalty segments? | `dim_customer.current_loyalty_tier` and order count; explicitly retrospective, not historical tier at purchase. |

Three dimension-based dropdown slicers (**Calendar Year**, **Restaurant City**, **Cuisine**) are configured to filter fact measures through conformed dimensions. The fixed baseline remains the all-history rate, not a filtered-period average or formal target. Monthly trend totals exclude incomplete months only; the unfiltered KPIs include all available transactions. The dashboard uses teal for monetary comparisons, amber for cancellation risk and bronze/gold/silver for customer tiers.

The [editable Power BI recovery project](dashboard/MetroEats_Milestone4_Recovery.zip) preserves the BigQuery connection expressions, 11 relationships, five measures and visuals. It can be opened in Power BI Desktop and saved as PBIX. The recovered report was opened successfully; cosmetic adjustments and final interaction testing are distinct from that baseline validation.

## 8. Findings and recommendations

1. **Sales concentration by menu category.** Dessert and drink generate approximately $21.9K and $20.3K respectively, about $42.2K combined (roughly 49% of $86.16K delivered gross). This is a meaningful opportunity to evaluate beverage/dessert bundle offers with restaurant partners. Pilot bundles on a subset of eligible orders; compare average order value, attach rate, fulfilment and incremental gross against a comparable control. Evaluate product margins before scaling, since costs are not in the dataset.
2. **Restaurant partner performance.** Sakura House #4 leads the all-period ranking ($3,084.96), followed by Leafy Co #5 ($2,931.70) and Spice Route #4 ($2,764.71). The 10 displayed restaurants together contribute $26,913.36 (31.24%). Relationship managers can monitor retention among these partners while comparing performance against restaurant order volume, cancellation rate and category mix. This delivery-based ranking is intentionally different from the earlier M2 recorded-sales ranking because cancellations and confirmed duplicate lines are excluded here.
3. **Operational reliability.** Vegan cuisine has a 15.25% cancellation rate, 3.83 percentage points above the 11.42% baseline; sushi has the lowest displayed rate, 7.66%. Vegan, salads, pizza, Thai and ramen are above the baseline. Review cancellation counts and sample sizes, then ask operators to examine restaurant availability, preparation issues and cancellation reason codes. The rates identify investigation priorities; cuisine itself is not established as a cause.
4. **Sales trend.** August 2024 was the highest complete month ($7,545.33). The 2024 calendar-year total was $78,706.64, with $6,894.72 in January 2025. The data for February 2025 is incomplete, so including it as a full month would make the apparent decline misleading. Management should investigate order volumes, order values, mix and cancellation rates across complete periods.
5. **Current loyalty segmentation.** The original validated view indicated a relatively balanced distribution of historical orders by current tier (approximately 36.3% silver, 32.1% bronze and 31.5% gold; rounded). Compare orders and delivered sales per unique customer, tenure and engagement before testing a tier-upgrade or retention campaign. These are current classifications, not past membership at order time.

The dashboard combines overall performance, time trends and granular segment comparisons so managers can select where to investigate rather than treating isolated rankings as proof of cause or profitability.

## 9. Assumptions and limitations

| Limitation | Consequence / mitigation |
|---|---|
| Quantity-99 semantics unconfirmed | Rules exclude flagged amounts from validated/delivered metrics, but preserve raw values for review. A data owner must confirm the meaning before production use. |
| Source lacks immutable line identifier | Hash-based IDs change when content is corrected; validate grain and obtain source line keys in production. |
| Missing discounts and tips | Estimated net substitutes zero only for unknown discounts; missing/zero tips remain distinct. Actual net sales and paid tips cannot be inferred. |
| Missing cost, refund, delivery timing, actual commission and cancellation-reason fields | Gross sales are not profit or platform revenue. No delivery-time, driver productivity or causal cancellation claims are justified. |
| No change timestamps or historical customer/restaurant versions before snapshots | Prehistory is explicitly unknown; current descriptors permit only retrospective cohort analysis. Snapshot times are observations and UTC is a technical assumption. |
| Catalog/restaurant mismatches and possible duplicate restaurant masters | Use order restaurant for sales. Investigate the catalog mapping and IDs 41/42 without merging identities unsupported by the source. |
| Incomplete final month | Compare complete-period results; overall metrics include the available partial period. |
| One course extract and small segments | Results are descriptive and do not establish wider demand patterns, statistical significance or future outcomes. |
| DirectQuery and warehouse access | Live visuals depend on BigQuery connectivity, authorization and source stability. Query costs and latency may increase with interaction. Do not claim performance gains without execution benchmarks. |
| SCD and schema enforcement | Preserving snapshots is mandatory. dbt tests protect the model; BigQuery declared keys are not enforced and a production deletion policy is not implemented. |

## 10. Reproduce the project

### 10.1 Prerequisites

- Git, authorized access to this repository, Google Cloud project access and a BigQuery dataset in the source's actual region.
- Read access to `aly6600-510203.Milestone1`, permission to create/write the target dataset and permission to run jobs in the billing project. Use a separate development dataset for experimentation.
- The five original course CSVs or access to the already loaded raw tables. They are intentionally not published in this repository. If recreating the source, use the five table names listed above and the source schema in `models/staging/sources.yml`; preserve data types and NULLs.
- dbt Cloud compatible release track or dbt Core with compatible BigQuery adapter (Core 1.10.5 or newer for the nested generic-test arguments syntax); Power BI Desktop for the report.

**Security:** Never commit source records containing customer/master details, local profiles, service-account keys, OAuth tokens or credentials. Grant the instructor appropriate read access to the repository and authorized dashboard evidence rather than exposing raw data. Keep `Milestone1` and `Milestone1_3nf` unchanged.

### 10.2 Clone and configure

```bash
git clone https://github.com/jbbihinda/metroeats-dbt.git
cd metroeats-dbt
```

**dbt Cloud:** connect the repository to the existing dbt project, select the branch in the development IDE, and configure BigQuery project `aly6600-510203`, target dataset `Milestone3` (or an isolated development dataset), and the actual source region. Configure credentials in dbt Cloud, not Git. The root contains `dbt_project.yml`.

**dbt Core alternative:** create a virtual environment, install a compatible dbt Core and BigQuery adapter, then use the [example OAuth profile](profiles.example.yml) locally. Copy it to `~/.dbt/profiles.yml` (or merge its `metro_eats` profile into the existing file), replace the sample location with the actual dataset region, and authenticate locally through Google Cloud Application Default Credentials.

```bash
python -m venv .venv
# Activate the environment: .venv/Scripts/activate on Windows (or source .venv/bin/activate on macOS/Linux).
python -m pip install "dbt-core>=1.10.5" dbt-bigquery
gcloud auth application-default login
```

If using a different project or source dataset, update `models/staging/sources.yml`, the local profile or dbt Cloud connection, and the project/dataset in the report's Power Query connections. Do not change the live source tables.

### 10.3 Build, test, and generate documentation

From the project root (or dbt Cloud command bar), run in sequence:

```bash
dbt debug
dbt run --select staging
dbt snapshot
dbt run
dbt test
dbt docs generate
```

Use staging first for the explicit snapshot step. Subsequent builds can use `dbt build` for DAG-ordered execution. Do not drop or full-refresh snapshots to rerun; they hold observed history. Inspect the run/test summaries and lineage in dbt Cloud Catalog/IDE (or local `dbt docs serve` as applicable). Investigate any failures before refreshing or sharing stakeholder results. **Do not execute the standalone design DDL to pre-create dbt marts.**

Run `analyses/q1.sql`, `q2.sql`, `q3.sql` via dbt preview, or use [analytical_window_queries.sql](analytical_window_queries.sql) in the BigQuery console; change its dataset reference if using an isolated development schema. Run the KPI reconciliation SQL in Section 6.

Optional independent validation (with authorized local copies of all five `fp_*.csv` files):

```bash
python -m pip install -r validation/requirements.txt
python validation/validate_csv.py /path/to/five/csvs ./validation_results
```

The local script does not access BigQuery or recreate the same dbt snapshot IDs.

### 10.4 Open and validate Power BI

1. Download and extract the entire [Power BI project archive](dashboard/MetroEats_Milestone4_Recovery.zip) into a local folder. Open `MetroEats_Milestone4_Recovered.pbip` in a current version of Power BI Desktop; if applicable, enable Power BI Project and enhanced report format support. Sign in to Google BigQuery with an authorized account. The project is configured for `aly6600-510203.Milestone3` with the same billing project and DirectQuery partitions.
2. Alternatively, build a fresh report with **Get data → Google BigQuery → DirectQuery**. Choose the project/dataset and six dimensions/two fact tables only; configure the 11 active, one-to-many, single-direction surrogate-key relationships in Section 3 and create the DAX measures and views in Section 7.
3. Clear all slicers. Reconcile the headline results with the warehouse query: $86,160.56, 2,600, 297 and 11.42% for the initial extract. Select and reset each year, city and cuisine slicer; verify the relevant charts and KPIs update, and confirm the fixed 11.42% baseline does not change. Verify the month and Top N filters, and keep item-category interactions from misrepresenting order-grain metrics.
4. Save the validated report as `MetroEats_Milestone4_Dashboard_Final.pbix`. Submit the dashboard screenshot or accessible dashboard link and PBIX if permitted by the assignment. Retain the editable project as a backup. Credentials must be configured separately; the project archive contains no credentials or raw records.

## 11. Repository structure and references

The following root structure extends the original M3 project with M4 dashboard documentation:

```text
metroeats-dbt/
├── README.md
├── dbt_project.yml
├── profiles.example.yml
├── models/
│   ├── staging/           # sources, standardization, generic tests
│   ├── intermediate/      # deduplication, header/key resolution, metrics
│   └── marts/             # six dimensions and two fact tables
├── snapshots/             # customer and restaurant SCD Type 2
├── tests/                 # nine singular business rules and annotations
├── analyses/              # three window-function queries
├── validation/            # independent CSV/SQLite validation
├── validation_results/    # aggregated reconciliation, sample query outputs
├── analytical_window_queries.sql
├── star_schema_ddl.sql
├── star_schema.dbml
├── dag_design.dot
├── MetroEats_Star_Schema_ERD.pdf
├── MetroEats_DAG_Design.pdf
├── docs/
│   └── metroeats_dashboard.webp
└── dashboard/
    └── MetroEats_Milestone4_Recovery.zip
```

### References and evidence

- Bihinda, J. B. (2026). *MetroEats Final Project: Milestones 1–3*. Northeastern University, ALY 6600. Final M3 report, sections 5–6 (pp. 10–20), documents actual dbt executions, lineage, BigQuery reconciliation and window queries.
- Kimball, R., & Ross, M. (2013). *The Data Warehouse Toolkit: The Definitive Guide to Dimensional Modeling* (3rd ed.). Wiley.
- MetroEats course-provided CSV extracts: `fp_orders`, `fp_customers`, `fp_restaurants`, `fp_menu_items`, `fp_drivers`.
- dbt Labs: [Snapshots](https://docs.getdbt.com/docs/build/snapshots) and [Data tests](https://docs.getdbt.com/docs/build/data-tests).
- Google Cloud: [BigQuery primary and foreign keys](https://docs.cloud.google.com/bigquery/docs/primary-foreign-keys).
- Microsoft Learn: [Google BigQuery connector](https://learn.microsoft.com/power-query/connectors/google-bigquery) and [Power BI Desktop projects](https://learn.microsoft.com/power-bi/developer/projects/projects-overview).

The design demonstrates that reliable business intelligence depends on an explicit grain, a reproducible transformation pipeline, governed measurement definitions, validated data quality and transparent limitations—not simply a visually attractive report.
