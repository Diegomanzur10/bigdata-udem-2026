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
-- El quinto filtro de silver (recogida fuera del mes) no tiene categoría aquí: 'valido' (19650023) es
-- igual a las filas de silver (A2), así que ese filtro no descartó ningún viaje.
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

-- A4. Silver sin duplicados: antes y después de deduplicar, y reproceso sin crecimiento.
-- Por qué en febrero y con limite = 1000: con enero completo, COUNT(DISTINCT _hash_fila) lee ~1,26 GB
-- (SHA-256 de 64 caracteres × 19,65 M filas) y supera el límite de 1 GB de bigdata-wg. Se prueba como en
-- la clase 7 (02_duplicados_y_conciliacion.sql, D3): mes de laboratorio 2024-02, limite = 1000, corrido
-- dos veces; la segunda con reprocesar = true crea a propósito un segundo lote idéntico en bronze.
-- Enero no se toca. Evidencia: cuenta de la anfitriona (capturas 10a, 10b, 14 y 14b).

-- A4a. ANTES de deduplicar: bronze tiene los dos lotes.
-- Resultado: filas 2000 · huellas_distintas 1000 · lotes 2 (Data scanned: 127,38 KB).
-- Interpretación: el reproceso dejó dos lotes idénticos: cada viaje está dos veces en bronze. Es el
-- duplicado que silver debe eliminar.
SELECT count(*) AS filas,
       count(DISTINCT "_hash_fila") AS huellas_distintas,
       count(DISTINCT "_id_lote") AS lotes
FROM bigdata_lake.dev_bronze_fhvhv
WHERE mes = '2024-02';

-- A4b. DESPUÉS de deduplicar: silver leyó los dos lotes y dejó una fila por huella.
-- Resultado: filas 1000 · huellas_distintas 1000 (Data scanned: 61,62 KB).
-- Interpretación: silver leyó los dos lotes (2000 filas) y quedó con una fila por huella: deduplicar
-- eliminó las 1000 copias. Silver conserva las 1000 huellas distintas de bronze (A4a), así que ningún
-- viaje de la muestra cayó en los filtros de silver.
SELECT count(*) AS filas,
       count(DISTINCT "_hash_fila") AS huellas_distintas
FROM bigdata_lake.dev_silver_fhvhv
WHERE mes = '2024-02';

-- A4c. Reproceso sin crecimiento: la suma de viajes de gold es igual a las filas de silver.
-- Resultado: viajes_gold 1000 · filas_silver 1000 (relación 1).
-- Interpretación: reprocesar no hizo crecer ni silver ni gold. Sin deduplicar, las tres tablas de silver
-- (viajes, zonas y clima) quedarían ×2 y el cruce de enriquecer multiplicaría cada viaje 2 × 2 × 2:
-- gold sumaría 8000 viajes (×8 la cifra limpia, ×4 las filas de silver).

SELECT
  (SELECT sum(viajes) FROM bigdata_lake.dev_gold_tarifa_por_milla_barrio WHERE mes = '2024-02') AS viajes_gold,
  (SELECT count(*)    FROM bigdata_lake.dev_silver_fhvhv              WHERE mes = '2024-02') AS filas_silver;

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
-- Filtro de enero: la prueba de A4 (2024-02, limite = 1000) también cargó filas de febrero en esta tabla.
SELECT COUNT(*) AS filas_gold, SUM(VIAJES) AS viajes_gold, COUNT(DISTINCT FECHA) AS dias
FROM BIGDATA.DEV.PROPIN_AI_PROPINA_LLUVIA_ZONA
WHERE FECHA >= '2024-01-01' AND FECHA < '2024-02-01';

-- B2. Gold → Snowflake, según la tabla de control.
-- Resultado: gold FILAS 15909, LEIDAS 19650023 · snowflake FILAS 15909, LEIDAS 15909.
-- Interpretación: gold leyó todos los viajes de silver y escribió 15909 filas; snowflake cargó esas
-- 15909 filas. Cuadra en las dos etapas.
SELECT CAPA, TABLA, MES, FILAS, LEIDAS, INICIO
FROM BIGDATA.CONTROL_DEV.WATERMARK
WHERE TABLA = 'propin_ai_propina_lluvia_zona'
  AND MES = '2024-01'
ORDER BY INICIO;