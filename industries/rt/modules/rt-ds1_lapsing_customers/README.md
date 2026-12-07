# RT-DS1: Find the shoppers about to stop

| | |
|---|---|
| **Persona** | Data Scientist |
| **Time** | ~35 min |
| **Prerequisites** | RT-C0 |

## Business question
> Which loyalty members are about to stop shopping, and what gives them away, so marketing can win them back before they go?

## What you'll build
- Table `ML.RT_MEMBER_FEATURES`: each member's shopping habits up to a cut-off date, and whether they then lapsed
- Classification model `ML.RT_LAPSE_MODEL`, trained in SQL
- Table `ML.RT_LAPSE_SCORES`: a lapse probability for every member

## Steps
### Build the features
```prompt
Create the table AIHOL.ML.RT_MEMBER_FEATURES from AIHOL.RETAIL_SHOP.RT_ORDERS and RT_CUSTOMERS. Use 2 August 2026 as the cut-off: per CUSTOMER_ID, count baskets, total spend, average basket, the share bought online and the share on promotion before the cut-off, and LAPSED = TRUE when the member has no basket on or after the cut-off. Add LOYALTY_TIER, PREFERRED_CHANNEL, MARKETING_CONSENT and TENURE_DAYS (JOINED_ON to the cut-off). Keep members with at least one basket before the cut-off.
```
Expect: 20,000 members, about 1 in 6 lapsed (around 3,400)
Check: rt_ds1_features

### Train the model
```prompt
Train a Snowflake ML classification model AIHOL.ML.RT_LAPSE_MODEL on AIHOL.ML.RT_MEMBER_FEATURES with target LAPSED, using BASKETS_BEFORE, SPEND_BEFORE, AVG_BASKET, ONLINE_SHARE, PROMO_SHARE, LOYALTY_TIER, PREFERRED_CHANNEL and TENURE_DAYS. Then show its evaluation metrics and feature importance.
```
Expect: the model trained with an AUC around 0.78. Tenure and average basket rank highest on their own, but the scores show the real story: Bronze members who shop only online lapse about 3 times as often as everyone else (about 0.42 against 0.14)
**Tip:** the pattern is built into the generated data, as a mix of two features (tier and channel), so no single feature importance shows it. Ask Cortex Code to compare average scores by LOYALTY_TIER and PREFERRED_CHANNEL to find it.

### Score every member
```prompt
Create AIHOL.ML.RT_LAPSE_SCORES with CUSTOMER_ID, LOYALTY_TIER, PREFERRED_CHANNEL, MARKETING_CONSENT and LAPSE_PROBABILITY (the probability of TRUE) from AIHOL.ML.RT_LAPSE_MODEL for every member in RT_MEMBER_FEATURES. Then show the 20 members most likely to lapse who gave marketing consent.
```
Expect: a score for every member, and a win-back list of consenting members only
Check: rt_ds1_scored
**Important:** only contact members with MARKETING_CONSENT = TRUE. The governance module shows how to enforce that.
