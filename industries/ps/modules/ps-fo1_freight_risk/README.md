# PS-FO1: Rank the loads worth a second look

| | |
|---|---|
| **Persona** | Frontline Officer |
| **Time** | ~40 min |
| **Prerequisites** | PS-C0 |

## Business question
> With 15,000 unexamined loads a month and officers for a few hundred examinations, which loads should an officer look at first, and what do the paper records say?

The score ranks. The officer decides. The decision column stays empty until a person fills it.

## What you'll build
- Table `ML.PS_CONSIGNMENT_FEATURES`: one row per consignment with importer age, value per kilo and weight gap
- Classification model `ML.PS_RISK_MODEL`, trained on past examinations only
- Table `ML.PS_CONSIGNMENT_RISK`: a risk score for November's unexamined loads, with an empty `OFFICER_DECISION`
- Table `ANALYTICS.PS_EXAMINATION_FIELDS`: weights and outcomes read from 100 examination record PDFs

## Steps
### Build the features
```prompt
Create the table AIHOL.ML.PS_CONSIGNMENT_FEATURES from AIHOL.PUBLIC_SECTOR.PS_CONSIGNMENTS joined to PS_ORGANISATIONS on IMPORTER_ORG_ID. Columns: CONSIGNMENT_ID, ARRIVED_ON, PORT_ID, COMMODITY, ORIGIN_REGION, DECLARED_WEIGHT_KG, VALUE_PER_KG (declared value divided by declared weight, 2 decimals), IMPORTER_AGE_DAYS (days from the importer's INCORPORATED_ON to ARRIVED_ON), WAS_SCANNED, WEIGHT_GAP_PCT (scanned minus declared weight as a percentage of declared, 1 decimal, NULL when not scanned), WAS_EXAMINED and FOUND_NON_COMPLIANT. Then count the examined consignments before 1 November 2026, how many were non-compliant, and the unexamined ones from 1 November 2026.
```
Expect: 10,182 examined before November, 1,005 of them non-compliant, and 15,243 unexamined loads to score
Check: ps_fo1_features

### Train on past examinations
```prompt
Train a Snowflake ML classification model AIHOL.ML.PS_RISK_MODEL on AIHOL.ML.PS_CONSIGNMENT_FEATURES, only rows where WAS_EXAMINED is true and ARRIVED_ON is before 2026-11-01, with target FOUND_NON_COMPLIANT, using PORT_ID, COMMODITY, ORIGIN_REGION, DECLARED_WEIGHT_KG, VALUE_PER_KG, IMPORTER_AGE_DAYS, WAS_SCANNED and WEIGHT_GAP_PCT. Show its evaluation metrics and feature importance.
```
Expect: trained in about a minute, with precision about 0.68 and recall about 0.59 for non-compliant loads. IMPORTER_AGE_DAYS, VALUE_PER_KG and DECLARED_WEIGHT_KG rank highest, then WEIGHT_GAP_PCT

**Tip:** the model learns that very young importers declaring a very low value per kilo are the ones that turn out non-compliant. It does not know any company's name.

### Score November and leave the decision to the officer
```prompt
Create AIHOL.ML.PS_CONSIGNMENT_RISK for the unexamined loads from 2026-11-01 in PS_CONSIGNMENT_FEATURES: CONSIGNMENT_ID, ARRIVED_ON, PORT_ID, IMPORTER_ORG_ID (from PS_CONSIGNMENTS), COMMODITY, WAS_SCANNED, WEIGHT_GAP_PCT, RISK_SCORE (the probability of TRUE from AIHOL.ML.PS_RISK_MODEL, 3 decimals) and OFFICER_DECISION as an empty VARCHAR column. Then show the 20 highest scores.
```
Expect: 15,243 loads scored. The top 20 sit at about 0.84 or above
Check: ps_fo1_scored

### See who is at the top
```prompt
Using AIHOL.ML.PS_CONSIGNMENT_RISK, take the 50 loads with the highest RISK_SCORE and show how many belong to importers listed in AIHOL.PUBLIC_SECTOR.PS_NETWORK_KEY, then show the average score for importers in that key against everyone else.
```
Expect: all 50 of the top 50 come from the planted importers (lowest score in the top 50 is 0.843), which average about 0.78 across 141 loads, against about 0.03 for the other 15,102 loads

### Read the examination records
```prompt
Create AIHOL.ANALYTICS.PS_EXAMINATION_FIELDS with one row per PDF on stage @AIHOL.PUBLIC_SECTOR.PS_EXAMINATION_RECORDS (use DIRECTORY): FILE_NAME and FIELDS from AI_EXTRACT with TO_FILE, pulling the consignment reference, the declared weight in kg as a number, the weight found at examination in kg as a number and the examination outcome. Then compare the found weight to EXAMINED_WEIGHT_KG in PS_CONSIGNMENTS using AIHOL.PUBLIC_SECTOR.PS_EXAMINATION_KEY.
```
Expect: 100 records read, and all 100 found weights match the examination data
Check: ps_fo1_records

**Important:** a high score is a reason to look, not a finding. Record why an officer examines or releases a load in `OFFICER_DECISION`, so the model can be reviewed for bias and drift.
