-- Remove discontinued NACE Rev. 2 Eurostat vacancy rows (ended 2025-Q4) now replaced by jvs_q_r21.
DELETE FROM lakehouse.canary.raw_sdmx
WHERE source_api = 'eurostat'
  AND dataset_code = 'jvs_q_nace2';
