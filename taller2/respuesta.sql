-- =====================================================================
-- TALLER 2 · respuesta.sql · Equipo sinergia4
-- Borrador: Juan Carlos Monterrosa (modelador SQL). Ejecución: Snowflake de Natasha Orozco.
--
-- PREGUNTA
--   ¿La lluvia cambia la concentración del mercado entre Uber y Lyft por zona en Nueva York
--   durante 2024?
-- HIPÓTESIS (contrato.md, sección 3)
--   En los días de lluvia fuerte la participación de Uber sube 1 punto porcentual o más frente a
--   los días sin lluvia, y aumentan las zonas donde supera el 70 % de los viajes.
--
-- RESPUESTA (cifra final)
--   No: la lluvia casi no cambia la concentración, y lo poco que la cambia la BAJA. En los días de
--   lluvia fuerte la participación de Uber es 74,14 %, frente a 75,04 % sin lluvia (−0,91 puntos
--   porcentuales; exacto −0,9065), y las zonas donde Uber supera el 70 % pasan de 244 a 237. La hipótesis se
--   contradice. La concentración sigue siendo alta con cualquier lluvia: Uber tiene cerca de tres
--   de cada cuatro viajes y supera el 70 % en más del 92 % de las zonas.
--
-- DE DÓNDE SALE
--   BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA: una fila por fecha, zona de recogida y empresa,
--   366 días de 2024, 239 321 529 viajes (la cifra conciliada en conciliacion.sql).
--   nivel_lluvia: sin_lluvia (0 mm), ligera (más de 0 y menos de 5 mm), fuerte (5 mm o más),
--   sin_dato (nulo); umbrales del contrato, sección 4.
--
-- DOS TRAMPAS QUE ESTAS CONSULTAS EVITAN (las del Taller 1)
--   · La lluvia se repite en todas las filas del día: los días se cuentan con
--     COUNT(DISTINCT FECHA), nunca sumando LLUVIA_MM ni contando filas.
--   · Las participaciones no se promedian: se dividen SUMAS de viajes (ponderadas por viajes).
--
-- Se ejecutan en Snowsight, una por una (cursor en la consulta y Ctrl+Enter).
-- =====================================================================

USE ROLE BIGDATA_DEV;
USE WAREHOUSE BIGDATA_WH;
USE DATABASE BIGDATA;


-- R1. Cobertura: días y viajes por nivel de lluvia, y qué empresas hay.
SELECT NIVEL_LLUVIA,
       COUNT(DISTINCT FECHA) AS DIAS,
       SUM(VIAJES) AS VIAJES,
       SUM(IFF(EMPRESA = 'Uber', VIAJES, 0)) AS UBER,
       SUM(IFF(EMPRESA = 'Lyft', VIAJES, 0)) AS LYFT,
       SUM(IFF(EMPRESA NOT IN ('Uber', 'Lyft'), VIAJES, 0)) AS OTRAS
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
GROUP BY NIVEL_LLUVIA
ORDER BY DIAS DESC;

-- RESULTADO R1:
--   nivel        días   viajes         uber          lyft          otras
--   sin_lluvia    187   120 575 233    90 484 634    30 090 599    0
--   ligera        116    75 759 978    56 678 609    19 081 369    0
--   fuerte         63    42 986 318    31 869 034    11 117 284    0
-- INTERPRETACIÓN: 187 + 116 + 63 = 366 días y los viajes suman 239 321 529 (la cifra conciliada).
--   No hay días sin_dato ni viajes de otras empresas: el mercado es solo Uber y Lyft. Los 63 días
--   de lluvia fuerte bastan para comparar, así que los umbrales del contrato se mantienen.


-- R2. Participación de Uber y viajes por día, por nivel de lluvia (la cifra principal).
SELECT NIVEL_LLUVIA,
       COUNT(DISTINCT FECHA) AS DIAS,
       ROUND(100 * SUM(IFF(EMPRESA = 'Uber', VIAJES, 0)) / SUM(VIAJES), 2) AS UBER_PCT,
       ROUND(SUM(VIAJES) / COUNT(DISTINCT FECHA)) AS VIAJES_POR_DIA
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
WHERE EMPRESA IN ('Uber', 'Lyft')
GROUP BY NIVEL_LLUVIA
ORDER BY UBER_PCT;

-- RESULTADO R2:
--   nivel        días   uber_pct   viajes_por_día
--   fuerte         63     74,14         682 323
--   ligera        116     74,81         653 103
--   sin_lluvia    187     75,04         644 787
-- INTERPRETACIÓN: la participación de Uber baja de forma gradual con la lluvia (75,04 → 74,81 →
--   74,14): −0,91 puntos entre sin lluvia y lluvia fuerte (exacto −0,9065, calculado sobre los
--   viajes y no restando los porcentajes redondeados), menos que el umbral de 1 punto del
--   contrato y en sentido contrario a la hipótesis. La demanda sube con la lluvia (+5,8 % de
--   viajes por día en lluvia fuerte) y crecen las dos empresas: Uber +4,5 % por día (483 875 →
--   505 858) y Lyft +9,7 % (160 912 → 176 465). Uber gana viajes pero pierde participación,
--   porque Lyft crece el doble en proporción (con R1: viajes de cada empresa / días del nivel).


-- R3. Zonas donde Uber supera el 70 % de los viajes, por nivel de lluvia.
--     Elegible: al menos 100 viajes Uber + Lyft en la zona y el nivel (umbral del Taller 1).
--     Predominio: estrictamente más del 70 %, sin redondear para decidir.
WITH zona_nivel AS (
    SELECT PU_LOCATION_ID, NIVEL_LLUVIA, SUM(VIAJES) AS TOTAL,
           SUM(IFF(EMPRESA = 'Uber', VIAJES, 0)) AS UBER
    FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
    WHERE EMPRESA IN ('Uber', 'Lyft')
    GROUP BY PU_LOCATION_ID, NIVEL_LLUVIA
)
SELECT NIVEL_LLUVIA,
       COUNT_IF(TOTAL >= 100) AS ZONAS_ELEGIBLES,
       COUNT_IF(TOTAL < 100) AS ZONAS_EXCLUIDAS,
       COUNT_IF(TOTAL >= 100 AND UBER > 0.70 * TOTAL) AS ZONAS_UBER_MAS_70,
       ROUND(100 * COUNT_IF(TOTAL >= 100 AND UBER > 0.70 * TOTAL)
             / NULLIF(COUNT_IF(TOTAL >= 100), 0), 2) AS PCT_ZONAS
FROM zona_nivel
GROUP BY NIVEL_LLUVIA
ORDER BY NIVEL_LLUVIA;

-- RESULTADO R3:
--   nivel        elegibles   excluidas   uber > 70 %   % de zonas
--   fuerte            257           5          237        92,22
--   ligera            259           3          243        93,82
--   sin_lluvia        259           3          244        94,21
-- INTERPRETACIÓN: con lluvia fuerte hay 7 zonas menos con predominio de Uber (244 → 237) y el
--   porcentaje de zonas baja de 94,21 % a 92,22 %. Las 3 a 5 zonas excluidas tienen menos de 100
--   viajes en el año en ese nivel (por ejemplo, el aeropuerto de Newark, EWR, con 3 a 9 viajes):
--   su participación no sería confiable.


-- R4. Participación de Uber por borough, con los tres niveles de lluvia lado a lado.
SELECT BOROUGH,
       ROUND(100 * SUM(IFF(NIVEL_LLUVIA = 'sin_lluvia' AND EMPRESA = 'Uber', VIAJES, 0))
                 / NULLIF(SUM(IFF(NIVEL_LLUVIA = 'sin_lluvia', VIAJES, 0)), 0), 2) AS UBER_SIN_LLUVIA,
       ROUND(100 * SUM(IFF(NIVEL_LLUVIA = 'ligera' AND EMPRESA = 'Uber', VIAJES, 0))
                 / NULLIF(SUM(IFF(NIVEL_LLUVIA = 'ligera', VIAJES, 0)), 0), 2) AS UBER_LIGERA,
       ROUND(100 * SUM(IFF(NIVEL_LLUVIA = 'fuerte' AND EMPRESA = 'Uber', VIAJES, 0))
                 / NULLIF(SUM(IFF(NIVEL_LLUVIA = 'fuerte', VIAJES, 0)), 0), 2) AS UBER_FUERTE,
       SUM(VIAJES) AS VIAJES_ANIO
FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
WHERE EMPRESA IN ('Uber', 'Lyft')
GROUP BY BOROUGH
ORDER BY VIAJES_ANIO DESC;

-- RESULTADO R4 (participación de Uber, %):
--   borough         sin lluvia   ligera   fuerte   fuerte − sin lluvia   viajes del año
--   Manhattan          74,90      74,73    74,16          −0,74            93 034 916
--   Brooklyn           73,95      73,72    73,01          −0,94            63 137 950
--   Queens             74,58      74,34    73,59          −0,99            50 057 997
--   Bronx              78,74      78,41    77,70          −1,04            29 557 492
--   Staten Island      73,77      73,28    72,07          −1,70             3 523 731
--   N/A                67,29      65,45    64,96          −2,33                 9 428
--   EWR               100,00     100,00   100,00           0,00                    15
-- INTERPRETACIÓN: en los cinco boroughs la participación de Uber baja de forma gradual con la
--   lluvia, entre −0,74 (Manhattan) y −1,70 puntos (Staten Island): el efecto de la respuesta no
--   viene de un solo borough, se repite en todos. El Bronx es el más concentrado en Uber con
--   cualquier lluvia (77,7 % a 78,7 %). N/A (zonas sin borough en el lookup de la TLC, 9 428
--   viajes) y EWR (aeropuerto de Newark, 15 viajes) tienen muy pocos viajes: no son significativos.


-- R5. La cifra de la respuesta en una sola fila: diferencia en puntos porcentuales y en zonas.
WITH participacion AS (
    SELECT NIVEL_LLUVIA,
           100 * SUM(IFF(EMPRESA = 'Uber', VIAJES, 0)) / SUM(VIAJES) AS UBER_PCT
    FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
    WHERE EMPRESA IN ('Uber', 'Lyft') AND NIVEL_LLUVIA IN ('sin_lluvia', 'fuerte')
    GROUP BY NIVEL_LLUVIA
),
zonas AS (
    SELECT NIVEL_LLUVIA,
           COUNT_IF(TOTAL >= 100 AND UBER > 0.70 * TOTAL) AS ZONAS_UBER_MAS_70
    FROM (
        SELECT PU_LOCATION_ID, NIVEL_LLUVIA, SUM(VIAJES) AS TOTAL,
               SUM(IFF(EMPRESA = 'Uber', VIAJES, 0)) AS UBER
        FROM BIGDATA.DEV.SINERGIA4_CONCENTRACION_LLUVIA
        WHERE EMPRESA IN ('Uber', 'Lyft') AND NIVEL_LLUVIA IN ('sin_lluvia', 'fuerte')
        GROUP BY PU_LOCATION_ID, NIVEL_LLUVIA
    )
    GROUP BY NIVEL_LLUVIA
)
SELECT
    ROUND(MAX(IFF(p.NIVEL_LLUVIA = 'sin_lluvia', p.UBER_PCT, NULL)), 2) AS UBER_SIN_LLUVIA_PCT,
    ROUND(MAX(IFF(p.NIVEL_LLUVIA = 'fuerte', p.UBER_PCT, NULL)), 2) AS UBER_LLUVIA_FUERTE_PCT,
    ROUND(MAX(IFF(p.NIVEL_LLUVIA = 'fuerte', p.UBER_PCT, NULL))
          - MAX(IFF(p.NIVEL_LLUVIA = 'sin_lluvia', p.UBER_PCT, NULL)), 2) AS DIFERENCIA_PP,
    MAX(IFF(z.NIVEL_LLUVIA = 'sin_lluvia', z.ZONAS_UBER_MAS_70, NULL)) AS ZONAS_SIN_LLUVIA,
    MAX(IFF(z.NIVEL_LLUVIA = 'fuerte', z.ZONAS_UBER_MAS_70, NULL)) AS ZONAS_LLUVIA_FUERTE
FROM participacion p
JOIN zonas z ON z.NIVEL_LLUVIA = p.NIVEL_LLUVIA;

-- RESULTADO R5: 75,04 · 74,14 · −0,91 · 244 · 237 (DIFERENCIA_PP se calcula con los
--   porcentajes sin redondear: −0,9065 → −0,91).
-- CONCLUSIÓN: la diferencia es negativa y menor a 1 punto, y las zonas con predominio de Uber no
--   aumentan: la hipótesis se contradice. Es una asociación, no una causa: los días de lluvia se
--   reparten distinto entre los meses y la estacionalidad puede influir.
