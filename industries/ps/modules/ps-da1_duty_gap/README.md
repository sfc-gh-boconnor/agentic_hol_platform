# PS-DA1: Put one number on the duty gap

| | |
|---|---|
| **Persona** | Data Analyst |
| **Time** | ~25 min |
| **Prerequisites** | PS-C0 |

## Business question
> How much duty is at risk because loads weigh more at the scanner than on the declaration, and at which ports and importers?

Border Force and the revenue body each quote a different figure today. One definition, reused by every tool, means they argue about action instead of arithmetic.

## What you'll build
- Semantic view `ANALYTICS.PS_BORDER_REVENUE_SV`: consignments, ports and importers with the duty gap, declared duty and weight gap defined once
- The duty gap by port, by commodity and by importer, asked in plain English

## Steps
### Define the duty gap once
```prompt
Create the semantic view AIHOL.ANALYTICS.PS_BORDER_REVENUE_SV over AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS (primary key CONSIGNMENT_ID), PS_PORTS (PORT_ID) and PS_ORGANISATIONS (ORG_ID), joined on PORT_ID and IMPORTER_ORG_ID. Name the logical tables consignments, ports and importers. Dimensions: ports.port_name, ports.port_mode (MODE), ports.port_region (REGION), consignments.commodity, consignments.origin_region, consignments.arrival_month (DATE_TRUNC month of ARRIVED_ON), importers.importer_name (ORG_NAME) and importers.importer_id (ORG_ID). Fact consignments.excess_duty_gbp: for scanned loads where SCANNED_WEIGHT_KG is above DECLARED_WEIGHT_KG, (SCANNED_WEIGHT_KG - DECLARED_WEIGHT_KG) * DUTY_RATE_PER_KG, otherwise 0. Metrics: consignments.consignment_count, consignments.scanned_consignments, consignments.declared_duty_gbp (sum of DUTY_DECLARED_GBP), consignments.duty_gap_gbp (sum of excess_duty_gbp, synonyms duty gap, missing duty, revenue at risk) and consignments.weight_gap_pct (scanned minus declared weight as a percentage of declared, scanned loads only). Don't ask which tables to use.
```
Expect: the semantic view created
Check: ps_da1_semantic_view

### Ask where the gap is
```prompt
Using the semantic view AIHOL.ANALYTICS.PS_BORDER_REVENUE_SV, show the duty gap and the number of scanned consignments by port name, highest duty gap first.
```
Expect: Calderford Ferry Terminal at about £25.5m and Fallowmouth Harbour at about £22.0m, far ahead of the other six ports (£2.5m to £4.0m)
Check: ps_da1_semantic_query

### Narrow it to tobacco
```prompt
Using the same semantic view, for Tobacco products only, show the weight gap percentage and duty gap by port name, largest weight gap first.
```
Expect: Calderford about 14.8% and Fallowmouth about 12.8% heavier than declared, against about 1% to 2% at every other port

### Find who drives it at Calderford
```prompt
Using the same semantic view, for Calderford Ferry Terminal, show the duty gap and consignment count by importer name, top 10 by duty gap.
```
Expect: eight importers carry between £1.4m and £3.9m each (Greystone Trading Ltd highest at about £3.9m), then the gap drops to about £135k

**Important:** the duty gap is an indicator from scanned weight and illustrative duty rates. It points to where an officer should look, it is not a finding against any importer. The planted pattern is a group of young importers under-declaring tobacco at two ports. PS-FO1 ranks individual loads and PS-INV1 follows the network.
