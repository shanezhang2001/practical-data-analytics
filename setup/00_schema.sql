-- Practical Data Analytics with SQL and Python — campaign tables schema
-- Dialect: Presto/Trino flavor as in the book; also DuckDB-compatible.
-- Grain for every table: one row per date x channel (2026-11-02..2026-11-06, Search/Social).
-- Idempotent: safe to re-run.

DROP TABLE IF EXISTS campaign_spend;
DROP TABLE IF EXISTS campaign_ads;
DROP TABLE IF EXISTS campaign_visits;
DROP TABLE IF EXISTS campaign_conversions;

CREATE TABLE campaign_spend (
    date    DATE,
    channel VARCHAR,
    spend   DOUBLE
);

CREATE TABLE campaign_ads (
    date        DATE,
    channel     VARCHAR,
    impressions BIGINT,
    clicks      BIGINT
);

CREATE TABLE campaign_visits (
    date     DATE,
    channel  VARCHAR,
    sessions BIGINT
);

CREATE TABLE campaign_conversions (
    date      DATE,
    channel   VARCHAR,
    purchases BIGINT,
    revenue   DOUBLE
);

-- Joined view used by later chapters (one row per date x channel)
DROP VIEW IF EXISTS joined_campaign;
CREATE VIEW joined_campaign AS
SELECT s.date, s.channel, s.spend,
       COALESCE(a.impressions, 0) AS impressions,
       COALESCE(a.clicks, 0)      AS clicks,
       COALESCE(v.sessions, 0)    AS sessions,
       COALESCE(c.purchases, 0)   AS purchases,
       COALESCE(c.revenue, 0.0)   AS revenue
FROM campaign_spend s
LEFT JOIN campaign_ads a ON a.date = s.date AND a.channel = s.channel
LEFT JOIN campaign_visits v ON v.date = s.date AND v.channel = s.channel
LEFT JOIN campaign_conversions c ON c.date = s.date AND c.channel = s.channel;
