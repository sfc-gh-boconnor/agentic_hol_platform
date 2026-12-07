-- TC-NO1 answer key
-- 1. Flag every site-hour whose dropped-call rate is well above that site's own last 7 days
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.TC_SITE_ALERTS AS
WITH b AS (
    SELECT SITE_ID, HOUR_TS, DROPPED_CALL_RATE_PCT,
           AVG(DROPPED_CALL_RATE_PCT)    OVER (PARTITION BY SITE_ID ORDER BY HOUR_TS ROWS BETWEEN 168 PRECEDING AND 1 PRECEDING) AS BASELINE_PCT,
           STDDEV(DROPPED_CALL_RATE_PCT) OVER (PARTITION BY SITE_ID ORDER BY HOUR_TS ROWS BETWEEN 168 PRECEDING AND 1 PRECEDING) AS BASELINE_SD,
           COUNT(DROPPED_CALL_RATE_PCT)  OVER (PARTITION BY SITE_ID ORDER BY HOUR_TS ROWS BETWEEN 168 PRECEDING AND 1 PRECEDING) AS HISTORY_HOURS
      FROM AIHOL.TELCO.TC_NETWORK_KPIS
)
SELECT SITE_ID, HOUR_TS, DROPPED_CALL_RATE_PCT, ROUND(BASELINE_PCT, 2) AS BASELINE_PCT,
       ROUND((DROPPED_CALL_RATE_PCT - BASELINE_PCT) / NULLIF(BASELINE_SD, 0), 1) AS Z_SCORE
  FROM b
 WHERE HISTORY_HOURS >= 24 AND DROPPED_CALL_RATE_PCT > BASELINE_PCT + 3 * BASELINE_SD;

SELECT COUNT(*) AS ALERT_HOURS, COUNT(DISTINCT SITE_ID) AS SITES FROM AIHOL.ANALYTICS.TC_SITE_ALERTS;

-- 2. Which outages did the alerts warn about, and how early?
SELECT COUNT(*) AS OUTAGES,
       COUNT_IF(FIRST_ALERT IS NOT NULL) AS WARNED,
       MEDIAN(DATEDIFF(hour, FIRST_ALERT, STARTED_AT)) AS MEDIAN_HOURS_OF_WARNING
  FROM (SELECT o.OUTAGE_ID, o.STARTED_AT, MIN(a.HOUR_TS) AS FIRST_ALERT
          FROM AIHOL.TELCO.TC_OUTAGES o
          LEFT JOIN AIHOL.ANALYTICS.TC_SITE_ALERTS a
            ON a.SITE_ID = o.SITE_ID AND a.HOUR_TS BETWEEN DATEADD(hour, -72, o.STARTED_AT) AND o.STARTED_AT
         GROUP BY 1, 2);

SELECT o.CAUSE, COUNT(*) AS OUTAGES, COUNT_IF(a.SITE_ID IS NOT NULL) AS WARNED
  FROM AIHOL.TELCO.TC_OUTAGES o
  LEFT JOIN (SELECT DISTINCT SITE_ID FROM AIHOL.ANALYTICS.TC_SITE_ALERTS) a USING (SITE_ID)
 GROUP BY 1 ORDER BY 2 DESC;

-- 3. One definition of network health for Analyst and agents
CREATE OR REPLACE SEMANTIC VIEW AIHOL.ANALYTICS.TC_NETWORK_SV
  TABLES (
    kpis AS AIHOL.TELCO.TC_NETWORK_KPIS PRIMARY KEY (SITE_ID, HOUR_TS) WITH SYNONYMS = ('network performance', 'hourly KPIs') COMMENT = 'One row per cell site per hour, November 2026',
    sites AS AIHOL.TELCO.TC_CELL_SITES PRIMARY KEY (SITE_ID) WITH SYNONYMS = ('cell sites', 'masts', 'cells') COMMENT = 'One row per cell site',
    outages AS AIHOL.TELCO.TC_OUTAGES PRIMARY KEY (OUTAGE_ID) WITH SYNONYMS = ('incidents', 'site outages') COMMENT = 'One row per site outage'
  )
  RELATIONSHIPS (
    kpi_site AS kpis (SITE_ID) REFERENCES sites,
    outage_site AS outages (SITE_ID) REFERENCES sites
  )
  FACTS (
    kpis.dropped_call_rate_pct AS DROPPED_CALL_RATE_PCT,
    kpis.dl_throughput_mbps AS DL_THROUGHPUT_MBPS
  )
  DIMENSIONS (
    sites.site_id AS SITE_ID, sites.region AS REGION, sites.technology AS TECHNOLOGY, sites.vendor AS VENDOR, sites.site_type AS SITE_TYPE,
    kpis.kpi_day AS HOUR_TS::DATE WITH SYNONYMS = ('date', 'day'),
    outages.cause AS CAUSE, outages.outage_day AS STARTED_AT::DATE
  )
  METRICS (
    kpis.avg_dropped_call_rate AS AVG(DROPPED_CALL_RATE_PCT) WITH SYNONYMS = ('dropped call rate', 'DCR', 'call drops'),
    kpis.avg_throughput_mbps AS AVG(DL_THROUGHPUT_MBPS) WITH SYNONYMS = ('download speed', 'throughput'),
    kpis.avg_latency_ms AS AVG(LATENCY_MS) WITH SYNONYMS = ('latency'),
    kpis.avg_availability_pct AS AVG(AVAILABILITY_PCT) WITH SYNONYMS = ('availability', 'uptime'),
    kpis.call_attempts AS SUM(CALL_ATTEMPTS),
    outages.outage_count AS COUNT(OUTAGE_ID) WITH SYNONYMS = ('number of outages'),
    outages.total_customers_affected AS SUM(CUSTOMERS_AFFECTED) WITH SYNONYMS = ('customers affected')
  )
  COMMENT = 'Brightwave network health: one definition of dropped calls, throughput, availability and outages (TC-NO1)';

SELECT * FROM SEMANTIC_VIEW(AIHOL.ANALYTICS.TC_NETWORK_SV DIMENSIONS sites.region METRICS kpis.avg_dropped_call_rate, kpis.avg_availability_pct)
 ORDER BY AVG_DROPPED_CALL_RATE DESC;
