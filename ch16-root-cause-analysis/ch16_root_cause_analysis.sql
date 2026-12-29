-- Chapter 16. Root-cause analysis: why did the top-line metric move?
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

WITH seg AS (
  SELECT segment,
         SUM(CASE WHEN week = 1 THEN sessions END) AS s1,
         SUM(CASE WHEN week = 1 THEN orders   END) AS o1,
         SUM(CASE WHEN week = 2 THEN sessions END) AS s2,
         SUM(CASE WHEN week = 2 THEN orders   END) AS o2
  FROM weekly_segments
  GROUP BY segment
),
rates AS (
  SELECT segment,
         s1 * 1.0 / SUM(s1) OVER () AS w1,  o1 * 1.0 / s1 AS r1,
         s2 * 1.0 / SUM(s2) OVER () AS w2,  o2 * 1.0 / s2 AS r2
  FROM seg
)
SELECT segment, w1, w2, r1, r2,
       w1 * (r2 - r1)       AS within_effect,
       r1 * (w2 - w1)       AS mix_effect,
       (w2 - w1) * (r2 - r1) AS interaction
FROM rates;
-- SUM(within) = -0.00438, SUM(mix) = +0.00032, SUM(interaction) = +0.00006
-- total = -0.00400 = 4.60% - 5.00%
