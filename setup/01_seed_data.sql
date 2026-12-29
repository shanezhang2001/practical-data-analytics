-- Seed data: exact book numbers, 5 days x Search/Social. Run 00_schema.sql first.
-- Verify: Search spend 6350, purchases 374, revenue 29825, CPA 16.98;
--         Social spend 3140, purchases 100, revenue 7000, CPA 31.40.

INSERT INTO campaign_spend (date, channel, spend) VALUES
    (DATE '2026-11-02', 'Search', 1200),
    (DATE '2026-11-03', 'Search', 1250),
    (DATE '2026-11-04', 'Search', 1180),
    (DATE '2026-11-05', 'Search', 1320),
    (DATE '2026-11-06', 'Search', 1400),
    (DATE '2026-11-02', 'Social', 600),
    (DATE '2026-11-03', 'Social', 620),
    (DATE '2026-11-04', 'Social', 640),
    (DATE '2026-11-05', 'Social', 630),
    (DATE '2026-11-06', 'Social', 650);

INSERT INTO campaign_ads (date, channel, impressions, clicks) VALUES
    (DATE '2026-11-02', 'Search', 48000, 1440),
    (DATE '2026-11-03', 'Search', 49500, 1535),
    (DATE '2026-11-04', 'Search', 46200, 1338),
    (DATE '2026-11-05', 'Search', 52100, 1667),
    (DATE '2026-11-06', 'Search', 54800, 1808),
    (DATE '2026-11-02', 'Social', 60000, 900),
    (DATE '2026-11-03', 'Social', 62000, 930),
    (DATE '2026-11-04', 'Social', 58000, 870),
    (DATE '2026-11-05', 'Social', 65000, 1040),
    (DATE '2026-11-06', 'Social', 68000, 1088);

INSERT INTO campaign_visits (date, channel, sessions) VALUES
    (DATE '2026-11-02', 'Search', 1296),
    (DATE '2026-11-03', 'Search', 1366),
    (DATE '2026-11-04', 'Search', 1177),
    (DATE '2026-11-05', 'Search', 1500),
    (DATE '2026-11-06', 'Search', 1645),
    (DATE '2026-11-02', 'Social', 765),
    (DATE '2026-11-03', 'Social', 791),
    (DATE '2026-11-04', 'Social', 740),
    (DATE '2026-11-05', 'Social', 884),
    (DATE '2026-11-06', 'Social', 925);

INSERT INTO campaign_conversions (date, channel, purchases, revenue) VALUES
    (DATE '2026-11-02', 'Search', 65, 4875),
    (DATE '2026-11-03', 'Search', 74, 5920),
    (DATE '2026-11-04', 'Search', 53, 3975),
    (DATE '2026-11-05', 'Search', 83, 6640),
    (DATE '2026-11-06', 'Search', 99, 8415),
    (DATE '2026-11-02', 'Social', 20, 1400),
    (DATE '2026-11-03', 'Social', 19, 1330),
    (DATE '2026-11-04', 'Social', 21, 1470),
    (DATE '2026-11-05', 'Social', 20, 1400),
    (DATE '2026-11-06', 'Social', 20, 1400);

-- Verification query (expect Search 6350/374, Social 3140/100):
SELECT s.channel, SUM(s.spend) AS spend, SUM(c.purchases) AS purchases,
       SUM(s.spend) / SUM(c.purchases) AS cpa
FROM campaign_spend s
JOIN campaign_conversions c ON c.date = s.date AND c.channel = s.channel
GROUP BY s.channel;
