-- Chapter 13. Credit-scoring craft: binning, WOE, KS, and scorecards
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

WITH binned AS (
  SELECT CASE
           WHEN utilization IS NULL THEN 'missing'
           WHEN utilization < 0.30  THEN '<30%'
           WHEN utilization < 0.60  THEN '30-<60%'
           WHEN utilization < 0.90  THEN '60-<90%'
           ELSE '>=90%'
         END AS bin,
         bad
  FROM applications
),
agg AS (
  SELECT bin,
         SUM(1 - bad) AS goods,
         SUM(bad)     AS bads
  FROM binned
  GROUP BY bin
)
SELECT bin, goods, bads,
       CAST(bads AS DOUBLE) / (goods + bads) AS bad_rate,
       LN( (CAST(goods AS DOUBLE) / SUM(goods) OVER ())
         / (CAST(bads  AS DOUBLE) / SUM(bads)  OVER ()) ) AS woe
FROM agg
ORDER BY CASE bin WHEN '<30%' THEN 1 WHEN '30-<60%' THEN 2
                    WHEN '60-<90%' THEN 3 WHEN '>=90%' THEN 4 ELSE 5 END;  -- bin order, not bad_rate: keeps missing last and the staircase readable

SELECT applicant_id,
       1.0 / (1.0 + EXP(-(-3.763
           + 0.333 * utilization * 10
           + 0.278 * dti * 10
           + 0.993 * delinquencies_2y
           + 0.427 * inquiries_6m
           - 0.087 * history_years
           - 0.053 * income / 10000.0))) AS p_default
FROM applications;
