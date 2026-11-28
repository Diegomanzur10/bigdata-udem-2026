-- Taller 2 | Equipo sinergia4 | Juan Carlos Monterrosa
-- Borrador: pendiente ejecutar en la cuenta de Natasha.
-- Participacion por lluvia, borough y predominio por zona en 2024.

USE ROLE BIGDATA_DEV;
USE WAREHOUSE BIGDATA_WH;
USE DATABASE BIGDATA;

-- 1. Revisar cobertura antes de interpretar resultados.
-- Deben estar los 12 meses con cargas completas, no solo muestras.
-- La presencia de un mes por sí sola no demuestra una carga completa.
SELECT
    TO_CHAR(FECHA, 'YYYY-MM') AS MES,
    COUNT(*) AS FILAS_GOLD,
    SUM(VIAJES) AS VIAJES,
    COUNT(DISTINCT FECHA) AS DIAS
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
WHERE FECHA >= '2024-01-01' AND FECHA < '2025-01-01'
GROUP BY TO_CHAR(FECHA, 'YYYY-MM')
ORDER BY MES;

-- 2. Revisar empresas presentes para definir el denominador.
SELECT EMPRESA, SUM(VIAJES) AS VIAJES
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
WHERE FECHA >= '2024-01-01' AND FECHA < '2025-01-01'
GROUP BY EMPRESA
ORDER BY VIAJES DESC;

-- 3. Participación dentro del mercado Uber + Lyft.
-- Se dividen sumas de viajes: no se promedian porcentajes.
-- sin_dato se reporta aparte; no equivale a un día seco.
WITH resumen AS (
    SELECT
        NIVEL_LLUVIA,
        COUNT(DISTINCT FECHA) AS DIAS,
        SUM(VIAJES) AS VIAJES_TOTAL,
        SUM(CASE WHEN EMPRESA = 'Uber' THEN VIAJES ELSE 0 END)
            AS VIAJES_UBER,
        SUM(CASE WHEN EMPRESA = 'Lyft' THEN VIAJES ELSE 0 END)
            AS VIAJES_LYFT
    FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
    WHERE FECHA >= '2024-01-01' AND FECHA < '2025-01-01'
      AND EMPRESA IN ('Uber', 'Lyft')
    GROUP BY NIVEL_LLUVIA
)
SELECT
    *,
    ROUND(100.0 * VIAJES_UBER / NULLIF(VIAJES_TOTAL, 0), 4)
        AS PARTICIPACION_UBER_PCT,
    ROUND(100.0 * VIAJES_LYFT / NULLIF(VIAJES_TOTAL, 0), 4)
        AS PARTICIPACION_LYFT_PCT
FROM resumen
ORDER BY NIVEL_LLUVIA;

-- Resultado e interpretación: pendientes de ejecución y conciliación.

-- 4. Participacion por borough y nivel de lluvia.
SELECT
    BOROUGH,
    NIVEL_LLUVIA,
    COUNT(DISTINCT FECHA) AS DIAS,
    SUM(VIAJES) AS VIAJES_TOTAL,
    ROUND(
        100.0 * SUM(CASE WHEN EMPRESA = 'Uber' THEN VIAJES ELSE 0 END)
        / NULLIF(SUM(VIAJES), 0), 4
    ) AS PARTICIPACION_UBER_PCT
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
WHERE FECHA >= '2024-01-01' AND FECHA < '2025-01-01'
  AND EMPRESA IN ('Uber', 'Lyft')
GROUP BY BOROUGH, NIVEL_LLUVIA
ORDER BY BOROUGH, NIVEL_LLUVIA;

-- 5. Zonas con predominio de Uber por nivel de lluvia.
-- Elegible: al menos 100 viajes Uber + Lyft en la zona-nivel.
-- Predominio: estrictamente MAS del 70%, sin redondear para decidir.
-- Reportamos las excluidas y el porcentaje sobre zonas elegibles:
-- los niveles de lluvia pueden tener distinta cantidad de zonas elegibles.
WITH zona_nivel AS (
    SELECT
        PU_LOCATION_ID,
        NIVEL_LLUVIA,
        SUM(VIAJES) AS TOTAL,
        SUM(CASE WHEN EMPRESA = 'Uber' THEN VIAJES ELSE 0 END) AS UBER
    FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
    WHERE FECHA >= '2024-01-01' AND FECHA < '2025-01-01'
      AND EMPRESA IN ('Uber', 'Lyft')
    GROUP BY PU_LOCATION_ID, NIVEL_LLUVIA
)
SELECT
    NIVEL_LLUVIA,
    COUNT(*) AS ZONAS_OBSERVADAS,
    SUM(CASE WHEN TOTAL < 100 THEN 1 ELSE 0 END) AS ZONAS_EXCLUIDAS,
    SUM(CASE WHEN TOTAL >= 100 THEN 1 ELSE 0 END) AS ZONAS_ELEGIBLES,
    SUM(CASE WHEN TOTAL >= 100 AND UBER > 0.70 * TOTAL
             THEN 1 ELSE 0 END) AS ZONAS_UBER_MAYOR_70,
    ROUND(
        100.0 * SUM(CASE WHEN TOTAL >= 100 AND UBER > 0.70 * TOTAL
                        THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN TOTAL >= 100 THEN 1 ELSE 0 END), 0), 4
    ) AS PCT_ZONAS_CON_PREDOMINIO
FROM zona_nivel
GROUP BY NIVEL_LLUVIA
ORDER BY NIVEL_LLUVIA;

-- 6. Diferencia de participacion: lluvia fuerte menos sin lluvia.
-- Unidad: puntos porcentuales, no porcentaje de crecimiento.
-- NULL significa que falta alguno de los grupos para comparar.
WITH participacion AS (
    SELECT
        NIVEL_LLUVIA,
        100.0 * SUM(CASE WHEN EMPRESA = 'Uber' THEN VIAJES ELSE 0 END)
        / NULLIF(SUM(VIAJES), 0) AS UBER_PCT
    FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
    WHERE FECHA >= '2024-01-01' AND FECHA < '2025-01-01'
      AND EMPRESA IN ('Uber', 'Lyft')
      AND NIVEL_LLUVIA IN ('sin_lluvia', 'fuerte')
    GROUP BY NIVEL_LLUVIA
)
SELECT
    MAX(CASE WHEN NIVEL_LLUVIA = 'sin_lluvia' THEN UBER_PCT END)
        AS UBER_SIN_LLUVIA_PCT,
    MAX(CASE WHEN NIVEL_LLUVIA = 'fuerte' THEN UBER_PCT END)
        AS UBER_LLUVIA_FUERTE_PCT,
    MAX(CASE WHEN NIVEL_LLUVIA = 'fuerte' THEN UBER_PCT END)
      - MAX(CASE WHEN NIVEL_LLUVIA = 'sin_lluvia' THEN UBER_PCT END)
        AS DIFERENCIA_PUNTOS_PORCENTUALES
FROM participacion;

-- Interpretacion final pendiente:
-- Contrastar diferencia >= 1 punto porcentual Y aumento de zonas >70%.
-- Si los indicadores discrepan, explicar el resultado mixto.
-- Estos resultados muestran asociacion; no demuestran causalidad.
