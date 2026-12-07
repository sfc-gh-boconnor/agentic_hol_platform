# RT-AI1: Build a store assistant that reads receipts

| | |
|---|---|
| **Persona** | AI Builder |
| **Time** | ~40 min |
| **Prerequisites** | RT-DA2 (the semantic view `ANALYTICS.RT_SALES_SV`), or Fast-forward `rt_sales_sv` |

## Business question
> Can a store manager ask about sales, or check a disputed receipt, without waiting for the data team?

## What you'll build
- Table `ANALYTICS.RT_RECEIPT_FIELDS`: store, total and receipt number read from 120 receipt images with AI_EXTRACT
- Function `AGENTS.RT_BASKET_LOOKUP`: one basket with what its receipt says
- Agent `AGENTS.RT_STORE_ASSISTANT`: sales questions through `RT_SALES_SV`, single baskets through the lookup

## Steps
### Start from the sales semantic view
If you did RT-DA2, skip this step.
1. At the top of this page, press **Fast-forward**.
2. Choose **Retail sales semantic view**, then **Run**.
**Tip:** Fast-forward builds RT-DA2's semantic view in your own database, so you can start here.
Expect: **Completed with Fast-forward** on this page

### Read the receipt images
```prompt
Create the table AIHOL.ANALYTICS.RT_RECEIPT_FIELDS with one row per image on stage @AIHOL.RETAIL_SHOP.RT_RECEIPTS (use DIRECTORY): FILE_NAME (the relative path) and FIELDS from AI_EXTRACT with TO_FILE, pulling the store name, the basket total in pounds as a number, and the receipt number. Then join to AIHOL.RETAIL_SHOP.RT_RECEIPT_KEY on FILE_NAME and RT_ORDERS on ORDER_ID, and show how many extracted totals match BASKET_VALUE.
```
Expect: 120 receipts read; almost every total matches its basket
Check: rt_ai1_receipts

### Give the agent a basket lookup
```prompt
Create the function AIHOL.AGENTS.RT_BASKET_LOOKUP(BASKET_ID VARCHAR) returning VARIANT (name the argument BASKET_ID, so it doesn't clash with the ORDER_ID column): one basket from AIHOL.RETAIL_SHOP.RT_ORDERS with its store name, value, item count, lead product name, and the total from AIHOL.ANALYTICS.RT_RECEIPT_FIELDS (via RT_RECEIPT_KEY), or an error object when there's no such basket. Test it on one basket that has a receipt.
```
Expect: a JSON object for the basket, including the receipt total read by AI

### Build the store assistant
```prompt
Create the Cortex Agent AIHOL.AGENTS.RT_STORE_ASSISTANT with two tools: StoreSales, a Cortex Analyst tool on the semantic view AIHOL.ANALYTICS.RT_SALES_SV, and BasketLookup, the function AIHOL.AGENTS.RT_BASKET_LOOKUP (input basket_id), both on warehouse AIHOL_WH. Instructions: answer briefly in pounds, use StoreSales for sales questions and BasketLookup when given a basket ID starting OR.
```
Expect: the agent created
Check: rt_ai1_agent

### Ask it
Where: **AI & ML** > **Agents** > **RT_STORE_ASSISTANT** > **Preview**
1. Ask: "Which region had the highest average basket in November 2026?"
2. Ask about one basket ID from `RT_RECEIPT_KEY`: "Does the receipt for this basket match what we charged?"
Expect: a region with its average basket, then the basket with both totals
**Important:** the agent answers from the semantic view's definitions, so its sales numbers match RT-DA2.
