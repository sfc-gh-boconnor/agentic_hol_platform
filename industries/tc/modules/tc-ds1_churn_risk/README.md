# TC-DS1: Find the customers about to leave

| | |
|---|---|
| **Persona** | Data Scientist |
| **Time** | ~35 min |
| **Prerequisites** | TC-C0 |

## Business question
> Which subscribers are about to leave, and what gives them away, so the retention team can call them first?

## What you'll build
- Table `ML.TC_SUBSCRIBER_FEATURES`: each subscriber's plan, usage, dropped calls, price rise and tickets up to 1 November 2026, and whether they then gave notice
- Classification model `ML.TC_CHURN_MODEL`, trained in SQL
- Table `ML.TC_CHURN_SCORES`: a churn probability for every subscriber

## Steps
### Build the features
```prompt
Create the table AIHOL.ML.TC_SUBSCRIBER_FEATURES with one row per SUBSCRIBER_ID from AIHOL.TELCO.TC_SUBSCRIBERS: PRODUCT, PLAN_ID, MONTHLY_FEE_GBP, TENURE_DAYS (JOINED_ON to 1 November 2026), MONTHS_TO_CONTRACT_END (1 November 2026 to CONTRACT_END), PRICE_RISE_GBP, MARKETING_CONSENT and CHURNED. Add from TC_USAGE_MONTHLY the monthly averages AVG_DROPPED_CALLS, AVG_DATA_GB (MOBILE_DATA_GB) and AVG_CALL_MINUTES, and from TC_SUPPORT_TICKETS TICKETS_BEFORE (tickets opened before 1 November 2026, 0 if none). Don't ask which source to use.
```
Expect: 20,000 subscribers, 2,306 of them churned (about 1 in 9)
Check: tc_ds1_features

### Train the model
```prompt
Train a Snowflake ML classification model AIHOL.ML.TC_CHURN_MODEL on AIHOL.ML.TC_SUBSCRIBER_FEATURES with target CHURNED, using PRODUCT, PLAN_ID, MONTHLY_FEE_GBP, TENURE_DAYS, MONTHS_TO_CONTRACT_END, PRICE_RISE_GBP, AVG_DROPPED_CALLS, AVG_DATA_GB, AVG_CALL_MINUTES and TICKETS_BEFORE. Then show its global evaluation metrics and feature importance.
```
Expect: the model trained with an AUC around 0.72; dropped calls and the price rise are in the top features, but neither tells the whole story on its own
**Tip:** the pattern is a mix of two features, so no single importance shows it. The next step finds it.

### Score every subscriber and find the mix
```prompt
Create AIHOL.ML.TC_CHURN_SCORES with SUBSCRIBER_ID, PRODUCT, PRICE_RISE_GBP, AVG_DROPPED_CALLS, MARKETING_CONSENT and CHURN_PROBABILITY (the probability of TRUE) from AIHOL.ML.TC_CHURN_MODEL for every subscriber in TC_SUBSCRIBER_FEATURES. Then compare the average CHURN_PROBABILITY for subscribers with and without poor coverage (AVG_DROPPED_CALLS of 4 or more) and with and without a price rise (PRICE_RISE_GBP above 0), and show the 20 most likely to leave who gave marketing consent.
```
Expect: a score for every subscriber. Poor coverage plus a price rise scores 0.46, against 0.13 for poor coverage alone, 0.12 for a price rise alone and 0.06 for neither
Check: tc_ds1_scored
**Important:** only contact subscribers with MARKETING_CONSENT = TRUE. TC-GOV1 shows how to enforce that.
