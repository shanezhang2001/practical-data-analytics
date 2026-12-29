-- Chapter 7. Funnel analysis
-- Practical Data Analytics with SQL and Python — companion SQL
-- Dialect: Presto/Trino flavor as in the book, adapted where noted so every
-- statement also runs in DuckDB (book version kept in comments).
-- Run 00-setup/00_schema.sql, 00-setup/01_seed_data.sql, and
-- 00-setup/02_seed_chapter_tables.sql first.

SELECT channel,
       SUM(impressions) AS impressions,
       SUM(clicks)      AS clicks,
       SUM(sessions)    AS sessions,
       SUM(purchases)   AS purchases,
       CAST(SUM(clicks)    AS DOUBLE) / NULLIF(SUM(impressions), 0) AS ctr,
       CAST(SUM(sessions)  AS DOUBLE) / NULLIF(SUM(clicks), 0)      AS click_to_session,
       CAST(SUM(purchases) AS DOUBLE) / NULLIF(SUM(sessions), 0)    AS session_cvr,
       CAST(SUM(purchases) AS DOUBLE) / NULLIF(SUM(impressions), 0) AS overall_cvr
FROM joined_campaign
GROUP BY channel;
-- Search: 250600, 7788, 6984, 374; ctr 0.0311, click_to_session 0.897,
--         session_cvr 0.0536, overall_cvr 0.00149
-- Social: 313000, 4828, 4105, 100; ctr 0.0154, click_to_session 0.850,
--         session_cvr 0.0244, overall_cvr 0.00032

SELECT channel, device,
       SUM(sessions)  AS sessions,
       SUM(purchases) AS purchases,
       CAST(SUM(purchases) AS DOUBLE) / NULLIF(SUM(sessions), 0) AS session_cvr
FROM joined_campaign_device
GROUP BY channel, device
ORDER BY channel, device;

WITH per_user AS (
  SELECT user_id,
         MIN(CASE WHEN event_name = 'visit'    THEN event_ts END) AS t_visit,
         MIN(CASE WHEN event_name = 'signup'   THEN event_ts END) AS t_signup,
         MIN(CASE WHEN event_name = 'activate' THEN event_ts END) AS t_activate,
         MIN(CASE WHEN event_name = 'purchase' THEN event_ts END) AS t_purchase
  FROM events
  WHERE event_ts >= DATE '2026-11-01' AND event_ts < DATE '2026-12-01'
  GROUP BY user_id
)
SELECT COUNT(1)                                        AS visited,
       COUNT(t_signup)                                 AS signed_up,
       COUNT(t_activate)                               AS activated,
       COUNT(t_purchase)                               AS purchased,
       CAST(COUNT(t_signup)   AS DOUBLE) / COUNT(1)    AS visit_to_signup,
       CAST(COUNT(t_activate) AS DOUBLE) / NULLIF(COUNT(t_signup), 0)   AS signup_to_activate,
       CAST(COUNT(t_purchase) AS DOUBLE) / NULLIF(COUNT(t_activate), 0) AS activate_to_purchase
FROM per_user
WHERE t_visit IS NOT NULL;
