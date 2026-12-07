# RT-DA1: Find what shoppers complain about

| | |
|---|---|
| **Persona** | Data Analyst |
| **Time** | ~30 min |
| **Prerequisites** | RT-C0 |

## Business question
> What are shoppers unhappy about in their reviews, and which products need fixing first?

## What you'll build
- Table `ANALYTICS.RT_REVIEW_INSIGHTS`: sentiment and a topic for every review, written by AI SQL
- A ranked list of the products with the most negative reviews, and the reason in shoppers' own words

## Steps
### Score every review once
```prompt
Create the table AIHOL.ANALYTICS.RT_REVIEW_INSIGHTS from all 600 reviews in AIHOL.RETAIL_SHOP.RT_REVIEWS, with REVIEW_ID, PRODUCT_ID, STARS, REVIEW_TEXT, SENTIMENT from AI_SENTIMENT (the overall label) and TOPIC from AI_CLASSIFY with these labels: quality, value for money, delivery, size or fit, packaging, availability in store, staff help, returns. Don't ask which source to use.
```
**Tip:** score once into a table, then query it as often as you like. Running AI functions again on the same text spends credits again.
Expect: 600 rows, each with a sentiment and one topic
Check: rt_da1_insights

### Check AI against the answer key
```prompt
In AIHOL.ANALYTICS.RT_REVIEW_INSIGHTS, compare TOPIC with GENERATED_TOPIC in AIHOL.RETAIL_SHOP.RT_REVIEWS (the topic each review was written about). Show the share that match overall and by topic.
```
Expect: most topics match; reviews that cover two topics are where AI and the key disagree
**Tip:** this pack's reviews were written by AI from known facts, so you can measure accuracy. With your own data you'd sample and label a few hundred by hand.

### Rank the products to fix
```prompt
From AIHOL.ANALYTICS.RT_REVIEW_INSIGHTS joined to AIHOL.RETAIL_SHOP.RT_PRODUCTS, list the 10 products with the most negative reviews, with category, negative count, the most common topic, and one sentence from AI_AGG summarising what shoppers say is wrong.
```
Expect: 10 products, each with a plain-English reason such as late delivery or poor packaging
