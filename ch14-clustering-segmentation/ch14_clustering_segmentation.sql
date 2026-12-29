-- Chapter 14. Clustering and segmentation
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT customer_id,
       DATE_DIFF('day', MAX(order_date), DATE '2026-11-30') AS recency_days,
       COUNT(1)        AS frequency,
       SUM(order_amount) AS monetary
FROM orders
WHERE order_date <= DATE '2026-11-30'     -- no future orders: no leakage
GROUP BY customer_id;

SELECT s.segment,
       COUNT(DISTINCT s.customer_id)              AS customers,
       SUM(o.order_amount) / COUNT(DISTINCT s.customer_id)
                                                  AS spend_per_customer_next_90d,
       CAST(COUNT(DISTINCT CASE WHEN o.order_id IS NOT NULL
                                THEN s.customer_id END) AS DOUBLE)
         / COUNT(DISTINCT s.customer_id)          AS any_purchase_rate
FROM customer_segments s
LEFT JOIN orders o
  ON o.customer_id = s.customer_id
 AND o.order_date >  DATE '2026-11-30'            -- strictly after segmentation
 AND o.order_date <= DATE '2027-02-28'
WHERE s.as_of_date = DATE '2026-11-30'
GROUP BY s.segment;
