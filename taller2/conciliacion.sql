-- =====================================================================
-- TALLER 2 · conciliacion.sql · Equipo sinergia4
-- Borrador: Juan Carlos Monterrosa (modelador SQL). Ejecución: cuentas de Natasha Orozco (anfitriona).
-- Pregunta: ¿la lluvia cambia la concentración del mercado entre Uber y Lyft por zona
-- en Nueva York durante 2024?
--
-- QUÉ SE CONCILIA (los tres cruces de la rúbrica)
--   1. Bronze -> silver: filas de bronze − descartes por tipo = filas de silver.
--   2. Silver -> gold:   filas de silver = SUM(viajes) de la tabla del equipo.
--   3. Gold -> Snowflake: filas y SUM(VIAJES) en Snowflake = lo que gold escribió.
--
-- CÓMO SE EJECUTA
--   · Bloque A: Athena (consola de AWS, us-east-2, workgroup bigdata-wg, database bigdata_lake).
--     Una sentencia por vez: copiar desde la primera línea de la consulta hasta el ';'.
--   · Bloque S: Snowsight, con los tres USE del inicio del bloque.
--   · Las consultas A van por mes: el workgroup bigdata-wg corta cualquier consulta que lea más de
--     1 GB, y un mes de bronze ya pesa ~190 MB en las columnas que se leen aquí. Para los 12 meses
--     se usó taller2/conciliacion_athena_12_meses.py, que ejecuta A1, A2 y A3 mes por mes y deja
--     el resultado en taller2/evidencia/conciliacion_athena_12_meses.csv.
--   · Ninguna consulta de viajes lee _hash_fila: esa columna (64 caracteres en ~20 M de filas)
--     supera por sí sola el límite de 1 GB. La ausencia de duplicados en el mes completo se prueba
--     con las cuentas (si silver tuviera copias, bronze − descartes no daría silver y gold sumaría
--     de más) y con los lotes de silver (A2). La prueba con hashes, antes/después/reproceso, se
--     hizo con limite = 1000 (ver informe.md, sección 4, y taller2/evidencia/03 a 05).
--
-- CORRIDA CONCILIADA
--   pipeline_taxi en el Airflow del Code Editor de la anfitriona, 28-nov-2026, una corrida por mes
--   de 2024-01 a 2024-12, limite = todos, reprocesar = false, después de resetear_entorno.
--   computo = glue_small, salvo 2024-02 con glue_medium.
-- =====================================================================


-- =====================================================================
-- BLOQUE A · ATHENA
-- =====================================================================

-- A1. Bronze -> silver, con cada descarte contado por tipo (enero; para otro mes, cambiar
--     '2024-01' y las dos fechas del filtro fuera_mes).
--     Cada fila descartada recibe SOLO el primer motivo que cumple, en el mismo orden de los
--     filtros de limpiar_viajes (src/pipeline/silver.py): así los descartes se suman sin contar
--     una fila dos veces. validas − filas_silver = copias que quitó deduplicar.
--     Lee ~186 MB (no lee _hash_fila).
WITH clasificado AS (
    SELECT
        CASE
            WHEN pickup_datetime IS NULL THEN 'fecha_nula'
            WHEN pulocationid IS NULL THEN 'ubicacion_nula'
            WHEN trip_miles IS NULL OR NOT (trip_miles > 0 AND trip_miles < 100) THEN 'distancia'
            WHEN base_passenger_fare IS NULL OR NOT (base_passenger_fare > 0) THEN 'tarifa'
            WHEN trip_time IS NULL OR NOT (trip_time / 60.0 BETWEEN 1 AND 180) THEN 'duracion'
            WHEN pickup_datetime <  TIMESTAMP '2024-01-01 00:00:00'
              OR pickup_datetime >= TIMESTAMP '2024-02-01 00:00:00' THEN 'fuera_mes'
            ELSE 'valida'
        END AS motivo
    FROM bigdata_lake.dev_bronze_fhvhv
    WHERE mes = '2024-01'
)
SELECT
    COUNT(*)                            AS filas_bronze,
    COUNT_IF(motivo = 'fecha_nula')     AS desc_fecha_nula,
    COUNT_IF(motivo = 'ubicacion_nula') AS desc_ubicacion,
    COUNT_IF(motivo = 'distancia')      AS desc_distancia,
    COUNT_IF(motivo = 'tarifa')         AS desc_tarifa,
    COUNT_IF(motivo = 'duracion')       AS desc_duracion,
    COUNT_IF(motivo = 'fuera_mes')      AS desc_fuera_mes,
    COUNT_IF(motivo <> 'valida')        AS descartes_totales,
    COUNT_IF(motivo = 'valida')         AS validas,
    (SELECT COUNT(*) FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01') AS filas_silver
FROM clasificado;

-- RESULTADO A1 (enero de 2024):
--   filas_bronze 19 663 930 · fecha_nula 0 · ubicacion 0 · distancia 4 946 · tarifa 7 331 ·
--   duracion 1 630 · fuera_mes 0 · descartes_totales 13 907 · validas 19 650 023 ·
--   filas_silver 19 650 023.
-- INTERPRETACIÓN: cuadra a cero. 19 663 930 − 13 907 = 19 650 023 = filas de silver: cada fila que
--   no llegó a silver tiene su motivo. Los 13 907 descartes son la cifra que da el enunciado para
--   enero. validas = filas_silver: deduplicar no quitó ninguna fila, porque bronze tiene un solo
--   lote y el archivo de la TLC no trae viajes repetidos. Las tres reglas que no detectaron nada
--   (fecha nula, ubicación nula, fuera del mes) dicen que en esas columnas el dato venía bien.


-- A2a. Silver de viajes: filas, lotes y filas sin metadatos (sin leer _hash_fila).
--      lotes = 1 dice que silver salió de una sola ingesta; filas_sin_metadatos = 0 dice que
--      agregar_metadatos puso las columnas de metadatos (que van juntas) en todas las filas.
SELECT COUNT(*) AS filas,
       COUNT(DISTINCT _id_lote) AS lotes,
       COUNT(*) - COUNT(_fecha_ingesta) AS filas_sin_metadatos
FROM bigdata_lake.dev_silver_fhvhv
WHERE mes = '2024-01';

-- RESULTADO A2a (12 meses, con el script): lotes = 1 en los 12 meses; filas = filas_silver de A1.


-- A2b. Tablas de referencia de silver: una fila por día y por zona, sin repetidos.
--      Si clima o zonas tuvieran copias, el cruce de enriquecer multiplicaría los viajes en gold.
SELECT 'clima' AS tabla, COUNT(*) AS filas, COUNT(DISTINCT _hash_fila) AS hashes_distintos,
       COUNT(DISTINCT _id_lote) AS lotes
FROM bigdata_lake.dev_silver_clima WHERE mes = '2024-01'
UNION ALL
SELECT 'taxi_zones', COUNT(*), COUNT(DISTINCT _hash_fila), COUNT(DISTINCT _id_lote)
FROM bigdata_lake.dev_silver_taxi_zones;

-- RESULTADO A2b (enero): clima 31 / 31 / 1 · taxi_zones 265 / 265 / 1. Lee 18,93 KB.
-- INTERPRETACIÓN: un día por fila y una zona por fila, sin copias: el cruce no multiplica.
--   En los 12 meses, clima suma 366 días y 366 hashes distintos (2024 es bisiesto).


-- A3. Silver -> gold del equipo. Gold agrupa (una fila por fecha, zona y empresa): se compara la
--     SUMA de viajes contra las filas de silver, no el número de filas de gold.
--     Requiere la tabla externa bigdata_lake.dev_gold_sinergia4_concentracion_lluvia (su CREATE
--     está al final de este archivo).
SELECT
    (SELECT COUNT(*) FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01') AS filas_silver,
    (SELECT COUNT(*) FROM bigdata_lake.dev_gold_sinergia4_concentracion_lluvia
     WHERE mes = '2024-01') AS filas_gold,
    (SELECT SUM(viajes) FROM bigdata_lake.dev_gold_sinergia4_concentracion_lluvia
     WHERE mes = '2024-01') AS viajes_gold;

-- RESULTADO A3 (enero): filas_silver 19 650 023 · filas_gold 15 971 · viajes_gold 19 650 023.
-- INTERPRETACIÓN: cuadra a cero: cada viaje de silver está contado exactamente una vez en gold.


-- RESULTADO DE LOS 12 MESES (A1, A2a, A2b y A3, con taller2/conciliacion_athena_12_meses.py):
--
--   mes        bronze        descartes   silver        viajes gold   bronze−desc−silver  silver−gold  lotes  clima
--   2024-01    19 663 930       13 907   19 650 023    19 650 023            0                0        1     31/31
--   2024-02    19 359 148       14 424   19 344 724    19 344 724            0                0        1     29/29
--   2024-03    21 280 788        7 069   21 273 719    21 273 719            0                0        1     31/31
--   2024-04    19 733 038        6 283   19 726 755    19 726 755            0                0        1     30/30
--   2024-05    20 704 538        6 561   20 697 977    20 697 977            0                0        1     31/31
--   2024-06    20 123 226        6 865   20 116 361    20 116 361            0                0        1     30/30
--   2024-07    19 182 934        7 123   19 175 811    19 175 811            0                0        1     31/31
--   2024-08    19 128 392        7 213   19 121 179    19 121 179            0                0        1     31/31
--   2024-09    19 209 788        7 671   19 202 117    19 202 117            0                0        1     30/30
--   2024-10    20 028 282       23 076   20 005 206    20 005 206            0                0        1     31/31
--   2024-11    19 987 533        8 244   19 979 289    19 979 289            0                0        1     30/30
--   2024-12    21 068 851       40 483   21 028 368    21 028 368            0                0        1     31/31
--   TOTAL     239 470 448      148 919  239 321 529   239 321 529            0                0              366
--
-- INTERPRETACIÓN: los dos cruces de Athena cuadran a cero en los 12 meses. Silver descarta el
--   0,06 % de bronze, siempre por distancia, tarifa o duración (el desglose por tipo de cada mes
--   está en el CSV). Octubre (23 076) y diciembre (40 483) tienen más descartes que el resto
--   (6 000 a 14 000): ver informe.md, sección 4.5.


-- =====================================================================
-- BLOQUE S · SNOWFLAKE (Snowsight)
-- =====================================================================

USE ROLE BIGDATA_DEV;
USE WAREHOUSE BIGDATA_WH;
USE DATABASE BIGDATA;

-- S1. Tabla de control: último registro por tabla, capa y mes. En gold, FILAS cuenta grupos (no
--     viajes) y LEIDAS son las filas de silver que gold leyó; en snowflake, LEIDAS son las filas
--     de gold que se cargaron. LIMITE y COMPUTO dicen con qué se corrió.
SELECT CAPA, MES, FILAS, LEIDAS, COMPUTO, LIMITE
FROM BIGDATA.CONTROL_DEV.WATERMARK
WHERE TABLA = 'sinergia4_concentracion_lluvia'
QUALIFY ROW_NUMBER() OVER (PARTITION BY TABLA, CAPA, MES ORDER BY INICIO DESC) = 1
ORDER BY MES, CAPA;

-- RESULTADO S1: 24 filas (gold y snowflake de cada mes). En cada mes FILAS de gold = FILAS de
--   snowflake (2024-01: 15 971 y 15 971; 2024-02: 14 947 y 14 947; …), LEIDAS de gold = filas de
--   silver de A1 (2024-01: 19 650 023), LIMITE = todos, COMPUTO = glue_small (2024-02: glue_medium).
-- INTERPRETACIÓN: la tabla de control registra los dos últimos cruces: gold leyó exactamente las
--   filas de silver y Snowflake cargó exactamente las filas que gold escribió.


-- S2. Gold -> Snowflake: filas, viajes y días por mes, con el total del año.
SELECT COALESCE(TO_CHAR(FECHA, 'YYYY-MM'), 'TOTAL 2024') AS MES,
       COUNT(*)              AS FILAS_SNOWFLAKE,
       SUM(VIAJES)           AS VIAJES_SNOWFLAKE,
       COUNT(DISTINCT FECHA) AS DIAS
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
GROUP BY ROLLUP (TO_CHAR(FECHA, 'YYYY-MM'))
ORDER BY MES;

-- RESULTADO S2:
--   mes        filas   viajes        días
--   2024-01   15 971   19 650 023     31
--   2024-02   14 947   19 344 724     29
--   2024-03   15 979   21 273 719     31
--   2024-04   15 480   19 726 755     30
--   2024-05   15 999   20 697 977     31
--   2024-06   15 500   20 116 361     30
--   2024-07   16 012   19 175 811     31
--   2024-08   16 022   19 121 179     31
--   2024-09   15 490   19 202 117     30
--   2024-10   15 991   20 005 206     31
--   2024-11   15 460   19 979 289     30
--   2024-12   15 959   21 028 368     31
--   TOTAL    188 810  239 321 529    366
-- INTERPRETACIÓN: VIAJES_SNOWFLAKE = viajes de gold (A3) en cada mes y en el total; FILAS de cada
--   mes = FILAS de S1. Ningún día falta: 366.


-- S3. El grano se cumple: ninguna combinación fecha-zona-empresa repetida.
SELECT FECHA, PU_LOCATION_ID, EMPRESA, COUNT(*) AS VECES
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
GROUP BY FECHA, PU_LOCATION_ID, EMPRESA
HAVING COUNT(*) > 1;

-- RESULTADO S3: cero filas, confirmado por Natasha.
-- No se encontraron combinaciones fecha-zona-empresa repetidas.


-- CONCLUSIÓN DE LA CONCILIACIÓN (2024 completo)
--   bronze 239 470 448 − descartes 148 919 = silver 239 321 529 = SUM(viajes) en gold 239 321 529
--   = SUM(VIAJES) en Snowflake 239 321 529. Las tres diferencias son 0 en los 12 meses.


-- =====================================================================
-- ANEXO · Tabla externa de Athena para el gold del equipo (se ejecutó una vez, en Athena)
-- =====================================================================
CREATE EXTERNAL TABLE IF NOT EXISTS bigdata_lake.dev_gold_sinergia4_concentracion_lluvia (
  fecha date, pu_location_id int, borough string, zona string, empresa string,
  lluvia_mm double, nivel_lluvia string, viajes bigint, ingreso_total double, propina_total double
)
PARTITIONED BY (mes string)
STORED AS PARQUET
LOCATION 's3://bigdata-lake-611277996204-us-east-2/dev/gold/sinergia4_concentracion_lluvia/'
TBLPROPERTIES (
  'projection.enabled'='true', 'projection.mes.type'='date', 'projection.mes.format'='yyyy-MM',
  'projection.mes.range'='2024-01,2024-12', 'projection.mes.interval'='1',
  'projection.mes.interval.unit'='MONTHS',
  'storage.location.template'='s3://bigdata-lake-611277996204-us-east-2/dev/gold/sinergia4_concentracion_lluvia/mes=${mes}/'
);
