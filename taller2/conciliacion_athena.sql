-- CONCILIACIÓN · ATHENA
-- Consola de Athena: workgroup bigdata-wg, base de datos bigdata_lake.
-- Una consulta por vez.

-- 1a. Bronze por motivo de descarte (mismo orden que limpiar_viajes en silver.py).
WITH bronze AS (
  SELECT * FROM bigdata_lake.dev_bronze_fhvhv WHERE mes = '2024-01'
),
motivos AS (
  SELECT CASE
    WHEN pickup_datetime IS NULL OR PULocationID IS NULL THEN 'nulo'
    WHEN NOT (trip_miles > 0 AND trip_miles < 100) THEN 'distancia'
    WHEN NOT (base_passenger_fare > 0) THEN 'tarifa'
    WHEN NOT (trip_time / 60.0 BETWEEN 1 AND 180) THEN 'duracion'
    ELSE 'valido'
  END AS motivo
  FROM bronze
)
SELECT motivo, COUNT(*) AS filas FROM motivos GROUP BY motivo
UNION ALL
SELECT 'TOTAL bronze', COUNT(*) FROM bronze;

-- 1b. Silver: filas.
SELECT COUNT(*) AS filas_silver
FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01';

-- 1c. Silver: filas y huellas distintas (pendiente: supera el límite de bytes de bigdata-wg).
-- SELECT COUNT(*) AS filas_silver, COUNT(DISTINCT _hash_fila) AS hashes_distintos
-- FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01';

-- 2. Silver: tablas (un solo lote: clima 31, taxi_zones 265).
SELECT 'fhvhv' AS tabla, count(*) AS filas
FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01'
UNION ALL
SELECT 'clima', count(*) FROM bigdata_lake.dev_silver_clima WHERE mes = '2024-01'
UNION ALL
SELECT 'taxi_zones', count(*) FROM bigdata_lake.dev_silver_taxi_zones;

-- 3. Silver → gold de la casa (referencia del curso).
SELECT
  (SELECT sum(viajes) FROM bigdata_lake.dev_gold_tarifa_por_milla_barrio WHERE mes = '2024-01') AS viajes_en_gold,
  (SELECT count(*) FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01') AS filas_en_silver;
