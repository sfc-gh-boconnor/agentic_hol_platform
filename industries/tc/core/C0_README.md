# TC-C0: Tour the telco data estate

| | |
|---|---|
| **Persona** | Everyone |
| **Time** | ~10 min |
| **Prerequisites** | None. The telco data is generated in this account at install (`AIHOL.TELCO`) |

## Business question
> What does a mobile and broadband operator know about its network and its customers, and where does it live?

## What you'll build
- A one-page picture of Brightwave Telecom's data: cell sites, hourly network KPIs, outages, subscribers, bills, tickets and call transcripts
- Subscribers, revenue and churn by product, and outages by region

## Steps
### Open Cortex Code
Where: the **CoCo** tab, **New session**
1. At the top left of Snowsight, switch the toggle from **Home** to **CoCo**.
2. Press **New session**.
3. Paste each prompt in this module into the **How can I help?** box, and **Allow** the queries.
Expect: the Cortex Code screen with a **How can I help?** box

### See what the operator holds
```prompt
Describe the telco data in AIHOL.TELCO: TC_CELL_SITES, TC_NETWORK_KPIS, TC_OUTAGES, TC_PLANS, TC_SUBSCRIBERS, TC_USAGE_MONTHLY, TC_BILLS, TC_SUPPORT_TICKETS and TC_CALL_TRANSCRIPTS, plus the bill PDFs on stage @AIHOL.TELCO.TC_BILL_PDFS. Give row counts, the key columns and how the tables join (SITE_ID, SUBSCRIBER_ID, PLAN_ID, TICKET_ID). Don't ask which database to use.
```
Expect: 400 cell sites, 288,000 hourly KPI rows, 36 outages, 8 plans, 20,000 subscribers, 100,000 usage and 100,000 bill rows, 12,857 tickets, 400 transcripts and 100 bill PDFs
**Tip:** Brightwave Telecom is an invented operator and every subscriber is synthetic. Emails use reserved example domains and phone numbers are reserved for drama, so none belongs to a real person.

### See where customers are leaving
```prompt
Using AIHOL.TELCO.TC_SUBSCRIBERS, show subscribers, monthly revenue in pounds (MONTHLY_FEE_GBP plus PRICE_RISE_GBP), the number who gave notice in November 2026 (CHURNED) and the churn rate, by PRODUCT. Then, from TC_OUTAGES joined to TC_CELL_SITES on SITE_ID, show outages and customers affected by REGION. Sort each by the largest first.
```
Expect: Mobile is the biggest base (12,053 subscribers, 12.1% churn); London and the South East had the most outages (7 each)
