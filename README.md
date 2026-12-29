# Practical Data Analytics with SQL and Python — companion files

## Structure
- `setup/00_schema.sql` + `setup/01_seed_data.sql` — create and populate the 4 campaign tables
  (spend, ads, visits, conversions; 5 days × Search/Social, exact book numbers).
  Presto/Trino flavor, DuckDB-compatible, idempotent. Run these first.
- `ch01-.../` … `ch17-.../` — one folder per chapter, each with
  `chNN_slug.sql` (the chapter's SQL code blocks, extracted in order)
  and, where available, `chNN_slug.ipynb`.
- The 7 original notebooks also remain at this top level (`01-...ipynb` … `07-...ipynb`).

## Notebook mapping (7 notebooks → chapters)
| Notebook | Chapter folder(s) |
|---|---|
| 01-campaign-measurement | ch02-campaign-measurement |
| 02-data-cleansing | ch03-data-cleansing |
| 03-exploration | ch05-correlation-scatter-decile |
| 04-funnel-waterfall-ab | ch07-funnel-analysis, ch08-waterfall-analysis, ch09-ab-testing (same notebook copied to each) |
| 05-classification | ch11-classification-scikit-learn, ch12-evaluating-classification (same notebook copied to each) |
| 06-clustering | ch14-clustering-segmentation |
| 07-time-series-forecasting | ch15-time-series-forecasting |

Chapters 1, 4, 6, 10, 13, 16, 17 are SQL-only for now (README in each folder).
Chapters 1, 11, 12 contain no standalone SQL code blocks in the book; their .sql files say so.

## Run
SQL: run setup scripts, then the chapter .sql, in Presto/Trino or DuckDB.
Notebook: upload the .ipynb to Google Colab and Run all.
