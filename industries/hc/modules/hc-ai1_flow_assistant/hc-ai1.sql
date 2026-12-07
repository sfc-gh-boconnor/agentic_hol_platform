-- HC-AI1 answer key
-- 1. A tool that looks up one admission, for questions about a single stay
CREATE OR REPLACE FUNCTION AIHOL.AGENTS.HC_ADMISSION_LOOKUP(ADMISSION_REF VARCHAR)
RETURNS VARIANT
COMMENT = 'Agent tool: one admission with its ward, hospital, stay, readmission and discharge summary (no patient names)'
AS
$$
    SELECT COALESCE(ARRAY_AGG(OBJECT_CONSTRUCT(
               'admission_id', a.ADMISSION_ID, 'patient_id', a.PATIENT_ID, 'hospital', h.HOSPITAL_NAME,
               'ward', w.WARD_NAME, 'specialty', a.SPECIALTY, 'admission_method', a.ADMISSION_METHOD,
               'primary_diagnosis', a.PRIMARY_DIAGNOSIS, 'admitted_at', a.ADMITTED_AT, 'discharged_at', a.DISCHARGED_AT,
               'length_of_stay_days', a.LENGTH_OF_STAY_DAYS, 'discharge_destination', a.DISCHARGE_DESTINATION,
               'readmitted_within_30_days', a.READMITTED_WITHIN_30_DAYS,
               'discharge_summary', s.SUMMARY_TEXT))[0],
             OBJECT_CONSTRUCT('error', 'No admission with ID ' || ADMISSION_REF))
      FROM AIHOL.HEALTHCARE.HC_ADMISSIONS a
      JOIN AIHOL.HEALTHCARE.HC_WARDS w ON w.WARD_ID = a.WARD_ID
      JOIN AIHOL.HEALTHCARE.HC_HOSPITALS h ON h.HOSPITAL_ID = a.HOSPITAL_ID
      LEFT JOIN AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES s ON s.ADMISSION_ID = a.ADMISSION_ID
     WHERE a.ADMISSION_ID = ADMISSION_REF
$$;

SELECT AIHOL.AGENTS.HC_ADMISSION_LOOKUP((SELECT MIN(ADMISSION_ID) FROM AIHOL.HEALTHCARE.HC_DISCHARGE_SUMMARIES)) AS ONE_ADMISSION;

-- 2. The agent: flow questions through the semantic view, single admissions through the tool
CREATE OR REPLACE AGENT AIHOL.AGENTS.HC_FLOW_ASSISTANT
  COMMENT = 'Agentic HOL - hospital patient flow assistant (HC-AI1)'
  PROFILE = '{"display_name": "Patient Flow Assistant", "color": "blue"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto
  instructions:
    response: >
      You help hospital operations and site managers. Be brief, give percentages to one decimal place,
      and say which hospital, specialty or month a figure is for. You report operational data only:
      never give clinical advice. All patients in this data are synthetic.
    orchestration: >
      For admissions, length of stay, 30-day readmission rate or bed occupancy by hospital, ward,
      specialty, care team, age band or month, use PatientFlow.
      If the user gives an admission ID (AD followed by digits), call AdmissionLookup.
  tools:
    - tool_spec:
        type: cortex_analyst_text_to_sql
        name: PatientFlow
        description: Admissions, average length of stay, 30-day readmission rate, bed occupancy and days over capacity by hospital, ward, specialty, care team, age band and month.
    - tool_spec:
        type: generic
        name: AdmissionLookup
        description: Returns one admission by ID with its hospital, ward, length of stay, discharge destination, whether it was readmitted within 30 days and its discharge summary.
        input_schema:
          type: object
          properties:
            admission_ref:
              type: string
              description: The admission ID, e.g. AD0000123
          required: [admission_ref]
  tool_resources:
    PatientFlow:
      semantic_view: AIHOL.ANALYTICS.HC_PATIENT_FLOW_SV
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
    AdmissionLookup:
      type: function
      identifier: AIHOL.AGENTS.HC_ADMISSION_LOOKUP
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
  $$;
