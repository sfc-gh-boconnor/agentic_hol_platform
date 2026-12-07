# MF-SC1: Find the suppliers making you late

| | |
|---|---|
| **Persona** | Supply Chain Analyst |
| **Time** | ~30 min |
| **Prerequisites** | MF-C0 |

## Business question
> Which suppliers deliver parts late, and is it getting worse, so procurement can act before a line stops for want of a spare?

## What you'll build
- Semantic view `ANALYTICS.MF_SUPPLY_SV`: purchase orders, late deliveries, on-time rate and spend by supplier, country, ship mode, part category and month
- Answers in plain English from Cortex Analyst, on that one definition of "late"

## Steps
### Define late once
```prompt
Create the semantic view AIHOL.ANALYTICS.MF_SUPPLY_SV over AIHOL.MANUFACTURING: logical tables purchase_orders (MF_PURCHASE_ORDERS, key PO_ID), parts (MF_PARTS, key PART_ID) and suppliers (MF_SUPPLIERS, key SUPPLIER_ID), with purchase_orders joined to parts on PART_ID and to suppliers on SUPPLIER_ID. Dimensions: supplier_name, country, supply_region, ship_mode, supplier_tier, part_category, status, order_month (month of ORDERED_ON). Metrics: orders (count of PO_ID), late_orders (orders with DELIVERED_ON after PROMISED_ON), late_rate (late_orders divided by delivered orders), on_time_rate, average_days_late (for late orders) and spend (sum of ORDER_VALUE_GBP). Leave out the contact and contract columns. Add synonyms such as OTD for on_time_rate. Don't ask which source to use.
```
Expect: the semantic view created, with 3 tables, 8 dimensions and 6 metrics
Check: mf_sc1_semantic_view

### Ask it where delays come from
```prompt
Using the semantic view AIHOL.ANALYTICS.MF_SUPPLY_SV, what is the late rate and number of orders by ship mode, highest late rate first?
```
Expect: Sea about 33% late, against about 9% for Road and Road and ferry
Check: mf_sc1_semantic_query

### Find who got worse
```prompt
Using AIHOL.ANALYTICS.MF_SUPPLY_SV, which 5 suppliers had the highest late rate on orders placed since August 2026, with country, orders and average days late?
```
Expect: Jessamor Castings Ltd (63%), Dunsel Drives Ltd (60%) and Hawtrey Precision Ltd (54%) far ahead of the rest, which are 34% or lower
**Tip:** two of the three are not shipping by sea, so the ship-mode answer alone would have missed them.

### Prove it matches the raw data
```prompt
Check that MF_SUPPLY_SV's overall late_rate equals the share of delivered orders in AIHOL.MANUFACTURING.MF_PURCHASE_ORDERS with DELIVERED_ON after PROMISED_ON, and show both numbers.
```
Expect: both are 16.9%
**Tip:** open orders have no delivery date yet, so they are left out of the rate. That rule now lives in one place for Analyst, agents and dashboards.
