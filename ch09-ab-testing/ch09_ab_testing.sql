-- Chapter 9. A/B testing
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT variant,
       COUNT(1)                          AS sessions,
       SUM(purchased)                    AS purchases,
       AVG(CAST(purchased AS DOUBLE))    AS cvr,
       SUM(revenue) / COUNT(1)           AS revenue_per_session  -- guardrail
FROM experiment_sessions
GROUP BY variant;
-- control: 10000 sessions, 420 purchases, cvr 0.0420
-- variant: 10000 sessions, 485 purchases, cvr 0.0485

SELECT region, period,
       COUNT(1) AS sessions,
       SUM(purchased) AS purchases,
       AVG(CAST(purchased AS DOUBLE)) AS cvr
FROM sessions
WHERE period IN ('before', 'after')
GROUP BY region, period;
-- treated before 4.00%, treated after 4.80%
-- control before 3.80%, control after 4.10%
-- DiD = (4.80 - 4.00) - (4.10 - 3.80) = +0.50 points
