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
