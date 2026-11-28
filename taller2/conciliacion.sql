-- Taller 2 | sinergia4 | Juan Carlos Monterrosa
-- BORRADOR: pendiente ejecutar y registrar resultados reales.
-- Ejecutar en las cuentas de Natasha, una consulta por vez.
-- A1-A3: ATHENA. S1-S3: SNOWFLAKE. No ejecutar todo en un solo motor.
-- Ejemplo: enero. Repetir para cada mes cargado de 2024.
-- Comparar resultados de la misma corrida terminada, sin cargas en curso.

-- ============================================================
-- ATHENA: base bigdata_lake, entorno dev
-- ============================================================

-- A1. Bronze -> silver: descartes exclusivos y duplicados.
-- Cada fila invalida recibe SOLO el primer motivo que cumple.
-- Orden: fecha nula, ubicacion nula, distancia, tarifa,
-- duracion y fecha fuera del mes.
-- El orden permite sumar descartes sin contar una fila dos veces.
-- Se leen los lotes de bronze visibles en Athena; comprobar que
-- no haya lotes incompletos que silver haya ignorado.
WITH base AS (
    SELECT
        _hash_fila,
        TRY_CAST(pickup_datetime AS TIMESTAMP) AS recogida,
        TRY_CAST(pulocationid AS INTEGER) AS zona,
        TRY_CAST(trip_miles AS DOUBLE) AS distancia,
        TRY_CAST(base_passenger_fare AS DOUBLE) AS tarifa,
        TRY_CAST(trip_time AS DOUBLE) / 60.0 AS duracion,
        CAST(CONCAT(mes, '-01') AS DATE) AS inicio_mes
    FROM bigdata_lake.dev_bronze_fhvhv
    WHERE mes = '2024-01'
),
clasificado AS (
    SELECT *,
        CASE
            WHEN recogida IS NULL THEN 'fecha_nula'
            WHEN zona IS NULL THEN 'ubicacion_nula'
            WHEN distancia IS NULL OR NOT (distancia > 0 AND distancia < 100)
                THEN 'distancia'
            WHEN tarifa IS NULL OR NOT (tarifa > 0)
                THEN 'tarifa'
            WHEN duracion IS NULL OR NOT (duracion BETWEEN 1 AND 180)
                THEN 'duracion'
            WHEN recogida < CAST(inicio_mes AS TIMESTAMP)
              OR recogida >= CAST(DATE_ADD('month', 1, inicio_mes) AS TIMESTAMP)
                THEN 'fuera_mes'
            ELSE 'valida'
        END AS motivo
    FROM base
),
resumen AS (
    SELECT
        COUNT(*) AS filas_bronze,
        COUNT_IF(motivo = 'fecha_nula') AS descarte_fecha_nula,
        COUNT_IF(motivo = 'ubicacion_nula') AS descarte_ubicacion,
        COUNT_IF(motivo = 'distancia') AS descarte_distancia,
        COUNT_IF(motivo = 'tarifa') AS descarte_tarifa,
        COUNT_IF(motivo = 'duracion') AS descarte_duracion,
        COUNT_IF(motivo = 'fuera_mes') AS descarte_fuera_mes,
        COUNT_IF(motivo <> 'valida') AS descartes_totales,
        COUNT_IF(motivo = 'valida') AS validas_antes_deduplicar,
        COUNT(DISTINCT CASE WHEN motivo = 'valida'
                            THEN _hash_fila END) AS hashes_validos,
        COUNT_IF(motivo = 'valida' AND _hash_fila IS NULL)
            AS validas_sin_hash
    FROM clasificado
),
silver AS (
    SELECT COUNT(*) AS filas_silver
    FROM bigdata_lake.dev_silver_fhvhv
    WHERE mes = '2024-01'
)
SELECT
    r.*,
    validas_antes_deduplicar - hashes_validos - validas_sin_hash
        AS copias_eliminables,
    hashes_validos + validas_sin_hash AS silver_esperado,
    s.filas_silver,
    s.filas_silver - (hashes_validos + validas_sin_hash)
        AS diferencia_silver
FROM resumen r CROSS JOIN silver s;
-- Esperado: diferencia_silver = 0 y validas_sin_hash = 0.
-- El deduplicador conserva las filas con hash nulo cuando hay metadatos;
-- las contamos aparte, pero deben investigarse si aparecen.
-- Resultado e interpretacion: PENDIENTES.

-- A2. Las tres tablas silver deben tener hash y no tener duplicados.
SELECT
    'fhvhv' AS tabla,
    COUNT(*) AS filas,
    COUNT(DISTINCT _hash_fila) AS hashes_distintos,
    COUNT(*) - COUNT(_hash_fila) AS hashes_nulos
FROM bigdata_lake.dev_silver_fhvhv
WHERE mes = '2024-01'
UNION ALL
SELECT
    'clima', COUNT(*), COUNT(DISTINCT _hash_fila),
    COUNT(*) - COUNT(_hash_fila)
FROM bigdata_lake.dev_silver_clima
WHERE mes = '2024-01'
UNION ALL
SELECT
    'taxi_zones', COUNT(*), COUNT(DISTINCT _hash_fila),
    COUNT(*) - COUNT(_hash_fila)
FROM bigdata_lake.dev_silver_taxi_zones;
-- Esperado: filas = hashes_distintos y hashes_nulos = 0.
-- Guardar resultados del despues y del reproceso por separado.
-- Resultado e interpretacion: PENDIENTES.

-- A3. Silver -> gold del equipo.
-- Requiere que la tabla de gold del equipo este registrada en Athena.
-- Si aparece TABLE_NOT_FOUND, revisar su registro con Natasha.
SELECT
    s.filas_silver,
    g.filas_gold,
    g.viajes_gold,
    g.viajes_gold - s.filas_silver AS diferencia
FROM (
    SELECT COUNT(*) AS filas_silver
    FROM bigdata_lake.dev_silver_fhvhv
    WHERE mes = '2024-01'
) s
CROSS JOIN (
    SELECT COUNT(*) AS filas_gold, COALESCE(SUM(viajes), 0) AS viajes_gold
    FROM bigdata_lake.dev_gold_sinergia4_concentracion_lluvia
    WHERE mes = '2024-01'
) g;
-- Esperado: diferencia = 0.
-- Gold agrupa: se compara SUM(viajes), no COUNT(*) contra silver.
-- Resultado e interpretacion: PENDIENTES.

-- ============================================================
-- SNOWFLAKE: ejecutar solamente desde aqui en Snowsight
-- ============================================================

USE ROLE BIGDATA_DEV;
USE WAREHOUSE BIGDATA_WH;
USE DATABASE BIGDATA;

-- S1. Ultimo registro de control por tabla, capa y mes.
-- FILAS de gold cuenta grupos, NO viajes.
-- Revisar LIMITE y COMPUTO para distinguir muestras de cargas completas.
SELECT
    TABLA, CAPA, MES, FILAS, LEIDAS,
    COMPUTO, LIMITE, REPROCESAR, INICIO
FROM BIGDATA.CONTROL_DEV.WATERMARK
WHERE MES = '2024-01'
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY TABLA, CAPA, MES
    ORDER BY INICIO DESC
) = 1
ORDER BY CAPA, TABLA;
-- Resultado e interpretacion: PENDIENTES.

-- S2. Gold -> Snowflake.
-- Comparar FILAS_SNOWFLAKE con filas_gold de A3 y FILAS de gold en S1.
-- Comparar VIAJES_SNOWFLAKE con viajes_gold de A3.
-- Ambas diferencias deben ser exactamente cero.
SELECT
    TO_CHAR(FECHA, 'YYYY-MM') AS MES,
    COUNT(*) AS FILAS_SNOWFLAKE,
    COALESCE(SUM(VIAJES), 0) AS VIAJES_SNOWFLAKE,
    COUNT(DISTINCT FECHA) AS DIAS
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
WHERE FECHA >= '2024-01-01' AND FECHA < '2024-02-01'
GROUP BY TO_CHAR(FECHA, 'YYYY-MM');
-- Si no devuelve filas, ese mes no tiene datos en la tabla.
-- Resultado e interpretacion: PENDIENTES.

-- S3. Verificar el grano fecha x zona x empresa.
SELECT FECHA, PU_LOCATION_ID, EMPRESA, COUNT(*) AS VECES
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
WHERE FECHA >= '2024-01-01' AND FECHA < '2024-02-01'
GROUP BY FECHA, PU_LOCATION_ID, EMPRESA
HAVING COUNT(*) > 1;
-- Esperado: cero filas.
-- Resultado e interpretacion: PENDIENTES.

-- REGISTRO FINAL POR MES, completar con resultados reales:
-- Mes:
-- Bronze:
-- Descartes por calidad:
-- Copias eliminadas:
-- Silver esperado / observado:
-- Gold filas / viajes:
-- Snowflake filas / viajes:
-- Diferencias y explicacion:
-- Corrida y evidencia:
-- No afirmar conciliacion final hasta verificar los 12 meses.
