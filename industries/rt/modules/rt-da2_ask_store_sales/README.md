# RT-DA2: Give the business one definition of sales

| | |
|---|---|
| **Persona** | Data Analyst |
| **Time** | ~30 min |
| **Prerequisites** | RT-C0 |

## Business question
> Can a store manager ask "how did my region do last month?" in plain English and get the same number finance reports?

## What you'll build
- Semantic view `ANALYTICS.RT_SALES_SV`: sales, baskets and members by store, region, channel, category and month
- Answers in plain English from Cortex Analyst, on that one definition

## Steps
### Define sales once
```prompt
Create the semantic view AIHOL.ANALYTICS.RT_SALES_SV over AIHOL.RETAIL_SHOP: logical tables orders (RT_ORDERS, key ORDER_ID), stores (RT_STORES, key STORE_ID), products (RT_PRODUCTS, key PRODUCT_ID) and members (RT_CUSTOMERS, key CUSTOMER_ID), with orders joined to stores on STORE_ID, to products on LEAD_PRODUCT_ID and to members on CUSTOMER_ID. Dimensions: region, store_name, format, channel, category, loyalty_tier, order_month (month of ORDERED_AT). Metrics: sales (sum of BASKET_VALUE), baskets (count of orders), average_basket (sales divided by baskets), active_members (distinct CUSTOMER_ID). Add synonyms such as revenue for sales. Don't ask which source to use.
```
Expect: the semantic view created, with 4 tables, 7 dimensions and 4 metrics
Check: rt_da2_semantic_view

### Ask it a question
```prompt
Using the semantic view AIHOL.ANALYTICS.RT_SALES_SV, what were sales and average basket by region in November 2026, highest first?
```
Expect: one row per region; online baskets show no store region
Check: rt_da2_semantic_query

### Prove it matches the raw data
```prompt
Check that RT_SALES_SV's November 2026 sales total equals SUM(BASKET_VALUE) from AIHOL.RETAIL_SHOP.RT_ORDERS for that month, and show both numbers.
```
Expect: the two totals are identical
**Tip:** this is why a semantic view matters: Analyst, agents and dashboards all use this definition, so nobody's numbers drift.
