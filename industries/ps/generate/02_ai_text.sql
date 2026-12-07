-- UK Public Sector pack: 400 officer intelligence notes written by AI at install, each from facts in the tables,
-- so the text matches the data (agency, topic, the vehicle, handset, company or consignment it is about).
-- Neutral and factual; no person is named. GENERATED_TOPIC and NETWORK are kept as the answer key.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.PUBLIC_SECTOR;
SET SEED = 20261210;

CREATE OR REPLACE TABLE PS_NOTE_FACTS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 400))),
kv AS (SELECT v.REGISTRATION FROM PS_NETWORK_KEY k JOIN PS_VEHICLES v ON v.VEHICLE_ID = k.ENTITY_ID
        JOIN PS_ENTITY_LINKS l ON l.TO_ID = v.VEHICLE_ID AND l.FROM_TYPE = 'Organisation' WHERE k.NETWORK = 'KESTREL'),
kph AS (SELECT ENTITY_ID AS PHONE_ID, ROW_NUMBER() OVER (ORDER BY ENTITY_ID) - 1 AS I FROM PS_NETWORK_KEY WHERE NETWORK = 'KESTREL' AND ENTITY_TYPE = 'Phone'),
kunit AS (SELECT a.ADDRESS_LABEL FROM PS_NETWORK_KEY k JOIN PS_ADDRESSES a ON a.ADDRESS_ID = k.ENTITY_ID WHERE k.NETWORK = 'KESTREL' AND a.ADDRESS_TYPE = 'Business unit'),
khome AS (SELECT a.ADDRESS_LABEL FROM PS_NETWORK_KEY k JOIN PS_ADDRESSES a ON a.ADDRESS_ID = k.ENTITY_ID WHERE k.NETWORK = 'KESTREL' AND a.ADDRESS_TYPE = 'Residential'),
kmsb AS (SELECT o.ORG_NAME FROM PS_NETWORK_KEY k JOIN PS_ORGANISATIONS o ON o.ORG_ID = k.ENTITY_ID WHERE k.NETWORK = 'KESTREL' AND o.ORG_TYPE = 'Money service business'),
aload AS (SELECT c.CONSIGNMENT_ID, o.ORG_NAME, p.PORT_NAME, ROW_NUMBER() OVER (ORDER BY c.CONSIGNMENT_ID) - 1 AS I
            FROM PS_CONSIGNMENTS c JOIN PS_NETWORK_KEY k ON k.ENTITY_ID = c.IMPORTER_ORG_ID AND k.NETWORK = 'AMBER'
            JOIN PS_ORGANISATIONS o ON o.ORG_ID = c.IMPORTER_ORG_ID JOIN PS_PORTS p USING (PORT_ID)
           WHERE c.WAS_SCANNED AND c.PORT_ID IN ('PT03', 'PT06')),
aout AS (SELECT o.ORG_NAME, ROW_NUMBER() OVER (ORDER BY o.ORG_ID) - 1 AS I FROM PS_NETWORK_KEY k JOIN PS_ORGANISATIONS o ON o.ORG_ID = k.ENTITY_ID
          WHERE k.NETWORK = 'AMBER' AND o.ORG_TYPE = 'Retailer'),
asucc AS (SELECT MAX(IFF(DISSOLVED_ON IS NOT NULL, ORG_NAME, NULL)) AS OLD_NAME, MAX(IFF(INCORPORATED_ON = '2026-05-20', ORG_NAME, NULL)) AS NEW_NAME FROM PS_ORGANISATIONS),
bgcons AS (SELECT c.CONSIGNMENT_ID, p.PORT_NAME, c.COMMODITY, ROW_NUMBER() OVER (ORDER BY HASH(20261210, c.CONSIGNMENT_ID)) - 1 AS I
             FROM PS_CONSIGNMENTS c JOIN PS_PORTS p USING (PORT_ID)
            WHERE c.WAS_EXAMINED AND NOT c.FOUND_NON_COMPLIANT AND c.IMPORTER_ORG_ID NOT IN (SELECT ENTITY_ID FROM PS_NETWORK_KEY)),
bgshop AS (SELECT ORG_NAME, ROW_NUMBER() OVER (ORDER BY ORG_ID) - 1 AS I FROM PS_ORGANISATIONS
            WHERE ORG_TYPE = 'Retailer' AND ORG_ID NOT IN (SELECT ENTITY_ID FROM PS_NETWORK_KEY)),
bgveh AS (SELECT REGISTRATION, ROW_NUMBER() OVER (ORDER BY VEHICLE_ID) - 1 AS I FROM PS_VEHICLES
           WHERE VEHICLE_ID NOT IN (SELECT ENTITY_ID FROM PS_NETWORK_KEY)),
-- notes 1-60 KESTREL, 61-120 AMBER, 121-400 routine
plan AS (
    SELECT N,
           CASE WHEN N <= 20 THEN 'Vehicle sighting' WHEN N <= 32 THEN 'Shared handset' WHEN N <= 44 THEN 'Address of interest'
                WHEN N <= 52 THEN 'Money movement' WHEN N <= 60 THEN 'Travel applications'
                WHEN N <= 85 THEN 'Under-declared load' WHEN N <= 105 THEN 'Illicit tobacco at retail' WHEN N <= 120 THEN 'Successor company'
                ELSE ARRAY_CONSTRUCT('Routine examination, no concerns', 'Retail inspection, compliant',
                                     'Vehicle stop, no further action', 'Documentation query')[MOD(N, 4)]::VARCHAR END AS TOPIC,
           CASE WHEN N <= 60 THEN 'KESTREL' WHEN N <= 120 THEN 'AMBER' END AS NETWORK
      FROM g
)
SELECT 'IN' || LPAD(pl.N, 5, '0') AS NOTE_ID,
       pl.TOPIC, pl.NETWORK,
       CASE pl.TOPIC WHEN 'Vehicle sighting' THEN 'Police' WHEN 'Shared handset' THEN 'Police' WHEN 'Address of interest' THEN 'Border Force'
                     WHEN 'Money movement' THEN 'HMRC' WHEN 'Travel applications' THEN 'Border Force' WHEN 'Under-declared load' THEN 'Border Force'
                     WHEN 'Illicit tobacco at retail' THEN 'Trading Standards' WHEN 'Successor company' THEN 'HMRC'
                     WHEN 'Routine examination, no concerns' THEN 'Border Force' WHEN 'Retail inspection, compliant' THEN 'Trading Standards'
                     WHEN 'Vehicle stop, no further action' THEN 'Police' ELSE 'HMRC' END AS AGENCY,
       DATEADD(day, UNIFORM(0, 170, HASH($SEED, pl.N, 'date')), '2026-06-01'::DATE) AS NOTE_DATE,
       CASE pl.TOPIC
            WHEN 'Vehicle sighting' THEN 'white panel van ' || (SELECT REGISTRATION FROM kv)
            WHEN 'Shared handset' THEN 'pay-as-you-go handset ' || kph.PHONE_ID
            WHEN 'Address of interest' THEN 'the business unit at ' || (SELECT ADDRESS_LABEL FROM kunit)
            WHEN 'Money movement' THEN (SELECT ORG_NAME FROM kmsb) || ' (a money service business)'
            WHEN 'Travel applications' THEN 'the residential address ' || (SELECT ADDRESS_LABEL FROM khome)
            WHEN 'Under-declared load' THEN 'consignment ' || aload.CONSIGNMENT_ID || ' imported by ' || aload.ORG_NAME
            WHEN 'Illicit tobacco at retail' THEN 'the shop trading as ' || aout.ORG_NAME
            WHEN 'Successor company' THEN asucc.OLD_NAME || ' and ' || asucc.NEW_NAME
            WHEN 'Routine examination, no concerns' THEN 'consignment ' || bgcons.CONSIGNMENT_ID || ' (' || LOWER(bgcons.COMMODITY) || ')'
            WHEN 'Retail inspection, compliant' THEN 'the shop trading as ' || bgshop.ORG_NAME
            WHEN 'Vehicle stop, no further action' THEN 'vehicle ' || bgveh.REGISTRATION
            ELSE 'consignment ' || bgcons.CONSIGNMENT_ID || ' (' || LOWER(bgcons.COMMODITY) || ')' END AS ENTITY_REF,
       CASE pl.TOPIC
            WHEN 'Vehicle sighting' THEN ARRAY_CONSTRUCT('the Saltings Point coastal car park', 'a lay-by on the coast road near Ferry Row',
                                                         'the slipway at Wharf End', 'a fuel station on the coast road')[UNIFORM(0, 3, HASH($SEED, pl.N, 'loc'))]::VARCHAR
                 || ', seen ' || ARRAY_CONSTRUCT('late at night', 'before dawn', 'in the early hours')[UNIFORM(0, 2, HASH($SEED, pl.N, 'when'))]::VARCHAR
                 || ARRAY_CONSTRUCT(', towing a covered trailer', ', loaded with fuel cans', ', with three occupants', '')[UNIFORM(0, 3, HASH($SEED, pl.N, 'what'))]::VARCHAR
            WHEN 'Shared handset' THEN 'the same handset is attributed to several unconnected people across different records'
            WHEN 'Address of interest' THEN 'frequent deliveries of ' || ARRAY_CONSTRUCT('outboard engines', 'inflatable boats', 'marine fuel containers', 'life jackets in bulk')[UNIFORM(0, 3, HASH($SEED, pl.N, 'goods'))]::VARCHAR
                 || ' to a unit registered to several companies'
            WHEN 'Money movement' THEN 'frequent cash deposits just under reporting thresholds, sent on to accounts abroad'
            WHEN 'Travel applications' THEN 'the same address and contact handset given as the UK stay address on several unrelated travel applications'
            WHEN 'Under-declared load' THEN 'scanned weight well above the declared weight at ' || aload.PORT_NAME || ', with a very low declared value per kilo'
            WHEN 'Illicit tobacco at retail' THEN 'cigarettes and hand-rolling tobacco without UK duty markings found on sale or under the counter'
            WHEN 'Successor company' THEN 'the first company was dissolved on 2 May 2026 and the second incorporated on 20 May 2026, with the same director, registered address and contact handset'
            WHEN 'Routine examination, no concerns' THEN 'examined at ' || bgcons.PORT_NAME || '; paperwork and contents matched the declaration'
            WHEN 'Retail inspection, compliant' THEN 'a routine inspection found stock correctly labelled and age-of-sale controls in place'
            WHEN 'Vehicle stop, no further action' THEN 'a routine roadside stop; documents in order and no further action'
            ELSE 'a query on missing commodity codes, resolved when the agent supplied corrected paperwork' END AS DETAIL
  FROM plan pl
  LEFT JOIN kph ON kph.I = MOD(pl.N, 3)
  LEFT JOIN aload ON aload.I = pl.N - 61
  LEFT JOIN aout ON aout.I = MOD(pl.N, 6)
  CROSS JOIN asucc
  LEFT JOIN bgcons ON bgcons.I = pl.N
  LEFT JOIN bgshop ON bgshop.I = MOD(pl.N, 80)
  LEFT JOIN bgveh ON bgveh.I = pl.N;

CALL AIHOL.LAB.GEN_AI_TEXT(
    'AIHOL.PUBLIC_SECTOR.PS_NOTE_FACTS', 'NOTE_ID',
    $$'Write one short intelligence note, 2 to 4 sentences, in UK English, as recorded by a ' || AGENCY
      || ' officer on ' || TO_CHAR(NOTE_DATE, 'DD Mon YYYY') || '. It concerns ' || ENTITY_REF || ' (refer to it exactly as written). '
      || 'What was observed: ' || DETAIL || '. Write in a neutral, factual, professional tone; use phrases such as assessed as or '
      || 'may indicate for any judgement, and end with a suggested next step for an officer to decide on. Do not name or describe any '
      || 'individual person, and do not include phone numbers, email addresses or any other identifiers. Reply with the note text only.'$$,
    'AIHOL.PUBLIC_SECTOR.PS_NOTE_TEXT', 'claude-sonnet-4-5');

CREATE OR REPLACE TABLE PS_INTEL_NOTES AS
SELECT f.NOTE_ID, f.AGENCY, f.NOTE_DATE, t.TEXT AS NOTE_TEXT, f.TOPIC AS GENERATED_TOPIC, f.NETWORK
  FROM PS_NOTE_FACTS f JOIN PS_NOTE_TEXT t USING (NOTE_ID);
COMMENT ON COLUMN PS_INTEL_NOTES.GENERATED_TOPIC IS 'The topic the note was written about: answer key (attendees find it with AI SQL or search)';
COMMENT ON COLUMN PS_INTEL_NOTES.NETWORK IS 'Answer key: the planted network the note is about (KESTREL, AMBER or NULL for routine notes)';
DROP TABLE IF EXISTS PS_NOTE_FACTS;
DROP TABLE IF EXISTS PS_NOTE_TEXT;
