-- UK Public Sector pack: border, revenue and local resilience data, generated in the account (no data files).
-- EVERYTHING HERE IS SYNTHETIC: people come from AIHOL.LAB.GEN_PEOPLE, and every organisation, port, vehicle,
-- handset, address, case, consignment and flood area is invented. Agency names are role labels only.
-- Deterministic: every value comes from HASH(seed, row, column), so every install is identical.
-- Planted signals (the answer keys are in PS_NETWORK_KEY and the comments below):
--   * a tobacco importer network under-declares weight at two ports (PS-DA1, PS-FO1, PS-GOV1)
--   * a logistics network shares handsets, vans and one storage unit (PS-INV1)
--   * two councils have vulnerable, undefended flood areas with no community flood plan (PS-DG1)
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
CREATE SCHEMA IF NOT EXISTS AIHOL.PUBLIC_SECTOR COMMENT = 'UK Public Sector pack (industries/ps): synthetic data generated at install';
USE SCHEMA AIHOL.PUBLIC_SECTOR;

SET SEED = 20261210;

-- 8 invented ports of entry
CREATE OR REPLACE TABLE PS_PORTS AS
SELECT 'PT' || LPAD(N, 2, '0') AS PORT_ID, PORT_NAME, MODE, REGION
  FROM (SELECT COLUMN1 AS N, COLUMN2 AS PORT_NAME, COLUMN3 AS MODE, COLUMN4 AS REGION FROM VALUES
        (1, 'Port of Ashcombe', 'Roll-on roll-off', 'South East'),
        (2, 'Brennick Docks', 'Container', 'East of England'),
        (3, 'Calderford Ferry Terminal', 'Roll-on roll-off', 'North East'),
        (4, 'Dunmere Freeport', 'Container', 'South West'),
        (5, 'Eskholt Air Cargo', 'Air freight', 'Midlands'),
        (6, 'Fallowmouth Harbour', 'Roll-on roll-off', 'Wales'),
        (7, 'Glenarran Container Port', 'Container', 'Scotland'),
        (8, 'Harrowby Air Cargo', 'Air freight', 'North West'));

-- 5,000 synthetic people (names and dates of birth only; contact points are separate entities below)
CALL AIHOL.LAB.GEN_PEOPLE('AIHOL.PUBLIC_SECTOR.PS_PEOPLE', 5000, 20261210, 'en_GB');
CREATE OR REPLACE TABLE PS_PERSONS AS
SELECT PERSON_ID, TO_NUMBER(SUBSTR(PERSON_ID, 2)) AS SEQ, FIRST_NAME, LAST_NAME, DATE_OF_BIRTH
  FROM PS_PEOPLE;
DROP TABLE IF EXISTS PS_PEOPLE;

-- Planted people (sequence numbers, all multiples of 7 so background picks below never land on them)
CREATE OR REPLACE TEMPORARY TABLE PS_PLANT_PEOPLE AS
SELECT VALUE::INTEGER AS SEQ, 'KESTREL' AS NETWORK, INDEX + 1 AS K
  FROM TABLE(FLATTEN(ARRAY_CONSTRUCT(231, 518, 1029, 1386, 1743, 2051, 2464, 2905, 3311, 3675, 4130, 4592)))
UNION ALL
SELECT VALUE::INTEGER, 'AMBER', INDEX + 1
  FROM TABLE(FLATTEN(ARRAY_CONSTRUCT(147, 805, 1911, 2744, 3556, 4403)))
UNION ALL
SELECT VALUE::INTEGER, 'DECOY', INDEX + 1
  FROM TABLE(FLATTEN(ARRAY_CONSTRUCT(1001, 1008, 1015)));

-- 400 invented organisations. Sequence ranges: 1-200 importers, 201-250 hauliers, 251-270 freight forwarders,
-- 271-300 wholesalers, 301-308 the AMBER importers, 309-312 the KESTREL companies, 313-400 retailers
-- (313-318 are the AMBER retail outlets). ORG_ID is a scrambled permutation so the ranges don't show.
CREATE OR REPLACE TABLE PS_ORGANISATIONS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 400)))
SELECT 'ORG' || LPAD(1 + MOD(N * 137 + 101, 400), 4, '0') AS ORG_ID,
       N AS SEQ,
       ARRAY_CONSTRUCT('Northgate', 'Larkfield', 'Copperstone', 'Westmere', 'Harbourline', 'Kingsmoor', 'Silverbay',
                       'Oakhurst', 'Redcliffe', 'Ambleside Vale', 'Thornbury Cross', 'Whitlow', 'Greystone', 'Marrow Lane',
                       'Pennant', 'Bexmoor', 'Hollins', 'Quayside', 'Stannard', 'Yewdale')[MOD(MOD(N * 137 + 101, 400), 20)]::VARCHAR || ' '
       || ARRAY_CONSTRUCT('Trading', 'Logistics', 'Imports', 'Distribution', 'Freight', 'Wholesale', 'Supplies',
                          'Holdings', 'Traders', 'Services')[MOD(FLOOR(MOD(N * 137 + 101, 400) / 20), 10)]::VARCHAR
       || IFF(MOD(N * 137 + 101, 400) >= 200, ' UK Ltd', ' Ltd') AS ORG_NAME,  -- unique, and scrambled like ORG_ID
       CASE WHEN N <= 200 OR N BETWEEN 301 AND 308 THEN 'Importer'
            WHEN N <= 250 THEN 'Haulier'
            WHEN N <= 270 THEN 'Freight forwarder'
            WHEN N <= 300 THEN 'Wholesaler'
            WHEN N = 309 THEN 'Marine supplies'
            WHEN N = 310 THEN 'Vehicle hire'
            WHEN N = 311 THEN 'Money service business'
            WHEN N = 312 THEN 'Freight forwarder'
            ELSE 'Retailer' END AS ORG_TYPE,
       ARRAY_CONSTRUCT('North West', 'North East', 'Yorkshire', 'Midlands', 'London', 'South East', 'South West',
                       'Wales', 'Scotland', 'East of England')[UNIFORM(0, 9, HASH($SEED, N, 'region'))]::VARCHAR AS REGION,
       -- the AMBER importers are young companies; ORG 308 is the successor of 307 (same director, address, handset)
       CASE WHEN N = 308 THEN '2026-05-20'::DATE
            WHEN N BETWEEN 301 AND 307 THEN DATEADD(day, UNIFORM(0, 240, HASH($SEED, N, 'inc')), '2025-04-01'::DATE)
            WHEN N BETWEEN 309 AND 312 THEN DATEADD(day, UNIFORM(0, 300, HASH($SEED, N, 'inc')), '2024-09-01'::DATE)
            ELSE DATEADD(day, -UNIFORM(700, 11000, HASH($SEED, N, 'inc')), '2025-12-01'::DATE) END AS INCORPORATED_ON,
       IFF(N = 307, '2026-05-02'::DATE, NULL) AS DISSOLVED_ON
  FROM g;

-- 2,404 invented addresses: 1-2,000 homes, 2,001-2,400 business units, 2,401-2,404 planted
CREATE OR REPLACE TABLE PS_ADDRESSES AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 2404)))
SELECT 'AD' || LPAD(1 + MOD(N * 1013 + 101, 2404), 5, '0') AS ADDRESS_ID,
       N AS SEQ,
       IFF(N <= 2000 OR N = 2401, UNIFORM(1, 180, HASH($SEED, N, 'no')) || ' ', 'Unit ' || UNIFORM(1, 60, HASH($SEED, N, 'no')) || ', ')
       || ARRAY_CONSTRUCT('Alder', 'Bramble', 'Chestnut', 'Dovecote', 'Elmstead', 'Foxglove', 'Gorse', 'Heron', 'Juniper',
                          'Kestrelwood', 'Linnet', 'Meadowsweet', 'Nettlebed', 'Orchard', 'Plover', 'Rushmere')[UNIFORM(0, 15, HASH($SEED, N, 'st'))]::VARCHAR
       || IFF(N <= 2000 OR N = 2401, ARRAY_CONSTRUCT(' Road', ' Close', ' Way', ' Gardens')[UNIFORM(0, 3, HASH($SEED, N, 'sfx'))]::VARCHAR,
              ARRAY_CONSTRUCT(' Trading Estate', ' Business Park', ' Industrial Estate')[UNIFORM(0, 2, HASH($SEED, N, 'sfx'))]::VARCHAR)
       || ', ' || ARRAY_CONSTRUCT('Kelmsworth', 'Lowmarsh', 'Netherfold', 'Ashcombe', 'Brennick', 'Calderford', 'Dunmere',
                                  'Fallowmouth', 'Harrowby', 'Wexley Green')[UNIFORM(0, 9, HASH($SEED, N, 'town'))]::VARCHAR AS ADDRESS_LABEL,
       IFF(N <= 2000 OR N = 2401, 'Residential', 'Business unit') AS ADDRESS_TYPE
  FROM g;

-- 5,005 handsets (one per person, plus five shared ones used by the planted networks); no numbers are stored
CREATE OR REPLACE TABLE PS_PHONES AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 5005)))
SELECT 'PH' || LPAD(1 + MOD(N * 2731 + 101, 5005), 5, '0') AS PHONE_ID, N AS SEQ,
       IFF(N > 5000, 'Pay as you go', ARRAY_CONSTRUCT('Contract', 'Contract', 'Pay as you go', 'Business')[UNIFORM(0, 3, HASH($SEED, N, 'kind'))]::VARCHAR) AS HANDSET_KIND,
       IFF(N > 5000, DATEADD(day, UNIFORM(0, 120, HASH($SEED, N, 'act')), '2025-10-01'::DATE),
           DATEADD(day, -UNIFORM(30, 2500, HASH($SEED, N, 'act')), '2026-01-01'::DATE)) AS FIRST_SEEN
  FROM g;

-- 1,503 vehicles: 1,500 kept by 30% of people, plus two vans (KESTREL) and one family van (the decoy)
CREATE OR REPLACE TABLE PS_VEHICLES AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 1503)))
SELECT 'VH' || LPAD(1 + MOD(N * 389 + 101, 1503), 5, '0') AS VEHICLE_ID, N AS SEQ,
       'SYN ' || LPAD(1 + MOD(N * 389 + 101, 1503), 4, '0') AS REGISTRATION,
       IFF(N > 1500, 'Panel van', ARRAY_CONSTRUCT('Car', 'Car', 'Car', 'Panel van', 'Rigid lorry', 'Articulated lorry')[UNIFORM(0, 5, HASH($SEED, N, 'type'))]::VARCHAR) AS VEHICLE_TYPE,
       ARRAY_CONSTRUCT('White', 'Silver', 'Grey', 'Blue', 'Black', 'Red')[IFF(N IN (1501, 1502), 0, UNIFORM(0, 5, HASH($SEED, N, 'col')))]::VARCHAR AS COLOUR
  FROM g;

-- Links between entities: who uses which handset, lives where, keeps or drives which vehicle, directs which company
CREATE OR REPLACE TABLE PS_ENTITY_LINKS AS
WITH
pers AS (SELECT PERSON_ID, SEQ FROM PS_PERSONS),
o AS (SELECT ORG_ID, SEQ FROM PS_ORGANISATIONS),
ph AS (SELECT PHONE_ID, SEQ FROM PS_PHONES),
ad AS (SELECT ADDRESS_ID, SEQ FROM PS_ADDRESSES),
vh AS (SELECT VEHICLE_ID, SEQ FROM PS_VEHICLES),
pl AS (SELECT * FROM PS_PLANT_PEOPLE),
raw AS (
    -- everyone uses their own handset
    SELECT 'Person' AS FROM_TYPE, p.PERSON_ID AS FROM_ID, 'Phone' AS TO_TYPE, h.PHONE_ID AS TO_ID, 'Uses handset' AS LINK_TYPE, p.SEQ AS K, 'phone' AS SRC
      FROM pers p JOIN ph h ON h.SEQ = p.SEQ
    UNION ALL
    -- everyone lives somewhere; the decoy household shares one home, three KESTREL people share the planted home
    SELECT 'Person', p.PERSON_ID, 'Address', a.ADDRESS_ID, 'Lives at', p.SEQ, 'home'
      FROM pers p
      LEFT JOIN pl ON pl.SEQ = p.SEQ
      JOIN ad a ON a.SEQ = CASE WHEN pl.NETWORK = 'DECOY' THEN 1717
                                WHEN pl.NETWORK = 'KESTREL' AND pl.K BETWEEN 7 AND 9 THEN 2401
                                ELSE 1 + MOD(ABS(HASH($SEED, p.SEQ, 'home')), 2000) END
    UNION ALL
    -- 30% of people keep a car or lorry of their own
    SELECT 'Person', p.PERSON_ID, 'Vehicle', v.VEHICLE_ID, 'Registered keeper', p.SEQ, 'car'
      FROM pers p JOIN vh v ON v.SEQ = FLOOR((p.SEQ - 1) / 10) * 3 + MOD(p.SEQ - 1, 10) + 1
     WHERE MOD(p.SEQ - 1, 10) < 3 AND v.SEQ <= 1500
    UNION ALL
    -- every company has one or two directors (never a planted person) and a registered business unit
    SELECT 'Person', p.PERSON_ID, 'Organisation', o.ORG_ID, 'Director of', o.SEQ, 'dir1'
      FROM o JOIN pers p ON p.SEQ = 7 * UNIFORM(0, 713, HASH($SEED, o.SEQ, 'dir1')) + 1 + UNIFORM(0, 5, HASH($SEED, o.SEQ, 'dir1b'))
     WHERE o.SEQ NOT BETWEEN 301 AND 312
    UNION ALL
    SELECT 'Person', p.PERSON_ID, 'Organisation', o.ORG_ID, 'Director of', o.SEQ, 'dir2'
      FROM o JOIN pers p ON p.SEQ = 7 * UNIFORM(0, 713, HASH($SEED, o.SEQ, 'dir2')) + 1 + UNIFORM(0, 5, HASH($SEED, o.SEQ, 'dir2b'))
     WHERE o.SEQ NOT BETWEEN 301 AND 312 AND UNIFORM(0, 99, HASH($SEED, o.SEQ, 'two')) < 30
    UNION ALL
    SELECT 'Organisation', o.ORG_ID, 'Address', a.ADDRESS_ID, 'Registered at', o.SEQ, 'reg'
      FROM o JOIN ad a ON a.SEQ = CASE WHEN o.SEQ BETWEEN 309 AND 312 THEN 2402          -- KESTREL: four companies, one unit
                                       WHEN o.SEQ IN (307, 308) THEN 2403                 -- AMBER: the successor keeps the address
                                       WHEN o.SEQ BETWEEN 301 AND 306 THEN 2403 + MOD(o.SEQ, 2)
                                       ELSE 2000 + o.SEQ END
    UNION ALL
    -- retailers buy from a wholesaler or importer; the AMBER outlets buy from AMBER importers
    SELECT 'Organisation', r.ORG_ID, 'Organisation', s.ORG_ID, 'Buys from', r.SEQ, 'buys'
      FROM o r JOIN o s ON s.SEQ = IFF(r.SEQ BETWEEN 313 AND 318, 301 + MOD(r.SEQ, 8), 271 + UNIFORM(0, 29, HASH($SEED, r.SEQ, 'sup')))
     WHERE r.SEQ >= 313
    UNION ALL
    -- KESTREL: twelve people share three pay-as-you-go handsets (each person uses one or two)
    SELECT 'Person', p.PERSON_ID, 'Phone', h.PHONE_ID, 'Uses handset', pl.K, 'k_phone'
      FROM pl JOIN pers p ON p.SEQ = pl.SEQ
      JOIN ph h ON h.SEQ = 5001 + MOD(pl.K, 3)
     WHERE pl.NETWORK = 'KESTREL'
    UNION ALL
    SELECT 'Person', p.PERSON_ID, 'Phone', h.PHONE_ID, 'Uses handset', pl.K, 'k_phone2'
      FROM pl JOIN pers p ON p.SEQ = pl.SEQ
      JOIN ph h ON h.SEQ = 5001 + MOD(pl.K + 1, 3)
     WHERE pl.NETWORK = 'KESTREL' AND MOD(pl.K, 4) = 0
    UNION ALL
    -- KESTREL: directors of the four companies
    SELECT 'Person', p.PERSON_ID, 'Organisation', o.ORG_ID, 'Director of', pl.K, 'k_dir'
      FROM pl JOIN pers p ON p.SEQ = pl.SEQ
      JOIN o ON o.SEQ = CASE pl.K WHEN 1 THEN 309 WHEN 2 THEN 310 WHEN 3 THEN 311 WHEN 10 THEN 312 END
     WHERE pl.NETWORK = 'KESTREL' AND pl.K IN (1, 2, 3, 10)
    UNION ALL
    -- KESTREL: the vehicle-hire company keeps van 1501 (driven by three people); person 4 keeps van 1502
    SELECT 'Organisation', o.ORG_ID, 'Vehicle', v.VEHICLE_ID, 'Registered keeper', 1, 'k_van'
      FROM o JOIN vh v ON v.SEQ = 1501 WHERE o.SEQ = 310
    UNION ALL
    SELECT 'Person', p.PERSON_ID, 'Vehicle', v.VEHICLE_ID, IFF(pl.K = 4, 'Registered keeper', 'Seen driving'), pl.K, 'k_drive'
      FROM pl JOIN pers p ON p.SEQ = pl.SEQ
      JOIN vh v ON v.SEQ = IFF(pl.K IN (4, 11), 1502, 1501)
     WHERE pl.NETWORK = 'KESTREL' AND pl.K IN (4, 5, 6, 8, 11)
    UNION ALL
    -- AMBER: six directors across eight importers (person 5 directs both 307 and its successor 308)
    SELECT 'Person', p.PERSON_ID, 'Organisation', o.ORG_ID, 'Director of', o.SEQ, 'a_dir'
      FROM o JOIN pl ON pl.NETWORK = 'AMBER' AND pl.K = CASE WHEN o.SEQ IN (307, 308) THEN 5 ELSE 1 + MOD(o.SEQ, 6) END
      JOIN pers p ON p.SEQ = pl.SEQ
     WHERE o.SEQ BETWEEN 301 AND 308
    UNION ALL
    -- AMBER: importers give one of two shared handsets as their contact (307 and 308 the same one)
    SELECT 'Organisation', o.ORG_ID, 'Phone', h.PHONE_ID, 'Contact handset', o.SEQ, 'a_phone'
      FROM o JOIN ph h ON h.SEQ = IFF(o.SEQ IN (307, 308), 5004, 5004 + MOD(o.SEQ, 2))
     WHERE o.SEQ BETWEEN 301 AND 308
    UNION ALL
    -- the decoy: a household that shares one family van (normal, and a lesson in false positives)
    SELECT 'Person', p.PERSON_ID, 'Vehicle', v.VEHICLE_ID, IFF(pl.K = 1, 'Registered keeper', 'Seen driving'), pl.K, 'decoy'
      FROM pl JOIN pers p ON p.SEQ = pl.SEQ JOIN vh v ON v.SEQ = 1503
     WHERE pl.NETWORK = 'DECOY'
)
SELECT 'LK' || LPAD(ROW_NUMBER() OVER (ORDER BY SRC, K, FROM_ID, TO_ID), 6, '0') AS LINK_ID,
       FROM_TYPE, FROM_ID, TO_TYPE, TO_ID, LINK_TYPE,
       CASE LINK_TYPE WHEN 'Director of' THEN 'HMRC' WHEN 'Registered at' THEN 'HMRC' WHEN 'Buys from' THEN 'Trading Standards'
                      WHEN 'Seen driving' THEN 'Police' WHEN 'Contact handset' THEN 'Border Force'
                      ELSE ARRAY_CONSTRUCT('HMRC', 'Border Force', 'Trading Standards', 'Police')[UNIFORM(0, 3, HASH($SEED, FROM_ID, TO_ID, 'agency'))]::VARCHAR END AS SOURCE_AGENCY,
       DATEADD(day, -UNIFORM(10, 900, HASH($SEED, FROM_ID, TO_ID, 'seen')), '2026-11-30'::DATE) AS FIRST_SEEN
  FROM raw;

-- The answer key for the planted networks (PS-INV1 checks against it; attendees never need it)
CREATE OR REPLACE TABLE PS_NETWORK_KEY AS
SELECT 'Person' AS ENTITY_TYPE, p.PERSON_ID AS ENTITY_ID, pl.NETWORK
  FROM PS_PLANT_PEOPLE pl JOIN PS_PERSONS p ON p.SEQ = pl.SEQ
UNION ALL SELECT 'Organisation', ORG_ID, IFF(SEQ BETWEEN 309 AND 312, 'KESTREL', 'AMBER') FROM PS_ORGANISATIONS WHERE SEQ BETWEEN 301 AND 318
UNION ALL SELECT 'Phone', PHONE_ID, IFF(SEQ <= 5003, 'KESTREL', 'AMBER') FROM PS_PHONES WHERE SEQ > 5000
UNION ALL SELECT 'Vehicle', VEHICLE_ID, IFF(SEQ = 1503, 'DECOY', 'KESTREL') FROM PS_VEHICLES WHERE SEQ > 1500
UNION ALL SELECT 'Address', ADDRESS_ID, IFF(SEQ <= 2402, 'KESTREL', 'AMBER') FROM PS_ADDRESSES WHERE SEQ > 2400;
COMMENT ON TABLE PS_NETWORK_KEY IS 'Answer key: the planted (synthetic) networks. KESTREL = logistics network, AMBER = tobacco importers, DECOY = a normal household';

-- 200,000 freight consignments, December 2025 to November 2026. The planted signal: 1.2% come from the AMBER
-- importers, 80% of those land at Calderford (PT03) or Fallowmouth (PT06), all declared as tobacco products at
-- 35-60% under the true weight and a very low value per kilo. Duty rates are illustrative, not HMRC rates.
CREATE OR REPLACE TABLE PS_CONSIGNMENTS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 200000))),
a AS (
    SELECT N,
           UNIFORM(0, 999, HASH($SEED, N, 'amber')) < 12 AS AMBER,
           DATEADD(day, UNIFORM(0, 364, HASH($SEED, N, 'day')), '2025-12-01'::DATE) AS ARRIVED_ON,
           301 + UNIFORM(0, 6, HASH($SEED, N, 'ambimp')) AS AMBER_IMP
      FROM g
),
b AS (
    SELECT N, AMBER, ARRIVED_ON,
           IFF(AMBER, IFF(AMBER_IMP = 307 AND ARRIVED_ON >= '2026-05-02', IFF(ARRIVED_ON < '2026-05-20', 306, 308), AMBER_IMP),
               1 + UNIFORM(0, 199, HASH($SEED, N, 'imp'))) AS IMPORTER_SEQ,
           IFF(AMBER AND UNIFORM(0, 9, HASH($SEED, N, 'ambh')) < 9, IFF(UNIFORM(0, 1, HASH($SEED, N, 'ambh2')) = 0, 214, 237),
               201 + UNIFORM(0, 49, HASH($SEED, N, 'haul'))) AS HAULIER_SEQ,
           'PT' || LPAD(IFF(AMBER AND UNIFORM(0, 9, HASH($SEED, N, 'ambport')) < 8, IFF(UNIFORM(0, 1, HASH($SEED, N, 'ambp2')) = 0, 3, 6),
                            1 + UNIFORM(0, 7, HASH($SEED, N, 'port'))), 2, '0') AS PORT_ID,
           IFF(AMBER, 'Tobacco products',
               ARRAY_CONSTRUCT('Tobacco products', 'Alcohol', 'Foodstuffs', 'Foodstuffs', 'Textiles', 'Textiles', 'Electronics', 'Electronics',
                               'Furniture', 'Machinery parts', 'Machinery parts', 'Foodstuffs', 'Machinery parts', 'Electronics', 'Alcohol',
                               'Textiles', 'Furniture', 'Foodstuffs', 'Machinery parts', 'Tobacco products')[UNIFORM(0, 19, HASH($SEED, N, 'comm'))]::VARCHAR) AS COMMODITY,
           IFF(AMBER AND UNIFORM(0, 1, HASH($SEED, N, 'amborig')) = 0, 'Eastern Europe',
               ARRAY_CONSTRUCT('Western Europe', 'Eastern Europe', 'Far East', 'Middle East', 'North Africa', 'North America')[UNIFORM(0, 5, HASH($SEED, N, 'orig'))]::VARCHAR) AS ORIGIN_REGION,
           -- true weight against declared: AMBER 35-60% heavier; 2% of everyone else 15-40% heavier; the rest within 3%
           IFF(AMBER, 1 + UNIFORM(350, 600, HASH($SEED, N, 'gap')) / 1000,
               IFF(UNIFORM(0, 999, HASH($SEED, N, 'mis')) < 20, 1 + UNIFORM(150, 400, HASH($SEED, N, 'gap')) / 1000,
                   1 + UNIFORM(-30, 30, HASH($SEED, N, 'gap')) / 1000)) AS TRUE_FACTOR,
           UNIFORM(0, 99, HASH($SEED, N, 'scan')) < 20 AS WAS_SCANNED
      FROM a
),
c AS (
    SELECT b.*,
           IFF(COMMODITY = 'Tobacco products', UNIFORM(200, 3000, HASH($SEED, N, 'kg')), UNIFORM(800, 24000, HASH($SEED, N, 'kg'))) AS DECLARED_WEIGHT_KG,
           IFF(AMBER, UNIFORM(200, 600, HASH($SEED, N, 'vpk')),
               IFF(COMMODITY = 'Tobacco products', UNIFORM(1500, 4000, HASH($SEED, N, 'vpk')), UNIFORM(300, 3000, HASH($SEED, N, 'vpk')))) / 100 AS VALUE_PER_KG,
           -- examinations follow a scanner alert most of the time, otherwise a small routine sample
           IFF(WAS_SCANNED AND TRUE_FACTOR > 1.1, UNIFORM(0, 99, HASH($SEED, N, 'insp')) < 70,
               UNIFORM(0, 99, HASH($SEED, N, 'insp')) < IFF(AMBER, 15, 5)) AS WAS_EXAMINED
      FROM b
)
SELECT 'CN' || LPAD(c.N, 7, '0') AS CONSIGNMENT_ID,
       c.ARRIVED_ON, c.PORT_ID, imp.ORG_ID AS IMPORTER_ORG_ID, hau.ORG_ID AS HAULIER_ORG_ID,
       c.COMMODITY, c.ORIGIN_REGION,
       c.DECLARED_WEIGHT_KG,
       ROUND(c.DECLARED_WEIGHT_KG * c.VALUE_PER_KG, 2) AS DECLARED_VALUE_GBP,
       CASE c.COMMODITY WHEN 'Tobacco products' THEN 150 WHEN 'Alcohol' THEN 3 ELSE 0 END AS DUTY_RATE_PER_KG,
       c.DECLARED_WEIGHT_KG * CASE c.COMMODITY WHEN 'Tobacco products' THEN 150 WHEN 'Alcohol' THEN 3 ELSE 0 END AS DUTY_DECLARED_GBP,
       c.WAS_SCANNED,
       IFF(c.WAS_SCANNED, ROUND(c.DECLARED_WEIGHT_KG * c.TRUE_FACTOR * (1 + UNIFORM(-10, 10, HASH($SEED, c.N, 'scanerr')) / 1000)), NULL) AS SCANNED_WEIGHT_KG,
       c.WAS_EXAMINED,
       IFF(c.WAS_EXAMINED, ROUND(c.DECLARED_WEIGHT_KG * c.TRUE_FACTOR), NULL) AS EXAMINED_WEIGHT_KG,
       IFF(c.WAS_EXAMINED,
           IFF(UNIFORM(0, 99, HASH($SEED, c.N, 'found')) < IFF(c.AMBER, 85, IFF(c.TRUE_FACTOR > 1.1, 55, 2)), TRUE, FALSE), NULL) AS FOUND_NON_COMPLIANT,
       IFF(c.WAS_EXAMINED,
           IFF(UNIFORM(0, 99, HASH($SEED, c.N, 'found')) < IFF(c.AMBER, 85, IFF(c.TRUE_FACTOR > 1.1, 55, 2)),
               IFF(c.COMMODITY = 'Tobacco products', 'Undeclared tobacco found', 'Goods misdescribed'), 'No issue found'), NULL) AS EXAMINATION_OUTCOME
  FROM c
  JOIN PS_ORGANISATIONS imp ON imp.SEQ = c.IMPORTER_SEQ
  JOIN PS_ORGANISATIONS hau ON hau.SEQ = c.HAULIER_SEQ;

-- 40,000 electronic travel authorisation (ETA) applications in 2026. Planted: 40 applications from unrelated
-- travellers all give the KESTREL home as their UK stay address and a KESTREL handset as their UK contact.
CREATE OR REPLACE TABLE PS_TRAVEL_APPLICATIONS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 40000))),
a AS (
    SELECT N, MOD(N, 1000) = 7 AS PLANTED,
           1 + UNIFORM(0, 4999, HASH($SEED, N, 'who')) AS PERSON_SEQ,
           1 + UNIFORM(0, 1999, HASH($SEED, N, 'stay')) AS STAY_SEQ,
           UNIFORM(0, 999, HASH($SEED, N, 'dec')) AS DEC
      FROM g
)
SELECT 'ETA' || LPAD(a.N, 6, '0') AS APPLICATION_ID,
       p.PERSON_ID,
       DATEADD(day, UNIFORM(0, 333, HASH($SEED, a.N, 'sub')), '2026-01-01'::DATE) AS SUBMITTED_ON,
       IFF(a.PLANTED, ARRAY_CONSTRUCT('Tourism', 'Visiting family')[UNIFORM(0, 1, HASH($SEED, a.N, 'purp'))]::VARCHAR,
           ARRAY_CONSTRUCT('Tourism', 'Tourism', 'Business', 'Visiting family', 'Study', 'Transit')[UNIFORM(0, 5, HASH($SEED, a.N, 'purp'))]::VARCHAR) AS TRAVEL_PURPOSE,
       ARRAY_CONSTRUCT('PT01', 'PT03', 'PT05', 'PT06', 'PT08')[UNIFORM(0, 4, HASH($SEED, a.N, 'port'))]::VARCHAR AS ARRIVAL_PORT_ID,
       h.PHONE_ID AS UK_CONTACT_PHONE_ID,
       ad.ADDRESS_ID AS UK_STAY_ADDRESS_ID,
       CASE WHEN a.PLANTED THEN 'Granted' WHEN a.DEC < 960 THEN 'Granted' WHEN a.DEC < 995 THEN 'Referred to officer' ELSE 'Refused' END AS DECISION,
       a.DEC < 900 AND NOT a.PLANTED OR a.PLANTED AS AUTO_TRIAGED
  FROM a
  JOIN PS_PERSONS p ON p.SEQ = a.PERSON_SEQ
  JOIN PS_PHONES h ON h.SEQ = IFF(a.PLANTED, 5001, a.PERSON_SEQ)
  JOIN PS_ADDRESSES ad ON ad.SEQ = IFF(a.PLANTED, 2401, a.STAY_SEQ);

-- 3,600 routine agency case records plus the planted cases: the networks show up at several agencies,
-- but no single agency holds the whole picture
CREATE OR REPLACE TABLE PS_CASES AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 3600))),
bg AS (
    SELECT g.N,
           ARRAY_CONSTRUCT('HMRC', 'Border Force', 'Trading Standards', 'Police')[UNIFORM(0, 3, HASH($SEED, g.N, 'agency'))]::VARCHAR AS AGENCY,
           UNIFORM(0, 1, HASH($SEED, g.N, 'ctype')) AS T,
           UNIFORM(0, 99, HASH($SEED, g.N, 'subj')) < 55 AS ON_PERSON,
           1 + UNIFORM(0, 4999, HASH($SEED, g.N, 'pseq')) AS PSEQ,
           1 + UNIFORM(0, 299, HASH($SEED, g.N, 'oseq')) AS OSEQ
      FROM g
),
routine AS (
    SELECT bg.N, bg.AGENCY,
           CASE bg.AGENCY WHEN 'HMRC' THEN ARRAY_CONSTRUCT('VAT enquiry', 'Excise duty assessment')[bg.T]
                          WHEN 'Border Force' THEN ARRAY_CONSTRUCT('Freight examination', 'Passenger referral')[bg.T]
                          WHEN 'Trading Standards' THEN ARRAY_CONSTRUCT('Retail inspection', 'Test purchase')[bg.T]
                          ELSE ARRAY_CONSTRUCT('Vehicle stop', 'Intelligence referral')[bg.T] END::VARCHAR AS CASE_TYPE,
           IFF(bg.ON_PERSON, 'Person', 'Organisation') AS SUBJECT_TYPE,
           IFF(bg.ON_PERSON, p.PERSON_ID, o.ORG_ID) AS SUBJECT_ID,
           DATEADD(day, UNIFORM(0, 690, HASH($SEED, bg.N, 'opened')), '2025-01-01'::DATE) AS OPENED_ON,
           ARRAY_CONSTRUCT('Open', 'Closed - no further action', 'Closed - no further action', 'Closed - action taken')[UNIFORM(0, 3, HASH($SEED, bg.N, 'status'))]::VARCHAR AS STATUS,
           ARRAY_CONSTRUCT('Low', 'Low', 'Medium', 'High')[UNIFORM(0, 3, HASH($SEED, bg.N, 'prio'))]::VARCHAR AS PRIORITY,
           IFF(UNIFORM(0, 99, HASH($SEED, bg.N, 'sens')) < 20, 'OFFICIAL-SENSITIVE', 'OFFICIAL') AS SENSITIVITY
      FROM bg
      JOIN PS_PERSONS p ON p.SEQ = bg.PSEQ
      JOIN PS_ORGANISATIONS o ON o.SEQ = bg.OSEQ
),
planted AS (
    -- AMBER importers: HMRC duty assessments and Border Force seizures; AMBER outlets: Trading Standards seizures
    SELECT 200000 + o.SEQ AS N, 'HMRC' AS AGENCY, 'Excise duty assessment' AS CASE_TYPE, 'Organisation' AS SUBJECT_TYPE, o.ORG_ID AS SUBJECT_ID,
           DATEADD(day, UNIFORM(0, 200, HASH($SEED, o.SEQ, 'pc1')), '2026-03-01'::DATE) AS OPENED_ON
      FROM PS_ORGANISATIONS o WHERE o.SEQ BETWEEN 301 AND 308
    UNION ALL
    SELECT 210000 + o.SEQ, 'Border Force', 'Freight examination', 'Organisation', o.ORG_ID,
           DATEADD(day, UNIFORM(0, 200, HASH($SEED, o.SEQ, 'pc2')), '2026-02-01'::DATE)
      FROM PS_ORGANISATIONS o WHERE o.SEQ BETWEEN 301 AND 308
    UNION ALL
    SELECT 220000 + o.SEQ, 'Trading Standards', 'Retail inspection', 'Organisation', o.ORG_ID,
           DATEADD(day, UNIFORM(0, 200, HASH($SEED, o.SEQ, 'pc3')), '2026-04-01'::DATE)
      FROM PS_ORGANISATIONS o WHERE o.SEQ BETWEEN 313 AND 318
    UNION ALL
    SELECT 230000 + pl.K, 'Police', 'Intelligence referral', 'Person', p.PERSON_ID, DATEADD(day, 20 * pl.K, '2026-05-01'::DATE)
      FROM PS_PLANT_PEOPLE pl JOIN PS_PERSONS p ON p.SEQ = pl.SEQ WHERE pl.NETWORK = 'AMBER' AND pl.K IN (1, 5)
    UNION ALL
    -- KESTREL: a police vehicle stop on the hire van, Border Force referrals, an HMRC visit to the money service business
    SELECT 240000 + pl.K, 'Police', 'Vehicle stop', 'Person', p.PERSON_ID, DATEADD(day, 9 * pl.K, '2026-06-01'::DATE)
      FROM PS_PLANT_PEOPLE pl JOIN PS_PERSONS p ON p.SEQ = pl.SEQ WHERE pl.NETWORK = 'KESTREL' AND pl.K IN (5, 6)
    UNION ALL
    SELECT 250000 + pl.K, 'Border Force', 'Passenger referral', 'Person', p.PERSON_ID, DATEADD(day, 11 * pl.K, '2026-04-01'::DATE)
      FROM PS_PLANT_PEOPLE pl JOIN PS_PERSONS p ON p.SEQ = pl.SEQ WHERE pl.NETWORK = 'KESTREL' AND pl.K BETWEEN 7 AND 9
    UNION ALL
    SELECT 260000 + o.SEQ, 'HMRC', 'Money service business visit', 'Organisation', o.ORG_ID, '2026-07-14'::DATE
      FROM PS_ORGANISATIONS o WHERE o.SEQ = 311
)
SELECT 'CS' || LPAD(N, 6, '0') AS CASE_ID, AGENCY, CASE_TYPE, SUBJECT_TYPE, SUBJECT_ID, OPENED_ON, STATUS, PRIORITY, SENSITIVITY
  FROM routine
UNION ALL
SELECT 'CS' || LPAD(N, 6, '0'), AGENCY, CASE_TYPE, SUBJECT_TYPE, SUBJECT_ID, OPENED_ON, 'Open', 'High', 'OFFICIAL-SENSITIVE'
  FROM planted;

-- Data for Good: 1,200 invented neighbourhoods across 12 invented councils, with flood risk and community
-- vulnerability. Planted: in Marshby District and Fenwick Vale, 45% of neighbourhoods are high risk, undefended,
-- highly vulnerable and have no community flood plan. Older housing (pre-1960) carries about 1.5 times the risk share.
CREATE OR REPLACE TABLE PS_FLOOD_AREAS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 1200))),
a AS (
    SELECT N,
           ARRAY_CONSTRUCT('Ashcombe Borough Council', 'Brennick City Council', 'Calderford Council', 'Dunmere District Council',
                           'Eskholt Borough Council', 'Fenwick Vale Council', 'Glenarran Council', 'Harrowby City Council',
                           'Kelmsworth District Council', 'Lowmarsh Borough Council', 'Marshby District Council', 'Netherfold Council')[MOD(N, 12)]::VARCHAR AS LOCAL_AUTHORITY,
           MOD(N, 12) IN (5, 10) AND UNIFORM(0, 99, HASH($SEED, N, 'plant')) < 45 AS PLANTED,
           UNIFORM(0, 99, HASH($SEED, N, 'risk')) AS R,
           UNIFORM(5, 70, HASH($SEED, N, 'pre1960')) AS PRE_1960_PCT
      FROM g
),
b AS (
    SELECT a.*,
           IFF(PLANTED, 'High', CASE WHEN R < 12 THEN 'High' WHEN R < 37 THEN 'Medium' ELSE 'Low' END) AS RISK_BAND,
           IFF(PLANTED, 'River', ARRAY_CONSTRUCT('River', 'Coastal', 'Surface water')[UNIFORM(0, 2, HASH($SEED, N, 'src'))]::VARCHAR) AS FLOOD_SOURCE,
           UNIFORM(300, 2400, HASH($SEED, N, 'props')) AS PROPERTIES_TOTAL,
           IFF(PLANTED, UNIFORM(14, 22, HASH($SEED, N, 'old')), UNIFORM(3, 16, HASH($SEED, N, 'old'))) AS PCT_AGED_75_PLUS,
           IFF(PLANTED, UNIFORM(30, 48, HASH($SEED, N, 'car')), UNIFORM(5, 40, HASH($SEED, N, 'car'))) AS PCT_NO_CAR,
           IFF(PLANTED, UNIFORM(20, 32, HASH($SEED, N, 'ill')), UNIFORM(8, 26, HASH($SEED, N, 'ill'))) AS PCT_LIMITING_ILLNESS,
           IFF(PLANTED, UNIFORM(1, 3, HASH($SEED, N, 'imd')), UNIFORM(1, 10, HASH($SEED, N, 'imd'))) AS DEPRIVATION_DECILE
      FROM a
)
SELECT 'FA' || LPAD(N, 4, '0') AS AREA_ID,
       ARRAY_CONSTRUCT('North', 'South', 'East', 'West', 'Upper', 'Lower', 'Old', 'New')[UNIFORM(0, 7, HASH($SEED, N, 'nm1'))]::VARCHAR || ' '
       || ARRAY_CONSTRUCT('Brookside', 'Millfield', 'Riverside', 'Church End', 'Marsh Lane', 'Wharf', 'Hillcrest', 'Ferry Row',
                          'Mead', 'Saltings', 'Willows', 'Fordham')[UNIFORM(0, 11, HASH($SEED, N, 'nm2'))]::VARCHAR || ' ' || N AS AREA_NAME,
       LOCAL_AUTHORITY, FLOOD_SOURCE, RISK_BAND,
       IFF(PLANTED, FALSE, IFF(RISK_BAND = 'Low', UNIFORM(0, 99, HASH($SEED, N, 'def')) < 20, UNIFORM(0, 99, HASH($SEED, N, 'def')) < 55)) AS DEFENDED,
       PROPERTIES_TOTAL,
       -- share of properties at risk by band, roughly doubled for neighbourhoods with mostly pre-1960 housing
       ROUND(PROPERTIES_TOTAL * CASE RISK_BAND WHEN 'High' THEN UNIFORM(25, 45, HASH($SEED, N, 'share')) WHEN 'Medium' THEN UNIFORM(8, 20, HASH($SEED, N, 'share'))
                                               ELSE UNIFORM(1, 5, HASH($SEED, N, 'share')) END / 100 * (0.6 + PRE_1960_PCT / 60)) AS PROPERTIES_AT_RISK,
       PRE_1960_PCT,
       ROUND(PROPERTIES_TOTAL * UNIFORM(200, 260, HASH($SEED, N, 'pop')) / 100) AS POPULATION,
       PCT_AGED_75_PLUS, PCT_NO_CAR, PCT_LIMITING_ILLNESS, DEPRIVATION_DECILE,
       -- 0-100: older residents, no car to leave, long-term illness and deprivation
       LEAST(100, ROUND((PCT_AGED_75_PLUS * 1.5 + PCT_NO_CAR * 0.8 + PCT_LIMITING_ILLNESS * 1.2 + (11 - DEPRIVATION_DECILE) * 3) / 1.3)) AS VULNERABILITY_INDEX,
       IFF(PLANTED, FALSE, UNIFORM(0, 99, HASH($SEED, N, 'plan')) < IFF(RISK_BAND = 'High', 65, 25)) AS HAS_COMMUNITY_FLOOD_PLAN
  FROM b;

-- Flood warnings issued per neighbourhood per month, December 2024 to November 2026 (28,800 rows)
CREATE OR REPLACE TABLE PS_FLOOD_WARNINGS AS
WITH m AS (SELECT DATEADD(month, ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1, '2024-12-01'::DATE) AS MONTH_START FROM TABLE(GENERATOR(ROWCOUNT => 24)))
SELECT f.AREA_ID, m.MONTH_START,
       CASE f.RISK_BAND WHEN 'High' THEN UNIFORM(0, 4, HASH($SEED, f.AREA_ID, m.MONTH_START, 'w'))
                        WHEN 'Medium' THEN UNIFORM(0, 2, HASH($SEED, f.AREA_ID, m.MONTH_START, 'w'))
                        ELSE IFF(UNIFORM(0, 9, HASH($SEED, f.AREA_ID, m.MONTH_START, 'w')) = 0, 1, 0) END
       + IFF(MONTH(m.MONTH_START) IN (11, 12, 1, 2) AND f.RISK_BAND <> 'Low', UNIFORM(0, 3, HASH($SEED, f.AREA_ID, m.MONTH_START, 'winter')), 0) AS WARNINGS_ISSUED,
       IFF(f.RISK_BAND = 'High' AND MONTH(m.MONTH_START) IN (12, 1, 2) AND UNIFORM(0, 9, HASH($SEED, f.AREA_ID, m.MONTH_START, 'sev')) < 3, 1, 0) AS SEVERE_WARNINGS
  FROM PS_FLOOD_AREAS f CROSS JOIN m;

-- the sequence columns were only for building the planted links
ALTER TABLE PS_PERSONS DROP COLUMN SEQ;
ALTER TABLE PS_ORGANISATIONS DROP COLUMN SEQ;
ALTER TABLE PS_ADDRESSES DROP COLUMN SEQ;
ALTER TABLE PS_PHONES DROP COLUMN SEQ;
ALTER TABLE PS_VEHICLES DROP COLUMN SEQ;
