# Conciliación · enero de 2024 · Propin AI

Equipo: Propin AI · Anfitrión: Valentina Restrepo Arboleda
Corrida: `pipeline_taxi`, `computo = glue_small`, `limite = todos`, `mes = 2024-01`, sin reprocesar, después del reset de dev.

Cadena (contrato, sección 6): bronze menos descartes de silver, por tipo, igual a silver; silver igual a `SUM(VIAJES)` de gold y de Snowflake.

## 1. Bronze → silver (Athena)

| Motivo de descarte | Filas |
|---|---|
| distancia (fuera de 0 a 100 mi) | 4 946 |
| duración (fuera de 1 a 180 min) | 1 630 |
| tarifa (no mayor a 0) | 7 331 |
| **Total descartado** | **13 907** |
| válido | 19 650 023 |
| **Total bronze** | **19 663 930** |

13 907 + 19 650 023 = 19 663 930. Cada viaje cae en un solo motivo. No hay viajes sin recogida ni sin ubicación.

Silver `fhvhv` = 19 650 023 = válido. **Cumple.**

## 2. Silver: un solo lote (Athena)

| Tabla | Filas | Esperado con un lote |
|---|---|---|
| fhvhv | 19 650 023 | igual a válido |
| clima | 31 | 31 |
| taxi_zones | 265 | 265 |

**Cumple.**

## 3. Silver → gold (Athena y Snowflake)

- Gold de la casa (`tarifa_por_milla_barrio`, referencia del curso): SUM(viajes) = 19 650 023 = filas de silver. Relación 1.0.
- Gold del equipo (`propin_ai_propina_lluvia_zona`), en Snowflake: SUM(VIAJES) = 19 650 023 = filas de silver. 15 909 filas. 31 días.

**Cumple.**

## 4. Gold → Snowflake (tabla de control, consulta 2b)

| CAPA | FILAS | LEIDAS |
|---|---|---|
| gold | 15 909 | 19 650 023 |
| snowflake | 15 909 | 15 909 |

Gold leyó las 19 650 023 filas de silver y escribió 15 909. Snowflake cargó las 15 909 filas que escribió gold. **Cumple.**

## 5. Duplicados (contrato, sección 5)

- Silver `COUNT(*)` = 19 650 023.
- `COUNT(DISTINCT _hash_fila)`: Supera el límite de 1 GB de bytes escaneados del workgroup `bigdata-wg`. Pendiente.

## Resumen

| Cruce | Estado |
|---|---|
| Bronze → silver (descartes por tipo) | Cumple |
| Silver: un solo lote | Cumple |
| Silver → gold (casa y equipo) | Cumple |
| Gold → Snowflake | Cumple |
| Silver sin duplicados (hash) | Pendiente (límite de bytes) |
