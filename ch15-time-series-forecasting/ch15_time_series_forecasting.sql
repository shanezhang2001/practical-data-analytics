-- Chapter 15. Time series and forecasting
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT date, spend, purchases,
       SUM(spend) OVER (ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
           AS spend_7d,
       SUM(purchases) OVER (ORDER BY date
                            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
           AS purchases_7d,
       SUM(spend) OVER (ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
           / NULLIF(SUM(purchases) OVER (ORDER BY date
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW), 0)
           AS cpa_7d,
       AVG(purchases) OVER (ORDER BY date
                            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
           AS purchases_ma7,
       LAG(purchases, 7) OVER (ORDER BY date) AS purchases_lag7
FROM daily_campaign
WHERE channel = 'Search'
ORDER BY date;
