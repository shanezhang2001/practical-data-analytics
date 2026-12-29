-- Chapter 3. Data cleansing: missing, duplicate, and non-standard data
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT
  COUNT(1)                                  AS rows_total,
  COUNT(1) - COUNT(channel)                 AS channel_nulls,
  SUM(CASE WHEN TRIM(channel) = '' THEN 1 ELSE 0 END) AS channel_empty,
  SUM(CASE WHEN LOWER(TRIM(channel)) IN ('na', 'n/a', 'null', 'unknown')
           THEN 1 ELSE 0 END)               AS channel_placeholder_text,
  SUM(CASE WHEN age IS NULL OR age <= 0 OR age > 120
           THEN 1 ELSE 0 END)               AS age_non_sensible,
  SUM(CASE WHEN revenue = 0 THEN 1 ELSE 0 END) AS revenue_zero
FROM customers;

-- Book shows this as a bare expression fragment; wrapped in a full SELECT:
SELECT COUNT(email) * 1.0 / COUNT(1) AS email_fill_rate
FROM customers;

SELECT COUNT(1) AS n_rows,
       COUNT(customer_id) * 1.0 / COUNT(1) AS customer_id_fill_rate,
       COUNT(email)       * 1.0 / COUNT(1) AS email_fill_rate,
       COUNT(phone)       * 1.0 / COUNT(1) AS phone_fill_rate,
       COUNT(age)         * 1.0 / COUNT(1) AS age_fill_rate,
       COUNT(channel)     * 1.0 / COUNT(1) AS channel_fill_rate,
       COUNT(signup_date) * 1.0 / COUNT(1) AS signup_date_fill_rate
FROM customers;

WITH profile AS (
  SELECT COUNT(customer_id) * 1.0 / COUNT(1) AS customer_id,
         COUNT(email)       * 1.0 / COUNT(1) AS email,
         COUNT(phone)       * 1.0 / COUNT(1) AS phone,
         COUNT(age)         * 1.0 / COUNT(1) AS age,
         COUNT(channel)     * 1.0 / COUNT(1) AS channel,
         COUNT(signup_date) * 1.0 / COUNT(1) AS signup_date
  FROM customers          -- the only scan of the table
)
SELECT column_name, fill_rate
FROM profile
UNPIVOT (fill_rate FOR column_name IN
  (customer_id, email, phone, age, channel, signup_date))
ORDER BY fill_rate;

-- usable fill rate: present AND not empty/placeholder (Presto/Trino COUNT_IF;
-- DuckDB also supports count_if). Book shows bare fragments; full SELECT:
SELECT
  COUNT_IF(channel IS NOT NULL
           AND TRIM(channel) <> ''
           AND LOWER(TRIM(channel)) NOT IN ('na', 'n/a', 'null', 'unknown'))
    * 1.0 / COUNT(1) AS channel_usable_fill_rate,
  -- numeric version: present AND in a sensible range
  COUNT_IF(age BETWEEN 1 AND 120) * 1.0 / COUNT(1) AS age_usable_fill_rate
FROM customers;

-- Book fragment: CASE WHEN age <= 0 OR age > 120 THEN NULL ELSE age END
SELECT customer_id, age,
       CASE WHEN age <= 0 OR age > 120 THEN NULL ELSE age END AS age_clean
FROM customers;

-- exact duplicates
SELECT date, channel, spend, COUNT(1) AS n
FROM campaign_spend
GROUP BY date, channel, spend
HAVING COUNT(1) > 1;

-- duplicate keys, regardless of other columns
SELECT customer_id, COUNT(1) AS n
FROM customers
GROUP BY customer_id
HAVING COUNT(1) > 1;

SELECT * FROM (
  SELECT *, ROW_NUMBER() OVER (
    PARTITION BY customer_id
    ORDER BY loaded_at DESC, customer_id DESC) AS rn
  FROM customers
) AS deduped
WHERE rn = 1;

SELECT channel, COUNT(1) AS n
FROM campaign_spend
GROUP BY channel
ORDER BY n DESC;

SELECT CASE LOWER(TRIM(channel))
         WHEN 'srch' THEN 'search'
         WHEN 'paid search' THEN 'search'
         ELSE LOWER(TRIM(channel))
       END AS channel_clean,
       COUNT(1)
FROM campaign_spend
GROUP BY 1;
-- GROUP BY 1 repeats the expression by ordinal (Trino/Presto allow GROUP BY ordinal and alias;
-- standard SQL/Postgres do not allow GROUP BY alias — repeat the expression there);
-- do not assume every engine lets you GROUP BY the SELECT alias.

SELECT COUNT(1) AS bad_rows FROM joined_campaign
WHERE clicks > impressions          -- CTR cannot exceed 100%
   OR purchases > sessions          -- more buyers than visits?
   OR spend < 0 OR revenue < 0
   OR date > CURRENT_DATE;          -- future-dated rows?
