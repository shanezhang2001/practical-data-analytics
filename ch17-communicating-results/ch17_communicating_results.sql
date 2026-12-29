-- Chapter 17. Communicating results and the analyst's checklist
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT channel,
       SUM(spend)     AS spend,
       SUM(purchases) AS purchases,
       SUM(spend) / NULLIF(SUM(purchases), 0)                    AS cpa,
       SUM(revenue) / NULLIF(SUM(spend), 0)                      AS roas,
       CAST(SUM(clicks) AS DOUBLE) / NULLIF(SUM(impressions), 0) AS ctr,
       CAST(SUM(purchases) AS DOUBLE) / NULLIF(SUM(sessions), 0) AS session_cvr
FROM joined_campaign
WHERE date BETWEEN DATE '2026-11-02' AND DATE '2026-11-06'
GROUP BY channel
ORDER BY cpa;
-- Search: spend 6350, purchases 374, cpa 16.98, roas 4.70, ctr 0.0311, cvr 0.0536
-- Social: spend 3140, purchases 100, cpa 31.40, roas 2.23, ctr 0.0154, cvr 0.0244
