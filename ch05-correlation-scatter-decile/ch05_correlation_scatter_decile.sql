-- Chapter 5. Exploration II: correlation, scatter, and decile analysis
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT corr(clicks, purchases) AS r_clicks_purchases,
       corr(spend, revenue)    AS r_spend_revenue,
       corr(impressions, clicks) AS r_impressions_clicks
FROM joined_campaign;
-- pooled over all 10 channel-days:
-- clicks-purchases 0.98, spend-revenue 0.96, impressions-clicks -0.63

SELECT channel,
       corr(impressions, clicks) AS r_impr_clicks,
       corr(clicks, purchases)   AS r_clicks_purch,
       corr(spend, revenue)      AS r_spend_rev,
       COUNT(1)                  AS days
FROM joined_campaign
GROUP BY channel;
-- Search: 0.999, 1.00, 0.99 (n=5)
-- Social: 0.99, -0.23, 0.37 (n=5)

WITH ranked AS (
  SELECT *,
         NTILE(10) OVER (ORDER BY lstat) AS decile
  FROM boston
)
SELECT decile,
       COUNT(1)        AS n,
       AVG(lstat)      AS avg_lstat,
       AVG(medv)       AS avg_medv,
       -- DuckDB: approx_quantile (book/Presto: approx_percentile(medv, 0.5))
       approx_quantile(medv, 0.5) AS median_medv
FROM ranked
GROUP BY decile
ORDER BY decile;

WITH ranked AS (
  SELECT *, NTILE(10) OVER (ORDER BY duration_sec) AS x_decile
  FROM sessions
)
SELECT x_decile,
       COUNT(1) AS n,
       AVG(duration_sec) AS avg_x,
       AVG(CAST(purchased AS DOUBLE)) AS avg_y   -- purchase rate per decile
FROM ranked
GROUP BY x_decile
ORDER BY x_decile;

WITH ranked AS (
  SELECT *,
         NTILE(10) OVER (ORDER BY utilization, borrower_id) - 1 AS decile
  FROM borrowers
)
SELECT decile,
       COUNT(1)                          AS n,
       AVG(utilization)                  AS avg_utilization,
       SUM(defaulted)                    AS bads,
       AVG(CAST(defaulted AS DOUBLE))    AS default_rate
FROM ranked
GROUP BY decile
ORDER BY decile;

WITH ranked AS (
  SELECT *, NTILE(10) OVER (ORDER BY utilization, borrower_id) - 1 AS decile
  FROM borrowers
),
bins AS (
  SELECT decile,
         SUM(1 - defaulted) AS goods,
         SUM(defaulted)     AS bads
  FROM ranked
  GROUP BY decile
),
shares AS (
  SELECT decile, goods, bads,
         goods * 1.0 / SUM(goods) OVER () AS pct_good,
         bads  * 1.0 / SUM(bads)  OVER () AS pct_bad
  FROM bins
),
scored AS (
  SELECT *,
         LN(pct_good / pct_bad) AS woe,
         (pct_good - pct_bad) * LN(pct_good / pct_bad) AS iv_contribution
  FROM shares
)
SELECT decile, goods, bads, pct_good, pct_bad, woe, iv_contribution,
       SUM(iv_contribution) OVER () AS information_value
FROM scored
ORDER BY decile;

-- DuckDB: approx_quantile + list indexing c.p[1].
-- Book/Presto: approx_percentile(utilization, ARRAY[0.1, ..., 0.9])
--              and c.p[1] .. c.p[9].
WITH cuts AS (
  SELECT approx_quantile(utilization,
             [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9]) AS p
  FROM borrowers
),
binned AS (
  SELECT b.*,
         CASE WHEN b.utilization IS NULL THEN NULL
              WHEN b.utilization <= c.p[1] THEN 0
              WHEN b.utilization <= c.p[2] THEN 1
              WHEN b.utilization <= c.p[3] THEN 2
              WHEN b.utilization <= c.p[4] THEN 3
              WHEN b.utilization <= c.p[5] THEN 4
              WHEN b.utilization <= c.p[6] THEN 5
              WHEN b.utilization <= c.p[7] THEN 6
              WHEN b.utilization <= c.p[8] THEN 7
              WHEN b.utilization <= c.p[9] THEN 8
              ELSE 9 END AS decile
  FROM borrowers b CROSS JOIN cuts c
)
SELECT decile,
       COUNT(1)                       AS n,
       AVG(utilization)               AS avg_utilization,
       AVG(CAST(defaulted AS DOUBLE)) AS default_rate
FROM binned
GROUP BY decile
ORDER BY decile;
