-- Practical Data Analytics with SQL and Python — chapter illustrative tables
-- Run AFTER 00-setup/00_schema.sql and 00-setup/01_seed_data.sql.
-- Dialect: DuckDB (uses range() to generate deterministic synthetic rows).
-- Idempotent: every table is dropped and recreated, safe to re-run.
--
-- Purpose: every chapter .sql file runs standalone after the three 00-setup
-- scripts. Where the book gives exact numbers for an example, the seed
-- reproduces them exactly (campaign_weekly Simpson table, monthly_campaign
-- waterfall, weekly_segments shift-share, experiment_sessions 420/485,
-- sessions DiD cells, applications WOE bins, user_events cohort triangle,
-- ad_clicks/identity_map match rate 0.765, joined_campaign_device Search
-- device split). Elsewhere rows are deterministic synthetic data with the
-- right shape and plausible distributions (boston approximates the book's
-- summary statistics; it is NOT the original Boston housing dataset).

-- ---------------------------------------------------------------------------
-- Chapter 2 aliases: the book's table names for the campaign tables.
-- Seeded from the campaign tables so the join/reconciliation queries tie out
-- (spend 9490, clicks 12616, purchases 474).
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS ad_delivery;
CREATE TABLE ad_delivery AS SELECT * FROM campaign_ads;

DROP TABLE IF EXISTS website_visits;
CREATE TABLE website_visits AS SELECT * FROM campaign_visits;

DROP TABLE IF EXISTS conversions;
CREATE TABLE conversions AS SELECT * FROM campaign_conversions;

-- ---------------------------------------------------------------------------
-- customers (Ch.3 cleansing, Ch.4 channel share)
-- 200 rows: customer_id 1..180 plus 20 duplicate-key rows (later loaded_at),
-- with NULLs, placeholder text, empty strings, and non-sensible ages so the
-- profiling / fill-rate / dedupe queries have something to find.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS customers;
CREATE TABLE customers (
    customer_id BIGINT,
    email       VARCHAR,
    phone       VARCHAR,
    age         BIGINT,
    channel     VARCHAR,
    signup_date DATE,
    revenue     DOUBLE,
    loaded_at   TIMESTAMP
);
INSERT INTO customers
SELECT
    CASE WHEN i > 180 THEN i - 180 ELSE i END AS customer_id,
    CASE WHEN i % 10 = 0 THEN NULL
         ELSE 'user' || i || '@example.com' END AS email,
    CASE WHEN i % 7 = 0 THEN NULL
         ELSE '555-01' || lpad(CAST(i % 100 AS VARCHAR), 2, '0') END AS phone,
    CASE WHEN i % 25 = 0 THEN NULL
         WHEN i % 40 = 0 THEN -5
         WHEN i % 50 = 0 THEN 150
         ELSE 18 + (i * 7) % 60 END AS age,
    CASE i % 12
         WHEN 0 THEN NULL
         WHEN 1 THEN ''
         WHEN 2 THEN 'NA'
         WHEN 3 THEN 'unknown'
         WHEN 4 THEN ' srch '
         WHEN 5 THEN 'Paid Search'
         WHEN 6 THEN 'Search'
         WHEN 7 THEN 'Search'
         WHEN 8 THEN 'Social'
         WHEN 9 THEN 'Social'
         WHEN 10 THEN 'Email'
         ELSE 'Organic' END AS channel,
    CASE WHEN i % 15 = 0 THEN NULL
         ELSE DATE '2025-01-01' + CAST((i * 3) % 330 AS INTEGER) END AS signup_date,
    CASE WHEN i % 9 = 0 THEN 0.0 ELSE (i % 13) * 10.0 END AS revenue,
    TIMESTAMP '2026-11-01 00:00:00' + INTERVAL 1 DAY * CAST(i AS INTEGER) AS loaded_at
FROM range(1, 201) AS t(i);

-- ---------------------------------------------------------------------------
-- boston (Ch.4 distributions, Ch.5 deciles, Ch.6 segments)
-- 506 synthetic tracts approximating the book's summaries: medv mean ~22.5,
-- quartiles ~17/21/25, capped at 50 (16 tracts), rad counts exact
-- (24:132, 5:115, 4:110, 3:38, 6:26, 2:24, 8:24, 1:20, 7:17),
-- chas = 1 for 35 tracts, lstat negatively related to medv.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS boston;
CREATE TABLE boston (
    medv  DOUBLE,
    lstat DOUBLE,
    rad   BIGINT,
    chas  BIGINT,
    rm    DOUBLE
);
INSERT INTO boston
WITH base AS (
    SELECT i,
           ((i * 197) % 506) / 505.0 AS q,          -- permuted quantile rank
           (i * 53) % 11 - 5 AS noise
    FROM range(1, 507) AS t(i)
),
priced AS (
    SELECT i, noise,
           CASE WHEN q >= 0.970 THEN 50.0
                WHEN q < 0.25 THEN 5.0  + (17.03 - 5.0)  * (q / 0.25)
                WHEN q < 0.50 THEN 17.03 + (21.20 - 17.03) * ((q - 0.25) / 0.25)
                WHEN q < 0.75 THEN 21.20 + (25.00 - 21.20) * ((q - 0.50) / 0.25)
                WHEN q < 0.90 THEN 25.00 + (34.80 - 25.00) * ((q - 0.75) / 0.15)
                ELSE 34.80 + (46.00 - 34.80) * ((q - 0.90) / 0.068)
           END AS medv
    FROM base
)
SELECT
    round(medv, 2) AS medv,
    round(greatest(1.0, least(38.0, 34.0 - 0.85 * medv + noise)), 2) AS lstat,
    CASE WHEN i <= 132 THEN 24
         WHEN i <= 247 THEN 5
         WHEN i <= 357 THEN 4
         WHEN i <= 395 THEN 3
         WHEN i <= 421 THEN 6
         WHEN i <= 445 THEN 2
         WHEN i <= 469 THEN 8
         WHEN i <= 489 THEN 1
         ELSE 7 END AS rad,
    CASE WHEN i % 15 = 0 OR i IN (505, 506) THEN 1 ELSE 0 END AS chas,  -- 35 tracts
    round(4.5 + medv / 12.0 + noise * 0.05, 3) AS rm
FROM priced;

-- ---------------------------------------------------------------------------
-- Identity matching (Ch.4) and intent features (Ch.10)
-- ad_clicks: 1,000 clicks; user_id known for the first 380 (38% of the
-- 1,000 users below, Ch.10 coverage). identity_map matches 765 clicks
-- (match rate 0.765). labeled_pairs: TP 455, FP 44, FN 33, TN 468
-- (precision 0.912, recall 0.932).
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS users;
CREATE TABLE users (user_id BIGINT);
INSERT INTO users SELECT i FROM range(1, 1001) AS t(i);

DROP TABLE IF EXISTS ad_clicks;
CREATE TABLE ad_clicks (
    click_id    BIGINT,
    user_id     BIGINT,
    clicked_ad  BIGINT
);
INSERT INTO ad_clicks
SELECT i AS click_id,
       CASE WHEN i <= 380 THEN i ELSE NULL END AS user_id,
       CASE WHEN i % 3 = 0 THEN 0 ELSE 1 END AS clicked_ad
FROM range(1, 1001) AS t(i);

DROP TABLE IF EXISTS identity_map;
CREATE TABLE identity_map (
    click_id BIGINT,
    user_id  BIGINT
);
INSERT INTO identity_map
SELECT i AS click_id, 10000 + i AS user_id
FROM range(1, 766) AS t(i);

DROP TABLE IF EXISTS labeled_pairs;
CREATE TABLE labeled_pairs (
    matched     BOOLEAN,
    same_person BOOLEAN
);
INSERT INTO labeled_pairs
SELECT i <= 499 AS matched,                       -- TP+FP = 455+44
       (i <= 455 OR (i > 499 AND i <= 532)) AS same_person  -- TP, then FN 33
FROM range(1, 1001) AS t(i);

DROP TABLE IF EXISTS organic_clicks;
CREATE TABLE organic_clicks (
    user_id         BIGINT,
    clicked_organic BIGINT
);
INSERT INTO organic_clicks  -- 920 of 1,000 users = 92% coverage (Ch.10)
SELECT i AS user_id,
       CASE WHEN i % 4 = 0 THEN 0 ELSE 1 END AS clicked_organic
FROM range(1, 921) AS t(i);

-- ---------------------------------------------------------------------------
-- sessions (Ch.5 duration deciles, Ch.9 difference-in-differences)
-- 50,000 sessions per region x period cell with the book's exact purchase
-- counts: treated 2,000 -> 2,400; control 1,900 -> 2,050.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS sessions;
CREATE TABLE sessions (
    session_id   BIGINT,
    region       VARCHAR,
    period       VARCHAR,
    duration_sec DOUBLE,
    purchased    BIGINT
);
INSERT INTO sessions
SELECT i AS session_id,
       CASE WHEN i <= 100000 THEN 'treated' ELSE 'control' END AS region,
       CASE WHEN (i - 1) % 100000 < 50000 THEN 'before' ELSE 'after' END AS period,
       30.0 + (i * 37) % 600
           + CASE WHEN (i - 1) % 50000 <
                       CASE WHEN i <= 50000 THEN 2000
                            WHEN i <= 100000 THEN 2400
                            WHEN i <= 150000 THEN 1900
                            ELSE 2050 END
                  THEN 120.0 ELSE 0.0 END AS duration_sec,
       CASE WHEN (i - 1) % 50000 <
                 CASE WHEN i <= 50000 THEN 2000
                      WHEN i <= 100000 THEN 2400
                      WHEN i <= 150000 THEN 1900
                      ELSE 2050 END
            THEN 1 ELSE 0 END AS purchased
FROM range(1, 200001) AS t(i);

-- ---------------------------------------------------------------------------
-- borrowers (Ch.5 utilization deciles, WOE / information value)
-- 1,000 borrowers; default rate rises with utilization, every decile has
-- both goods and bads so the WOE logarithm is defined.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS borrowers;
CREATE TABLE borrowers (
    borrower_id BIGINT,
    utilization DOUBLE,
    defaulted   BIGINT
);
INSERT INTO borrowers
SELECT i AS borrower_id,
       round(0.01 + 0.98 * ((i * 613) % 1000) / 999.0, 4) AS utilization,
       CASE WHEN (i * 73) % 100 <
                 4 + 45 * (0.01 + 0.98 * ((i * 613) % 1000) / 999.0)
            THEN 1 ELSE 0 END AS defaulted
FROM range(1, 1001) AS t(i);

-- ---------------------------------------------------------------------------
-- campaign_weekly (Ch.6 Simpson's paradox) — the book's exact table.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS campaign_weekly;
CREATE TABLE campaign_weekly (
    week      BIGINT,
    channel   VARCHAR,
    spend     DOUBLE,
    purchases BIGINT
);
INSERT INTO campaign_weekly VALUES
    (1, 'Search', 9000, 500),
    (1, 'Social', 2000, 50),
    (2, 'Search', 3000, 200),
    (2, 'Social', 8000, 250);

-- ---------------------------------------------------------------------------
-- user_events (Ch.6 cohorts) — the book's cohort triangle:
-- Jan cohort 1,000 (420 / 300 / 240 active in months 1-3),
-- Feb cohort 1,200 (540 / 408), Mar cohort 900 (405).
-- Extra day-1/3/7/14 events (subsets of month-0 users) feed the
-- day-index retention query without changing monthly active counts.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS user_events;
CREATE TABLE user_events (
    user_id    BIGINT,
    event_date DATE
);
INSERT INTO user_events
WITH cohorts AS (
    SELECT * FROM (VALUES
        (DATE '2026-01-01', 1,    1000, 420, 300, 240),
        (DATE '2026-02-01', 1001, 1200, 540, 408, 0),
        (DATE '2026-03-01', 2201, 900,  405, 0,   0)
    ) AS c(cohort_month, first_user, cohort_size, m1, m2, m3)
),
monthly AS (
    SELECT first_user + k - 1 AS user_id,
           CAST(cohort_month + INTERVAL 1 MONTH * CAST(month_index AS INTEGER)
                AS DATE) AS event_date
    FROM cohorts
    CROSS JOIN (VALUES (0), (1), (2), (3)) AS mi(month_index)
    CROSS JOIN range(1, 1201) AS r(k)
    WHERE k <= CASE month_index WHEN 0 THEN cohort_size
                                WHEN 1 THEN m1
                                WHEN 2 THEN m2
                                ELSE m3 END
),
early AS (
    SELECT first_user + k - 1 AS user_id,
           cohort_month + CAST(day_index AS INTEGER) AS event_date
    FROM cohorts
    CROSS JOIN (VALUES (1), (3), (7), (14)) AS di(day_index)
    CROSS JOIN range(1, 601) AS r(k)
    WHERE k <= cohort_size * (60 - day_index) / 100
)
SELECT * FROM monthly
UNION ALL
SELECT * FROM early;

-- ---------------------------------------------------------------------------
-- joined_campaign_device (Ch.7 segment funnel)
-- Search split is the book's: mobile 4,190/168, desktop 2,794/206
-- (totals tie to 6,984 sessions / 374 purchases). Social split sums to
-- 4,105 / 100.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS joined_campaign_device;
CREATE TABLE joined_campaign_device (
    channel   VARCHAR,
    device    VARCHAR,
    sessions  BIGINT,
    purchases BIGINT
);
INSERT INTO joined_campaign_device VALUES
    ('Search', 'mobile',  4190, 168),
    ('Search', 'desktop', 2794, 206),
    ('Social', 'mobile',  2463, 60),
    ('Social', 'desktop', 1642, 40);

-- ---------------------------------------------------------------------------
-- events (Ch.7 user-level funnel), November 2026:
-- 10,000 visited, 6,000 signed up, 4,500 activated, 2,000 purchased (nested).
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS events;
CREATE TABLE events (
    user_id    BIGINT,
    event_name VARCHAR,
    event_ts   TIMESTAMP
);
INSERT INTO events
SELECT i AS user_id, 'visit' AS event_name,
       TIMESTAMP '2026-11-01 09:00:00' + INTERVAL 1 DAY * CAST(i % 28 AS INTEGER)
FROM range(1, 10001) AS t(i)
UNION ALL
SELECT i, 'signup',
       TIMESTAMP '2026-11-01 10:00:00' + INTERVAL 1 DAY * CAST(i % 28 AS INTEGER)
FROM range(1, 6001) AS t(i)
UNION ALL
SELECT i, 'activate',
       TIMESTAMP '2026-11-01 11:00:00' + INTERVAL 1 DAY * CAST(i % 28 AS INTEGER)
FROM range(1, 4501) AS t(i)
UNION ALL
SELECT i, 'purchase',
       TIMESTAMP '2026-11-01 12:00:00' + INTERVAL 1 DAY * CAST(i % 28 AS INTEGER)
FROM range(1, 2001) AS t(i);

-- ---------------------------------------------------------------------------
-- monthly_campaign (Ch.8 waterfall) — the book's exact example:
-- Oct 20,000 sessions / 1,000 purchases / $100,000;
-- Nov 22,400 / 1,070 / $112,000; High-value AOV 160 -> 168 (500 -> 510
-- purchases), Low-value AOV 40 -> 47 (500 -> 560).
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS monthly_campaign;
CREATE TABLE monthly_campaign (
    month     DATE,
    channel   VARCHAR,
    sessions  BIGINT,
    purchases BIGINT,
    revenue   DOUBLE
);
INSERT INTO monthly_campaign VALUES
    (DATE '2026-10-01', 'High-value', 12000, 500, 80000),
    (DATE '2026-10-01', 'Low-value',   8000, 500, 20000),
    (DATE '2026-11-01', 'High-value', 13000, 510, 85680),
    (DATE '2026-11-01', 'Low-value',   9400, 560, 26320);

-- ---------------------------------------------------------------------------
-- experiment_sessions (Ch.9 A/B test): 10,000 sessions per variant,
-- control 420 purchases (4.20%), variant 485 (4.85%).
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS experiment_sessions;
CREATE TABLE experiment_sessions (
    session_id BIGINT,
    variant    VARCHAR,
    purchased  BIGINT,
    revenue    DOUBLE
);
INSERT INTO experiment_sessions
SELECT i AS session_id,
       CASE WHEN i <= 10000 THEN 'control' ELSE 'variant' END AS variant,
       CASE WHEN (i - 1) % 10000 <
                 CASE WHEN i <= 10000 THEN 420 ELSE 485 END
            THEN 1 ELSE 0 END AS purchased,
       CASE WHEN (i - 1) % 10000 <
                 CASE WHEN i <= 10000 THEN 420 ELSE 485 END
            THEN 80.0 ELSE 0.0 END AS revenue
FROM range(1, 20001) AS t(i);

-- ---------------------------------------------------------------------------
-- orders (Ch.10 features/labels, Ch.14 RFM + segment validation)
-- 3,000 orders for customers 1..500, 2026-08-03 .. ~2027-02-28, so the
-- 90-day feature window, 30-day label window, and post-2026-11-30
-- validation window all contain orders. amount = order_amount (the book
-- uses both names in different chapters).
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS orders;
CREATE TABLE orders (
    order_id     BIGINT,
    customer_id  BIGINT,
    order_date   DATE,
    channel      VARCHAR,
    amount       DOUBLE,
    order_amount DOUBLE
);
INSERT INTO orders
SELECT i AS order_id,
       1 + (i * 29) % 500 AS customer_id,
       DATE '2026-08-03' + CAST((i * 37) % 210 AS INTEGER) AS order_date,
       CASE i % 3 WHEN 0 THEN 'Search' WHEN 1 THEN 'Social'
                  ELSE 'Email' END AS channel,
       20.0 + (i * 53) % 180 AS amount,
       20.0 + (i * 53) % 180 AS order_amount
FROM range(1, 3001) AS t(i);

-- ---------------------------------------------------------------------------
-- applications (Ch.13 WOE bins + logistic score) — the book's exact bin
-- counts: goods 450/300/150/60/40, bads 25/40/45/40/10 across
-- <30% / 30-<60% / 60-<90% / >=90% / missing utilization.
-- Other features are deterministic synthetic values.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS applications;
CREATE TABLE applications (
    applicant_id      BIGINT,
    utilization       DOUBLE,
    dti               DOUBLE,
    delinquencies_2y  BIGINT,
    inquiries_6m      BIGINT,
    history_years     DOUBLE,
    income            DOUBLE,
    bad               BIGINT
);
INSERT INTO applications
WITH bins AS (
    SELECT * FROM (VALUES
        (1, 0.05, 0.25, 450, 25),    -- utilization < 30%
        (2, 0.32, 0.25, 300, 40),    -- 30% - <60%
        (3, 0.62, 0.25, 150, 45),    -- 60% - <90%
        (4, 0.90, 0.25, 60,  40),    -- >= 90% (some above 1.0, as in the book)
        (5, NULL, 0.0,  40,  10)     -- missing
    ) AS b(bin_idx, util_lo, util_span, goods, bads)
),
expanded AS (
    SELECT util_lo, util_span, goods, bads, k,
           row_number() OVER (ORDER BY bin_idx, k) AS applicant_id
    FROM bins CROSS JOIN range(1, 476) AS r(k)
    WHERE k <= goods + bads
)
SELECT applicant_id,
       CASE WHEN util_lo IS NULL THEN NULL
            ELSE round(util_lo + util_span * ((k * 37) % 100) / 100.0, 4)
       END AS utilization,
       round(0.10 + 0.50 * ((applicant_id * 41) % 100) / 100.0, 4) AS dti,
       (applicant_id * 7) % 4 AS delinquencies_2y,
       (applicant_id * 11) % 6 AS inquiries_6m,
       round(1.0 + (applicant_id * 13) % 20, 1) AS history_years,
       30000.0 + (applicant_id * 977) % 90000 AS income,
       CASE WHEN k > goods THEN 1 ELSE 0 END AS bad
FROM expanded;

-- ---------------------------------------------------------------------------
-- customer_segments (Ch.14): labels as of 2026-11-30 for customers 1..500.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS customer_segments;
CREATE TABLE customer_segments (
    customer_id   BIGINT,
    segment       VARCHAR,
    as_of_date    DATE,
    model_version VARCHAR
);
INSERT INTO customer_segments
SELECT i AS customer_id,
       CASE WHEN i % 4 = 0 THEN 'Champions'
            WHEN i % 4 IN (1, 2) THEN 'Regulars'
            ELSE 'At-risk' END AS segment,
       DATE '2026-11-30' AS as_of_date,
       'rfm-v1' AS model_version
FROM range(1, 501) AS t(i);

-- ---------------------------------------------------------------------------
-- daily_campaign (Ch.15): 98 days from 2026-09-07 (a Monday) for Search
-- (rising trend + weekly seasonality, CPA ~ $17, mirroring the book's
-- synthetic series) plus a smaller Social series.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS daily_campaign;
CREATE TABLE daily_campaign (
    date      DATE,
    channel   VARCHAR,
    spend     DOUBLE,
    purchases BIGINT
);
INSERT INTO daily_campaign
WITH days AS (
    SELECT i AS t,
           DATE '2026-09-07' + CAST(i AS INTEGER) AS date,
           CASE i % 7 WHEN 0 THEN 8 WHEN 1 THEN 6 WHEN 2 THEN 4 WHEN 3 THEN 2
                      WHEN 4 THEN 0 WHEN 5 THEN -14 ELSE -10 END AS season
    FROM range(0, 98) AS r(i)
),
search AS (
    SELECT date, 'Search' AS channel,
           CAST(round(greatest(5.0, 70 + 0.30 * t + season
                        + 5 * sin(t * 1.7))) AS BIGINT) AS purchases
    FROM days
)
SELECT date, channel, round(purchases * 17.0, 2) AS spend, purchases
FROM search
UNION ALL
SELECT date, 'Social', round(purchases * 31.0, 2),
       CAST(round(purchases * 0.35) AS BIGINT)
FROM search;

-- ---------------------------------------------------------------------------
-- weekly_segments (Ch.16 shift-share) — the book's exact segment table:
-- overall CVR 5.00% -> 4.60%; within -0.00438, mix +0.00032,
-- interaction +0.00006.
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS weekly_segments;
CREATE TABLE weekly_segments (
    segment  VARCHAR,
    week     BIGINT,
    sessions BIGINT,
    orders   BIGINT
);
INSERT INTO weekly_segments VALUES
    ('Search desktop', 1, 60000, 4200),
    ('Search desktop', 2, 58000, 3770),
    ('Search mobile',  1, 50000, 2500),
    ('Search mobile',  2, 48000, 2208),
    ('Social mobile',  1, 60000, 1800),
    ('Social mobile',  2, 56000, 1232),
    ('Social desktop', 1, 10000, 400),
    ('Social desktop', 2, 8000,  300),
    ('Email',          1, 20000, 1100),
    ('Email',          2, 20000, 1230);
