-- Chapter 6. Segmentation and cohort thinking
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT channel,
       SUM(spend)     AS spend,
       SUM(purchases) AS purchases,
       SUM(revenue)   AS revenue,
       CAST(SUM(clicks) AS DOUBLE) / NULLIF(SUM(impressions), 0) AS ctr,
       SUM(spend)   / NULLIF(SUM(purchases), 0) AS cpa,
       SUM(revenue) / NULLIF(SUM(spend), 0)     AS roas,
       SUM(spend)     * 1.0 / SUM(SUM(spend))     OVER () AS spend_share,
       SUM(purchases) * 1.0 / SUM(SUM(purchases)) OVER () AS purchase_share
FROM joined_campaign
GROUP BY channel
ORDER BY spend DESC;
-- Search: ctr 0.0311, cpa 16.98, roas 4.70, spend_share 0.67, purchase_share 0.79
-- Social: ctr 0.0154, cpa 31.40, roas 2.23, spend_share 0.33, purchase_share 0.21

SELECT week, channel,
       SUM(spend) / NULLIF(SUM(purchases), 0) AS cpa,
       SUM(purchases) * 1.0
         / SUM(SUM(purchases)) OVER (PARTITION BY week) AS purchase_share
FROM campaign_weekly
GROUP BY week, channel
ORDER BY week, channel;

WITH cohorts AS (
  SELECT user_id,
         DATE_TRUNC('month', MIN(event_date)) AS cohort_month
  FROM user_events
  GROUP BY user_id
),
activity AS (
  SELECT c.cohort_month,
         DATE_DIFF('month', c.cohort_month,
                   DATE_TRUNC('month', e.event_date)) AS month_index,
         COUNT(DISTINCT e.user_id) AS active_users
  FROM user_events e
  JOIN cohorts c ON c.user_id = e.user_id
  GROUP BY c.cohort_month, month_index
),
sizes AS (
  SELECT cohort_month, COUNT(1) AS cohort_size
  FROM cohorts
  GROUP BY cohort_month
)
SELECT a.cohort_month,
       a.month_index,
       a.active_users,
       s.cohort_size,
       a.active_users * 1.0 / s.cohort_size AS retention
FROM activity a
JOIN sizes s ON s.cohort_month = a.cohort_month
ORDER BY a.cohort_month, a.month_index;

WITH cohorts AS (
  SELECT user_id, MIN(event_date) AS signup_date
  FROM user_events
  GROUP BY user_id
),
activity AS (
  SELECT DATE_TRUNC('month', c.signup_date) AS cohort_month,
         DATE_DIFF('day', c.signup_date, e.event_date) AS day_index,
         COUNT(DISTINCT e.user_id) AS active_users
  FROM user_events e
  JOIN cohorts c ON c.user_id = e.user_id
  GROUP BY cohort_month, day_index
),
sizes AS (
  SELECT DATE_TRUNC('month', signup_date) AS cohort_month,
         COUNT(1) AS cohort_size
  FROM cohorts
  GROUP BY cohort_month
)
SELECT a.cohort_month, a.day_index, a.active_users, s.cohort_size,
       a.active_users * 1.0 / s.cohort_size AS retention
FROM activity a
JOIN sizes s ON s.cohort_month = a.cohort_month
WHERE a.day_index IN (0, 1, 3, 7, 14, 30, 60, 90)
ORDER BY a.cohort_month, a.day_index;
