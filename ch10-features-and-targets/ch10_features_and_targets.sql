-- Chapter 10. From analysis to modeling: features and targets
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

-- One row per customer as of 2026-11-01; label = purchase in next 30 days.
WITH features AS (
  SELECT customer_id,
         COUNT(1)                                  AS orders_90d,
         SUM(amount)                               AS spend_90d,
         AVG(amount)                               AS avg_order_90d,
         DATE_DIFF('day', MAX(order_date),
                   DATE '2026-11-01')              AS days_since_last_order,
         COUNT(DISTINCT channel)                   AS channels_used
  FROM orders
  WHERE order_date >= DATE '2026-08-03'   -- 90 days before cutoff
    AND order_date <  DATE '2026-11-01'   -- strictly before prediction moment
  GROUP BY customer_id
),
labels AS (
  SELECT customer_id,
         MAX(CASE WHEN order_date >= DATE '2026-11-01'
                   AND order_date <  DATE '2026-12-01'
                  THEN 1 ELSE 0 END) AS purchased_next_30d
  FROM orders
  GROUP BY customer_id
)
SELECT f.*, COALESCE(l.purchased_next_30d, 0) AS y
FROM features f
LEFT JOIN labels l ON l.customer_id = f.customer_id;

-- Window features as of cutoff 2026-11-01 (Presto/Trino flavor).
SELECT customer_id,
  COUNT_IF(order_date >= DATE '2026-10-25')            AS orders_7d,
  COUNT_IF(order_date >= DATE '2026-10-02')            AS orders_30d,
  COUNT(1)                                             AS orders_90d,
  SUM(CASE WHEN order_date >= DATE '2026-10-02'
           THEN amount ELSE 0 END)                     AS spend_30d,
  SUM(CASE WHEN order_date >= DATE '2026-09-02'
            AND order_date <  DATE '2026-10-02'
           THEN amount ELSE 0 END)                     AS spend_prior_30d,
  DATE_DIFF('day', MAX(order_date), DATE '2026-11-01') AS recency_days
FROM orders
WHERE order_date >= DATE '2026-08-03' AND order_date < DATE '2026-11-01'
GROUP BY customer_id;
-- Then: velocity = orders_7d/7 vs orders_90d/90;
-- trend = spend_30d - spend_prior_30d (guard the ratio form with NULLIF).

-- Enriched intent feature: real signal, proxy, and provenance flag.
SELECT u.user_id,
       a.clicked_ad,                                   -- NULL when untracked
       COALESCE(a.clicked_ad, o.clicked_organic)       AS intent_click_enriched,
       CASE WHEN a.clicked_ad IS NULL THEN 1 ELSE 0 END AS ad_click_missing,
       o.clicked_organic
FROM users u
LEFT JOIN ad_clicks a      ON a.user_id = u.user_id   -- 38% coverage
LEFT JOIN organic_clicks o ON o.user_id = u.user_id;  -- 92% coverage
