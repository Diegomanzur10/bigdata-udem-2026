-- CONCILIACIÓN · enero de 2024 · Propin AI
-- Corrida: pipeline_taxi, computo = glue_small, limite = todos, mes = 2024-01, sin reprocesar, tras reset de dev.
-- Cadena (contrato, sección 6): bronze menos descartes de silver = silver; silver = SUM(viajes) de gold y de Snowflake.
--
-- Dos motores. Ejecuta cada bloque en su consola, UNA sentencia por vez. Nunca ejecutes los dos juntos.
--   BLOQUE A · Athena (workgroup bigdata-wg, base bigdata_lake)
--   BLOQUE B · Snowflake (Snowsight, con BIGDATA_DEV)

-- ===================================================================================
-- BLOQUE A · ATHENA
-- ===================================================================================

-- A1. Bronze por motivo de descarte (mismo orden que limpiar_viajes en silver.py).
-- Resultado: distancia 4946 · duracion 1630 · tarifa 7331 · valido 19650023 · TOTAL bronze 19663930.
-- Interpretación: 4946 + 1630 + 7331 = 13907 descartes; 13907 + 19650023 = 19663930. Cuadra. No hay nulos.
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

-- A2. Silver: filas.
-- Resultado: 19650023.
-- Interpretación: igual a 'valido' de A1. Silver conserva exactamente los viajes válidos.
SELECT COUNT(*) AS filas_silver
FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01';

-- A3. Silver: tablas de referencia con un solo lote.
-- Resultado: fhvhv 19650023 · clima 31 · taxi_zones 265.
-- Interpretación: clima (31 días) y taxi_zones (265 zonas) tienen el tamaño de un solo lote. Si fueran
-- 62 y 530, silver habría leído dos lotes y estaría duplicado.
SELECT 'fhvhv' AS tabla, count(*) AS filas
FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01'
UNION ALL
SELECT 'clima', count(*) FROM bigdata_lake.dev_silver_clima WHERE mes = '2024-01'
UNION ALL
SELECT 'taxi_zones', count(*) FROM bigdata_lake.dev_silver_taxi_zones;

-- A4. Silver sin duplicados (PENDIENTE: supera el límite de bytes de bigdata-wg, 1 GB).
-- SELECT COUNT(*) AS filas_silver, COUNT(DISTINCT _hash_fila) AS hashes_distintos
-- FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01';
-- Interpretación esperada: ambas cifras iguales. Pendiente de decisión del instructor.

-- A5. Silver → gold de la casa (referencia del curso).
-- Resultado: viajes_en_gold 19650023 · filas_en_silver 19650023 · relación 1.0.
-- Interpretación: la función de gold de la casa suma exactamente lo que tiene silver.
SELECT
  (SELECT sum(viajes) FROM bigdata_lake.dev_gold_tarifa_por_milla_barrio WHERE mes = '2024-01') AS viajes_en_gold,
  (SELECT count(*) FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01') AS filas_en_silver;

-- ===================================================================================
-- BLOQUE B · SNOWFLAKE (ejecutar en Snowsight, sin el bloque A)
-- ===================================================================================

USE ROLE BIGDATA_DEV;
USE WAREHOUSE BIGDATA_WH;
USE DATABASE BIGDATA;

-- B1. Gold del equipo cargada: filas, SUM(VIAJES) y días.
-- Resultado: filas_gold 15909 · viajes_gold 19650023 · dias 31.
-- Interpretación: SUM(VIAJES) igual a silver (A2): gold no pierde ni repite viajes. 31 días: el mes completo.
SELECT COUNT(*) AS filas_gold, SUM(VIAJES) AS viajes_gold, COUNT(DISTINCT FECHA) AS dias
FROM BIGDATA.DEV.PROPIN_AI_PROPINA_LLUVIA_ZONA;

-- B2. Gold → Snowflake, según la tabla de control.
-- Resultado: gold FILAS 15909, LEIDAS 19650023 · snowflake FILAS 15909, LEIDAS 15909.
-- Interpretación: gold leyó todos los viajes de silver y escribió 15909 filas; snowflake cargó esas
-- 15909 filas. Cuadra en las dos etapas.
SELECT CAPA, TABLA, MES, FILAS, LEIDAS, INICIO
FROM BIGDATA.CONTROL_DEV.WATERMARK
WHERE TABLA = 'propin_ai_propina_lluvia_zona'
ORDER BY INICIO;
