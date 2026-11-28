-- CIFRA FINAL (enero de 2024, resultado de R2):
--   Uber: aumento con lluvia en zonas dominadas +0,207 pp; en no dominadas +0,106 pp; diferencia +0,101 pp.
--   Lyft: aumento con lluvia en zonas dominadas -0,336 pp; en no dominadas +0,150 pp; diferencia -0,486 pp.
--   Criterio del contrato: diferencia de 0,5 pp o más. Ninguna empresa lo cumple: la hipótesis no se sostiene.
-- Respuesta del contrato, sección 6: en enero de 2024, ¿el aumento de la propina con lluvia es
-- mayor en las zonas que una plataforma domina (más del 70 % de los viajes de la zona) que en las
-- zonas donde ninguna de las dos supera ese umbral?
-- Fuente: BIGDATA.DEV.PROPIN_AI_PROPINA_LLUVIA_ZONA. Solo zonas con 1 000 o más viajes en el mes.
-- Porcentaje de propina = SUM(PROPINA_TOTAL) / SUM(TARIFA_BASE_TOTAL). Días = COUNT(DISTINCT FECHA).
--
-- Ejecutar en Snowsight UNA sentencia por vez: R1 y luego R2. Cada una trae su propio WITH.

USE ROLE BIGDATA_DEV;
USE WAREHOUSE BIGDATA_WH;
USE DATABASE BIGDATA;

-- R1. Propina por empresa, clase de zona y día de lluvia (con n días y viajes de cada grupo).
WITH base AS (
  SELECT * FROM BIGDATA.DEV.PROPIN_AI_PROPINA_LLUVIA_ZONA
  WHERE FECHA >= '2024-01-01' AND FECHA < '2024-02-01'
),
viajes_zona AS (
  SELECT ZONA, SUM(VIAJES) AS viajes_zona FROM base GROUP BY ZONA
),
cuota AS (
  SELECT b.ZONA, b.EMPRESA, 1.0 * SUM(b.VIAJES) / MAX(z.viajes_zona) AS cuota
  FROM base b JOIN viajes_zona z ON b.ZONA = z.ZONA
  WHERE z.viajes_zona >= 1000
  GROUP BY b.ZONA, b.EMPRESA
),
zona_clase AS (
  SELECT ZONA, COALESCE(MAX(IFF(cuota > 0.70, EMPRESA, NULL)), 'ninguna') AS dominada_por
  FROM cuota GROUP BY ZONA
),
pct AS (
  SELECT b.EMPRESA, c.dominada_por, b.DIA_LLUVIA,
         SUM(b.PROPINA_TOTAL) / NULLIF(SUM(b.TARIFA_BASE_TOTAL), 0) AS pct_propina,
         COUNT(DISTINCT b.FECHA) AS dias,
         SUM(b.VIAJES) AS viajes
  FROM base b JOIN zona_clase c ON b.ZONA = c.ZONA
  WHERE b.EMPRESA IN ('Uber', 'Lyft') AND b.DIA_LLUVIA IN ('lluvia', 'seco')
  GROUP BY b.EMPRESA, c.dominada_por, b.DIA_LLUVIA
)
SELECT EMPRESA, dominada_por, DIA_LLUVIA,
       ROUND(100 * pct_propina, 3) AS pct_propina_pct, dias, viajes
FROM pct
ORDER BY EMPRESA, dominada_por, DIA_LLUVIA;

-- R2. Aumento de la propina con lluvia en puntos porcentuales, zonas dominadas frente a no dominadas.
-- La hipótesis se sostiene si aumento_dominadas_pp - aumento_no_dominadas_pp es de 0,5 o más.
WITH base AS (
  SELECT * FROM BIGDATA.DEV.PROPIN_AI_PROPINA_LLUVIA_ZONA
  WHERE FECHA >= '2024-01-01' AND FECHA < '2024-02-01'
),
viajes_zona AS (
  SELECT ZONA, SUM(VIAJES) AS viajes_zona FROM base GROUP BY ZONA
),
cuota AS (
  SELECT b.ZONA, b.EMPRESA, 1.0 * SUM(b.VIAJES) / MAX(z.viajes_zona) AS cuota
  FROM base b JOIN viajes_zona z ON b.ZONA = z.ZONA
  WHERE z.viajes_zona >= 1000
  GROUP BY b.ZONA, b.EMPRESA
),
zona_clase AS (
  SELECT ZONA, COALESCE(MAX(IFF(cuota > 0.70, EMPRESA, NULL)), 'ninguna') AS dominada_por
  FROM cuota GROUP BY ZONA
),
pct AS (
  SELECT b.EMPRESA, c.dominada_por, b.DIA_LLUVIA,
         SUM(b.PROPINA_TOTAL) / NULLIF(SUM(b.TARIFA_BASE_TOTAL), 0) AS pct_propina
  FROM base b JOIN zona_clase c ON b.ZONA = c.ZONA
  WHERE b.EMPRESA IN ('Uber', 'Lyft') AND b.DIA_LLUVIA IN ('lluvia', 'seco')
  GROUP BY b.EMPRESA, c.dominada_por, b.DIA_LLUVIA
)
SELECT EMPRESA,
       ROUND(100 * (MAX(IFF(dominada_por = EMPRESA AND DIA_LLUVIA = 'lluvia', pct_propina, NULL))
                  - MAX(IFF(dominada_por = EMPRESA AND DIA_LLUVIA = 'seco',   pct_propina, NULL))), 3)
         AS aumento_dominadas_pp,
       ROUND(100 * (MAX(IFF(dominada_por = 'ninguna' AND DIA_LLUVIA = 'lluvia', pct_propina, NULL))
                  - MAX(IFF(dominada_por = 'ninguna' AND DIA_LLUVIA = 'seco',   pct_propina, NULL))), 3)
         AS aumento_no_dominadas_pp
FROM pct
GROUP BY EMPRESA;
