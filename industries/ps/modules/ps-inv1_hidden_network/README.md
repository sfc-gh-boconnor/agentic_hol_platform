# PS-INV1: Find the network behind the van

| | |
|---|---|
| **Persona** | Investigator |
| **Time** | ~35 min |
| **Prerequisites** | PS-C0 |

## Business question
> A white panel van keeps turning up near the coast at night. Who and what is connected to it, across agencies that each hold only a piece?

No single agency sees the whole network. Officer notes, shared handsets, vehicles and addresses together do.

## What you'll build
- Cortex Search service `ANALYTICS.PS_INTEL_SEARCH` over 400 officer notes
- Table `ANALYTICS.PS_NETWORK_ENTITIES`: everything within six hops of the van, ignoring home addresses
- A check of the travel applications and agency cases that touch the network

## Steps
### Search the notes by meaning
```prompt
Create the Cortex Search service AIHOL.ANALYTICS.PS_INTEL_SEARCH on the NOTE_TEXT column of AIHOL.PUBLIC_SECTOR.PS_INTEL_NOTES, with AGENCY as an attribute, returning NOTE_ID, AGENCY, NOTE_DATE and NOTE_TEXT, warehouse AIHOL_WH, target lag 1 day. Then search it for "van seen near the coast at night towing a trailer" and show the top 5 notes.
```
Expect: five police notes about white panel van SYN 0827 at coastal car parks, a lay-by or the Wharf End slipway, seen before dawn or late at night
Check: ps_inv1_search

### Find the handsets and vehicles that connect people
```prompt
From AIHOL.PUBLIC_SECTOR.PS_ENTITY_LINKS, list every handset or vehicle (TO_TYPE Phone or Vehicle) used by three or more different people or companies: TO_TYPE, TO_ID, the number of distinct users and who they are. Most used first.
```
Expect: three handsets each shared by five people, the van in the notes (VH00827) used by four, and a handset shared by five companies. Two more rows follow: a handset shared by three companies and a vehicle shared by three people

**Tip:** the companies sharing a handset belong to a second group, and the vehicle shared by three people is a family van. Sharing alone is not proof. The next step separates what is connected to the van from what is merely shared.

### Follow the links six hops out
```prompt
Create the table AIHOL.ANALYTICS.PS_NETWORK_ENTITIES (ENTITY_TYPE, ENTITY_ID, HOPS) with a recursive query that starts at the vehicle with REGISTRATION 'SYN 0827' in AIHOL.PUBLIC_SECTOR.PS_VEHICLES and follows PS_ENTITY_LINKS in both directions up to 6 hops, ignoring links of type 'Lives at' (households are not networks). Keep the lowest hop count per entity. Then count entities by type.
```
Expect: 1 address, 4 companies, 12 people, 15 handsets and 7 vehicles
Check: ps_inv1_network

### See what the other agencies hold
```prompt
Join AIHOL.PUBLIC_SECTOR.PS_CASES to AIHOL.ANALYTICS.PS_NETWORK_ENTITIES on SUBJECT_ID = ENTITY_ID. Show each agency with its number of cases and the case types.
```
Expect: Border Force with 4 cases (freight examination, passenger referral), HMRC 2 (including a money service business visit), Trading Standards 2 and Police 2 (vehicle stop)

### Check the travel applications
```prompt
Using AIHOL.PUBLIC_SECTOR.PS_TRAVEL_APPLICATIONS joined to PS_ADDRESSES on UK_STAY_ADDRESS_ID, find applications whose UK_CONTACT_PHONE_ID is a handset used by three or more people in PS_ENTITY_LINKS and that belongs to the network in AIHOL.ANALYTICS.PS_NETWORK_ENTITIES. Show the handset, the stay address, applications, distinct travellers and the decisions.
```
Expect: one handset and one address on 40 applications from 40 different travellers, every one Granted

**Important:** this is a lead for an officer, assessed from links and notes. It is not evidence that anyone has committed an offence. Agencies would share what they hold only under their own legal gateway, which PS-GOV1 models.
