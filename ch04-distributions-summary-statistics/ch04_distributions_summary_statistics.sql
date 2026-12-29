-- Chapter 4. Exploration I: distributions and summary statistics
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT channel,
       COUNT(1)                          AS days,
       COUNT(spend)                      AS spend_non_null,
       AVG(spend)                        AS mean_spend,
       -- DuckDB: approx_quantile (book/Presto: approx_percentile(spend, 0.5))
       approx_quantile(spend, 0.5)       AS median_spend,
       STDDEV_SAMP(spend)                AS sd_spend,
       MIN(spend)                        AS min_spend,
       MAX(spend)                        AS max_spend
FROM campaign_spend
GROUP BY channel;
-- Search: 5 days, mean 1270, median 1250, sd 90.6, min 1180, max 1400
-- Social: 5 days, mean  628, median  630, sd 19.2, min  600, max  650

SELECT COUNT(1)                                   AS n,
       COUNT(1) - COUNT(medv)                     AS medv_missing,
       AVG(medv)                                  AS mean_medv,
       -- DuckDB: approx_quantile + list literal
       -- (book/Presto: approx_percentile(medv, ARRAY[0.25, 0.5, 0.75, 0.9]))
       approx_quantile(medv, [0.25, 0.5, 0.75, 0.9]) AS pcts,
       STDDEV_SAMP(medv)                          AS sd_medv,
       MIN(medv)                                  AS min_medv,
       MAX(medv)                                  AS max_medv,
       AVG(CASE WHEN medv = 50 THEN 1.0 ELSE 0.0 END) AS share_at_50
FROM boston;
-- n 506, missing 0, mean 22.53, quartiles [17.03, 21.20, 25.00], p90 34.80,
-- sd 9.20, min 5.00, max 50.00, share at 50 about 0.032

SELECT AVG(spend)         AS mean_spend,      -- 1270.0
       STDDEV_SAMP(spend) AS sd_sample,       -- 90.6  (divide by n - 1)
       STDDEV_POP(spend)  AS sd_population,   -- 81.0  (divide by n)
       VAR_SAMP(spend)    AS var_sample       -- 8200.0 (dollars squared)
FROM campaign_spend
WHERE channel = 'Search';

SELECT date, channel, spend, purchases,
       AVG(spend) OVER (PARTITION BY channel ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
           AS spend_7d_avg,
       SUM(spend) OVER (PARTITION BY channel ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) * 1.0
           / NULLIF(SUM(purchases) OVER (PARTITION BY channel ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW), 0)
           AS cpa_7d
FROM joined_campaign
ORDER BY channel, date;

-- DuckDB spine via generate_series. Book/Presto version:
--   FROM UNNEST(SEQUENCE(DATE '2026-11-02', DATE '2026-11-11',
--                        INTERVAL '1' DAY)) AS t(d)
--   CROSS JOIN UNNEST(ARRAY['Search', 'Social']) AS u(c)
WITH spine AS (
    SELECT CAST(d AS DATE) AS date, c AS channel
    FROM generate_series(DATE '2026-11-02', DATE '2026-11-11',
                         INTERVAL 1 DAY) AS t(d)
    CROSS JOIN UNNEST(['Search', 'Social']) AS u(c)
),
daily AS (
    SELECT s.date, s.channel,
           COALESCE(j.spend, 0)     AS spend,      -- gap = spent nothing;
           COALESCE(j.purchases, 0) AS purchases   -- use NULL instead if
    FROM spine s                                   -- gap = not yet loaded
    LEFT JOIN joined_campaign j
      ON j.date = s.date AND j.channel = s.channel
)
SELECT date, channel, spend,
       AVG(spend) OVER (PARTITION BY channel ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
           AS spend_7d_avg,
       SUM(spend) OVER (PARTITION BY channel ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) * 1.0
           / NULLIF(SUM(purchases) OVER (PARTITION BY channel ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW), 0)
           AS cpa_7d,
       COUNT(1) OVER (PARTITION BY channel ORDER BY date
                      ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
           AS days_in_window
FROM daily
ORDER BY channel, date;

-- match rate
SELECT COUNT(1) AS eligible,
       COUNT(m.user_id) AS matched,
       COUNT(m.user_id) * 1.0 / COUNT(1) AS match_rate  -- 0.765
FROM ad_clicks c
LEFT JOIN identity_map m ON m.click_id = c.click_id;

-- precision / recall on the labeled subset
SELECT
  SUM(CASE WHEN matched AND same_person THEN 1 ELSE 0 END) AS tp,
  SUM(CASE WHEN matched AND NOT same_person THEN 1 ELSE 0 END) AS fp,
  SUM(CASE WHEN NOT matched AND same_person THEN 1 ELSE 0 END) AS fn,
  SUM(CASE WHEN matched AND same_person THEN 1 ELSE 0 END) * 1.0
    / NULLIF(SUM(CASE WHEN matched THEN 1 ELSE 0 END), 0) AS precision,
  SUM(CASE WHEN matched AND same_person THEN 1 ELSE 0 END) * 1.0
    / NULLIF(SUM(CASE WHEN same_person THEN 1 ELSE 0 END), 0) AS recall
FROM labeled_pairs;  -- precision 0.911, recall 0.932

SELECT rad,
       COUNT(1) AS n,
       COUNT(1) * 1.0 / SUM(COUNT(1)) OVER () AS share
FROM boston
GROUP BY rad
ORDER BY rad;
-- rad 24: n 132, share 0.261; rad 4: 110; rad 5: 115; others 17-38 each

SELECT COALESCE(channel, '(missing)') AS channel,
       COUNT(1) AS n,
       COUNT(1) * 1.0 / SUM(COUNT(1)) OVER () AS share
FROM customers
GROUP BY COALESCE(channel, '(missing)')
ORDER BY n DESC;

SELECT date, channel, spend, clicks, purchases,
       spend / NULLIF(purchases, 0) AS cpa
FROM joined_campaign
ORDER BY cpa DESC
LIMIT 10;   -- read the extreme days before averaging them
