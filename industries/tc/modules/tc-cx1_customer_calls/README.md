# TC-CX1: Hear every customer call

| | |
|---|---|
| **Persona** | Customer Experience |
| **Time** | ~30 min |
| **Prerequisites** | TC-C0 |

## Business question
> Why are customers calling, who is thinking of leaving, and who is vulnerable and needs extra care?

## What you'll build
- Table `ANALYTICS.TC_CALL_INSIGHTS`: sentiment, reason, intent to leave and vulnerability for every call and chat, written by AI SQL
- Table `ANALYTICS.TC_BILL_FIELDS`: the account, total and price change read from 100 bill PDFs

## Steps
### Score every call once
```prompt
Create the table AIHOL.ANALYTICS.TC_CALL_INSIGHTS from all 400 transcripts in AIHOL.TELCO.TC_CALL_TRANSCRIPTS, with CALL_ID, SUBSCRIBER_ID, CHANNEL, TRANSCRIPT, SENTIMENT from AI_SENTIMENT (the overall label), REASON from AI_CLASSIFY with these labels: network coverage, price rise, billing query, broadband speed, device fault, roaming charges, plan change; THINKING_OF_LEAVING from AI_FILTER (does the customer say they are thinking of leaving?) and VULNERABLE from AI_FILTER (does the customer mention a vulnerable circumstance such as bereavement, illness, disability, caring responsibilities or money worries?). Don't ask which source to use.
```
Expect: 400 rows, each with a sentiment, one of 7 reasons and two flags; 61 calls flagged vulnerable
Check: tc_cx1_insights
**Tip:** score once into a table, then query it as often as you like. Running AI functions again on the same text spends credits again.

### Check AI against the answer key
```prompt
In AIHOL.ANALYTICS.TC_CALL_INSIGHTS, compare REASON, THINKING_OF_LEAVING and VULNERABLE with GENERATED_REASON, GENERATED_LEAVING and GENERATED_VULNERABLE in AIHOL.TELCO.TC_CALL_TRANSCRIPTS (joined on CALL_ID). Show the share that match for each, and how many vulnerable calls AI found against the key.
```
Expect: reason 87.5%, leaving 98.0% and vulnerable 99.3% match; 61 vulnerable found against 58 in the key
**Tip:** this pack's transcripts were written by AI from known facts, so you can measure accuracy. With your own calls you'd label a few hundred by hand.

### Find out why customers want to leave
```prompt
From AIHOL.ANALYTICS.TC_CALL_INSIGHTS, show calls, calls thinking of leaving and negative calls by REASON, with one sentence from AI_AGG over the transcripts of customers thinking of leaving that says why they want to go. Sort by calls thinking of leaving, highest first.
```
Expect: network coverage and price rise lead (20 customers thinking of leaving each), each with a plain-English reason
**Important:** a vulnerable customer thinking of leaving needs a careful call, not a sales offer. Share that list with the care team, not marketing.

### Check the disputed bills
```prompt
Create the table AIHOL.ANALYTICS.TC_BILL_FIELDS with one row per PDF on stage @AIHOL.TELCO.TC_BILL_PDFS (use DIRECTORY): FILE_NAME (the relative path) and FIELDS from AI_EXTRACT with TO_FILE, pulling the account number, the total due in pounds as a number and the annual price change in pounds as a number (0 if none). Then join to AIHOL.TELCO.TC_BILL_KEY on FILE_NAME and TC_BILLS on BILL_ID, and show how many extracted totals match TOTAL_GBP and price changes match PRICE_RISE_GBP.
```
Expect: 100 bills read; all 100 totals and price changes match billing
Check: tc_cx1_bills
