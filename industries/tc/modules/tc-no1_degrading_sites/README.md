# TC-NO1: Find the cell sites about to fail

| | |
|---|---|
| **Persona** | Network Operations |
| **Time** | ~35 min |
| **Prerequisites** | TC-C0 |

## Business question
> Which cell sites are degrading towards an outage, and how much warning do their KPIs give us?

## What you'll build
- Table `ANALYTICS.TC_SITE_ALERTS`: every site-hour whose dropped-call rate is far above that site's own last 7 days
- A measure of how many outages the alerts warned about, and how early
- Semantic view `ANALYTICS.TC_NETWORK_SV`: dropped calls, throughput, availability and outages by region, technology, vendor and day

## Steps
### Flag the sites that are drifting
```prompt
Create the table AIHOL.ANALYTICS.TC_SITE_ALERTS from AIHOL.TELCO.TC_NETWORK_KPIS. For each SITE_ID and HOUR_TS, work out the average and standard deviation of DROPPED_CALL_RATE_PCT over that site's previous 168 hours (not including the current hour). Keep only hours with at least 24 hours of history where DROPPED_CALL_RATE_PCT is more than 3 standard deviations above that average. Columns: SITE_ID, HOUR_TS, DROPPED_CALL_RATE_PCT, BASELINE_PCT and Z_SCORE. Then show the number of alert hours and distinct sites. Don't ask which source to use.
```
Expect: 1,052 alert hours across 24 sites
Check: tc_no1_alerts
**Tip:** comparing each site with its own history matters. Some sites always drop more calls because of poor coverage, and a single threshold would flag them all the time.

### Measure the warning
```prompt
Join AIHOL.TELCO.TC_OUTAGES to AIHOL.ANALYTICS.TC_SITE_ALERTS on SITE_ID, counting alerts in the 72 hours before each outage's STARTED_AT. Show how many of the outages had at least one alert, the median hours between the first alert and the outage, and the same counts by CAUSE.
```
Expect: 24 of 36 outages warned, a median of 66.5 hours ahead; every radio unit, backhaul and overheating outage warned, none of the 12 mains power or fibre cut outages
**Important:** sudden failures such as power loss give no warning in the KPIs. Those need a different signal, such as power alarms.

### Define network health once
```prompt
Create the semantic view AIHOL.ANALYTICS.TC_NETWORK_SV over AIHOL.TELCO: logical tables kpis (TC_NETWORK_KPIS, key SITE_ID and HOUR_TS), sites (TC_CELL_SITES, key SITE_ID) and outages (TC_OUTAGES, key OUTAGE_ID), with kpis and outages both joined to sites on SITE_ID. Dimensions: sites.site_id, sites.region, sites.technology, sites.vendor, sites.site_type, kpis.kpi_day (date of HOUR_TS), outages.cause, outages.outage_day (date of STARTED_AT). Metrics: kpis.avg_dropped_call_rate (average DROPPED_CALL_RATE_PCT), kpis.avg_throughput_mbps, kpis.avg_latency_ms, kpis.avg_availability_pct, kpis.call_attempts (sum), outages.outage_count (count of OUTAGE_ID) and outages.total_customers_affected (sum of CUSTOMERS_AFFECTED). Add synonyms such as DCR for dropped call rate. Don't ask which source to use.
```
Expect: the semantic view created, with 3 tables, 8 dimensions and 7 metrics
Check: tc_no1_semantic_view

### Ask it a question
```prompt
Using the semantic view AIHOL.ANALYTICS.TC_NETWORK_SV, what were the average dropped-call rate and availability by region in November 2026, highest dropped-call rate first?
```
Expect: 10 regions, North East highest at 1.36% and Northern Ireland lowest at 1.15%
**Tip:** TC-AI1's network assistant answers from this same definition, so its numbers match yours.
