-- Chapter 2. The running example: digital campaign measurement
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

CREATE TABLE IF NOT EXISTS campaign_spend (
  date DATE, channel VARCHAR, spend DOUBLE
);
CREATE TABLE IF NOT EXISTS ad_delivery (
  date DATE, channel VARCHAR, impressions BIGINT, clicks BIGINT
);
CREATE TABLE IF NOT EXISTS website_visits (
  date DATE, channel VARCHAR, sessions BIGINT
);
CREATE TABLE IF NOT EXISTS conversions (
  date DATE, channel VARCHAR, purchases BIGINT, revenue DOUBLE
);

SELECT s.date, s.channel, s.spend,
       COALESCE(d.impressions, 0) AS impressions,
       COALESCE(d.clicks, 0)      AS clicks,
       COALESCE(v.sessions, 0)    AS sessions,
       COALESCE(c.purchases, 0)   AS purchases,
       COALESCE(c.revenue, 0.0)   AS revenue,
       CAST(d.clicks AS DOUBLE) / NULLIF(d.impressions, 0) AS ctr,
       s.spend / NULLIF(d.clicks, 0)                       AS cpc,
       s.spend / NULLIF(c.purchases, 0)                    AS cpa,
       c.revenue / NULLIF(s.spend, 0)                      AS roas,
       CAST(c.purchases AS DOUBLE) / NULLIF(v.sessions, 0) AS session_cvr
FROM campaign_spend s
LEFT JOIN ad_delivery    d ON d.date = s.date AND d.channel = s.channel
LEFT JOIN website_visits v ON v.date = s.date AND v.channel = s.channel
LEFT JOIN conversions    c ON c.date = s.date AND c.channel = s.channel
ORDER BY s.date, s.channel;

SELECT COUNT(1) AS rows_total,
       COUNT(DISTINCT (date, channel)) AS distinct_keys
FROM campaign_spend;
-- rows_total must equal distinct_keys at date x channel grain

SELECT channel,
       SUM(spend) AS spend, SUM(impressions) AS impressions,
       SUM(clicks) AS clicks, SUM(sessions) AS sessions,
       SUM(purchases) AS purchases, SUM(revenue) AS revenue,
       CAST(SUM(clicks) AS DOUBLE) / NULLIF(SUM(impressions), 0) AS ctr,
       SUM(spend) / NULLIF(SUM(clicks), 0)                        AS cpc,
       SUM(spend) / NULLIF(SUM(purchases), 0)                    AS cpa,
       SUM(revenue) / NULLIF(SUM(spend), 0)                      AS roas,
       CAST(SUM(sessions) AS DOUBLE) / NULLIF(SUM(clicks), 0)    AS click_to_session,
       CAST(SUM(purchases) AS DOUBLE) / NULLIF(SUM(sessions), 0) AS session_cvr
FROM joined_campaign
GROUP BY channel;

SELECT (SELECT SUM(spend) FROM campaign_spend)      AS spend_source,
       (SELECT SUM(spend) FROM joined_campaign)    AS spend_joined,
       (SELECT SUM(clicks) FROM ad_delivery)       AS clicks_source,
       (SELECT SUM(clicks) FROM joined_campaign)   AS clicks_joined,
       (SELECT SUM(purchases) FROM conversions)    AS purchases_source,
       (SELECT SUM(purchases) FROM joined_campaign) AS purchases_joined;
-- expect 9490 = 9490, 12616 = 12616, 474 = 474
