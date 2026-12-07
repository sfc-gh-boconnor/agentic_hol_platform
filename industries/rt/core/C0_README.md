# RT-C0: Tour the retail data estate

| | |
|---|---|
| **Persona** | Everyone |
| **Time** | ~10 min |
| **Prerequisites** | None. The retail data is generated in this account at install (`AIHOL.RETAIL_SHOP`) |

## Business question
> What does a retailer know about its shoppers, stores and products, and where does it live?

## What you'll build
- A one-page picture of the retail data: shoppers, stores, products, baskets and reviews
- Sales by region and channel for the last 90 days

## Steps
### Open Cortex Code
Where: the **CoCo** tab, **New session**
1. At the top left of Snowsight, switch the toggle from **Home** to **CoCo**.
2. Press **New session**.
3. Paste each prompt in this module into the **How can I help?** box, and **Allow** the queries.
Expect: the Cortex Code screen with a **How can I help?** box

### See what the retailer holds
```prompt
Describe the retail data in AIHOL.RETAIL_SHOP: RT_STORES, RT_PRODUCTS, RT_CUSTOMERS, RT_ORDERS and RT_REVIEWS, plus the receipt images on stage @AIHOL.RETAIL_SHOP.RT_RECEIPTS. Give row counts, the key columns and how the tables join. Don't ask which database to use.
```
Expect: 60 stores, 800 products, 20,000 loyalty members, 400,000 baskets, 600 reviews and 120 receipt images
**Tip:** every shopper is synthetic, generated at install. The emails use reserved example domains and the phone numbers are reserved for drama, so none belongs to a real person.

### See where the money is
```prompt
Using AIHOL.RETAIL_SHOP.RT_ORDERS joined to RT_STORES, show baskets and sales in pounds for the last 90 days up to 30 November 2026, by store region and channel (online baskets have no store, so label their region Online). Sort by sales, highest first.
```
Expect: one row per region and channel, with Online among the largest
