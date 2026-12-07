-- MF-AI1 answer key
-- 1. Read the inspection report PDFs into a table, once (AI on documents)
CREATE OR REPLACE TABLE AIHOL.ANALYTICS.MF_INSPECTION_FIELDS AS
SELECT RELATIVE_PATH AS FILE_NAME,
       AI_EXTRACT(TO_FILE('@AIHOL.MANUFACTURING.MF_INSPECTIONS', RELATIVE_PATH),
                  {'machine': 'machine ID, e.g. MC0001', 'rating': 'condition rating',
                   'vibration': 'average vibration in mm/s, number only'}) AS FIELDS
  FROM DIRECTORY(@AIHOL.MANUFACTURING.MF_INSPECTIONS);

-- compare with the answer key the reports were drawn from
SELECT COUNT(*) AS REPORTS,
       COUNT_IF(f.FIELDS:response:machine::VARCHAR = k.MACHINE_ID) AS MACHINE_MATCHES,
       COUNT_IF(f.FIELDS:response:rating::VARCHAR = k.CONDITION_RATING) AS RATING_MATCHES
  FROM AIHOL.ANALYTICS.MF_INSPECTION_FIELDS f
  JOIN AIHOL.MANUFACTURING.MF_INSPECTION_KEY k USING (FILE_NAME);

-- 2. A tool that looks up one machine: where it is, how it is running, its failures and its inspection
CREATE OR REPLACE FUNCTION AIHOL.AGENTS.MF_MACHINE_LOOKUP(ASSET_ID VARCHAR)
RETURNS VARIANT
COMMENT = 'Agent tool: one machine with its line, plant, last 7 days of sensor readings, failures and inspection rating'
AS
$$
    SELECT COALESCE(ARRAY_AGG(OBJECT_CONSTRUCT(
               'machine_id', m.MACHINE_ID, 'machine_type', m.MACHINE_TYPE, 'installed_year', m.INSTALLED_YEAR,
               'criticality', m.CRITICALITY, 'line', l.LINE_NAME, 'plant', p.PLANT_NAME,
               'vibration_7d_mm_s', (SELECT ROUND(AVG(s.VIBRATION_MM_S), 2) FROM AIHOL.MANUFACTURING.MF_SENSOR_READINGS s
                                      WHERE s.MACHINE_ID = m.MACHINE_ID AND s.READING_DATE >= '2026-11-24'),
               'temperature_7d_c', (SELECT ROUND(AVG(s.TEMPERATURE_C), 1) FROM AIHOL.MANUFACTURING.MF_SENSOR_READINGS s
                                     WHERE s.MACHINE_ID = m.MACHINE_ID AND s.READING_DATE >= '2026-11-24'),
               'failures', (SELECT COUNT(*) FROM AIHOL.MANUFACTURING.MF_FAILURES f WHERE f.MACHINE_ID = m.MACHINE_ID),
               'inspection_rating_read_by_ai', i.FIELDS:response:rating))[0],
             OBJECT_CONSTRUCT('error', 'No machine with ID ' || ASSET_ID))
      FROM AIHOL.MANUFACTURING.MF_MACHINES m
      JOIN AIHOL.MANUFACTURING.MF_LINES l ON l.LINE_ID = m.LINE_ID
      JOIN AIHOL.MANUFACTURING.MF_PLANTS p ON p.PLANT_ID = l.PLANT_ID
      LEFT JOIN AIHOL.MANUFACTURING.MF_INSPECTION_KEY k ON k.MACHINE_ID = m.MACHINE_ID
      LEFT JOIN AIHOL.ANALYTICS.MF_INSPECTION_FIELDS i ON i.FILE_NAME = k.FILE_NAME
     WHERE m.MACHINE_ID = ASSET_ID
$$;

SELECT AIHOL.AGENTS.MF_MACHINE_LOOKUP('MC0052') AS MACHINE, AIHOL.AGENTS.MF_MACHINE_LOOKUP('MC9999') AS MISSING;

-- 3. The agent: supplier questions through the semantic view, single machines through the tool
CREATE OR REPLACE AGENT AIHOL.AGENTS.MF_PLANT_ASSISTANT
  COMMENT = 'Agentic HOL - manufacturing plant assistant (MF-AI1)'
  PROFILE = '{"display_name": "Plant Assistant", "color": "orange"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto
  instructions:
    response: >
      You help plant and supply chain managers. Be brief, give rates as percentages and money in pounds,
      and say which supplier, country or month a figure is for.
    orchestration: >
      For purchase orders, late deliveries, on-time rate, days late or spend by supplier, country, region,
      ship mode, tier, part category or month, use SupplyChain.
      If the user gives a machine ID (MC followed by digits), call MachineLookup.
  tools:
    - tool_spec:
        type: cortex_analyst_text_to_sql
        name: SupplyChain
        description: Purchase orders, late deliveries, late rate, on-time rate, average days late and spend by supplier, country, supply region, ship mode, supplier tier, part category and month.
    - tool_spec:
        type: generic
        name: MachineLookup
        description: Returns one machine by ID with its line, plant, last 7 days of vibration and temperature, failure count and the condition rating read from its inspection report.
        input_schema:
          type: object
          properties:
            asset_id:
              type: string
              description: The machine ID, e.g. MC0052
          required: [asset_id]
  tool_resources:
    SupplyChain:
      semantic_view: AIHOL.ANALYTICS.MF_SUPPLY_SV
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
    MachineLookup:
      type: function
      identifier: AIHOL.AGENTS.MF_MACHINE_LOOKUP
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
  $$;
