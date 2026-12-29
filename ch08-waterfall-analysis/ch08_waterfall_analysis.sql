-- Chapter 8. Waterfall analysis: explaining a change
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

WITH m AS (
  SELECT
    SUM(CASE WHEN month = DATE '2026-10-01' THEN sessions END)  AS s0,
    SUM(CASE WHEN month = DATE '2026-11-01' THEN sessions END)  AS s1,
    SUM(CASE WHEN month = DATE '2026-10-01' THEN purchases END) AS p0,
    SUM(CASE WHEN month = DATE '2026-11-01' THEN purchases END) AS p1,
    SUM(CASE WHEN month = DATE '2026-10-01' THEN revenue END)   AS r0,
    SUM(CASE WHEN month = DATE '2026-11-01' THEN revenue END)   AS r1
  FROM monthly_campaign
),
factors AS (
  SELECT s0, s1, p0, p1, r0, r1,
         CAST(p0 AS DOUBLE) / NULLIF(s0,0) AS cvr0, CAST(p1 AS DOUBLE) / NULLIF(s1,0) AS cvr1,  -- guard: zero sessions/purchases => NULL, not crash or fake 0
         r0 / p0 AS aov0,                  r1 / p1 AS aov1
  FROM m
),
channel AS (   -- November purchases at October AOVs, by channel
  SELECT SUM(nov.purchases * (oct.revenue / oct.purchases)) AS nov_at_oct_aov
  FROM monthly_campaign oct
  JOIN monthly_campaign nov
    ON nov.channel = oct.channel
   AND oct.month = DATE '2026-10-01' AND nov.month = DATE '2026-11-01'
)
SELECT (s1 - s0) * cvr0 * aov0              AS volume_effect,      -- +12000
       s1 * (cvr1 - cvr0) * aov0            AS conversion_effect,  --  -5000
       p1 * (aov1 - aov0)                   AS aov_effect,         --  +5000
       r1 - c.nov_at_oct_aov                AS within_effect,      --  +8000
       c.nov_at_oct_aov - p1 * aov0         AS mix_effect,         --  -3000
       r0 + (s1 - s0) * cvr0 * aov0 + s1 * (cvr1 - cvr0) * aov0
          + p1 * (aov1 - aov0)              AS check_november      -- 112000 = r1
FROM factors, channel c;
