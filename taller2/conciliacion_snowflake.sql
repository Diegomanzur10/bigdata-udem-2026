-- CONCILIACIÓN · SNOWFLAKE
-- Ejecutar en Snowsight, una consulta por vez.

USE ROLE BIGDATA_DEV;
USE WAREHOUSE BIGDATA_WH;
USE DATABASE BIGDATA;

-- 2a. Gold del equipo cargada: filas, SUM(VIAJES) y días.
SELECT COUNT(*) AS filas_gold, SUM(VIAJES) AS viajes_gold, COUNT(DISTINCT FECHA) AS dias
FROM BIGDATA.DEV.PROPIN_AI_PROPINA_LLUVIA_ZONA;

-- 2b. Gold → Snowflake: lo que escribió gold y lo que cargó snowflake (tabla de control).
SELECT CAPA, TABLA, MES, FILAS, LEIDAS, INICIO
FROM BIGDATA.CONTROL_DEV.WATERMARK
WHERE TABLA = 'propin_ai_propina_lluvia_zona'
ORDER BY INICIO;
