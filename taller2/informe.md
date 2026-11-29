# Informe · Taller 2 · Propin AI

**Equipo:** Valentina Restrepo Arboleda (anfitriona) y Andrés Fernando Molina Orozco · **Datos:** viajes FHVHV de NYC, enero de 2024 · **Entorno de evidencia:** dev, cuenta de la anfitriona

## 1. Consideraciones

### 1.1 Origen de la pregunta e hipótesis

En el Taller 1 el equipo trabajó el **caso A, competencia entre plataformas**, cuya pregunta guía era: *¿hay concentración en el mercado de viajes por zona y cómo evoluciona?* Para el Taller 2, que pide una pregunta propia sobre la lluvia y los viajes de NYC, el equipo decidió no repetir esa pregunta, sino partir de ella y responder una nueva que une la concentración del mercado con el efecto de la lluvia sobre la propina. La pregunta y la hipótesis, tal como quedaron en el contrato, son:

> **Pregunta:** En enero de 2024, ¿el aumento de la propina en los días con lluvia, en los viajes de Uber o de Lyft, es mayor en las zonas de NYC donde esa plataforma concentra más del 70 % de los viajes que en las zonas donde ninguna de las dos supera ese umbral?

> **Hipótesis:** En los viajes de cada plataforma, la propina como porcentaje de la tarifa sube los días con lluvia en los dos grupos de zonas, pero sube más en las zonas que esa plataforma domina, porque en una zona dominada el pasajero prefiere el servicio de esa plataforma y, cuando llueve, está dispuesto a dar más propina para que le llegue un carro de esa plataforma en concreto. La hipótesis es falsa si el aumento en las zonas dominadas no supera al de las no dominadas en al menos 0,5 puntos porcentuales, o si la propina no sube con la lluvia.

La respuesta se presenta en la **sección 2, Hallazgos**.

### 1.2 Meses procesados y prueba de duplicados con febrero de 2024

Se procesaron **dos meses**: **enero de 2024 completo** (19,66 millones de viajes en bronze), del que salen la respuesta y la conciliación, y **febrero de 2024 con `limite = 1000`**, solo para la prueba de duplicados. Esa prueba (antes y después de `deduplicar`) y la de reproceso sin crecimiento se hicieron en febrero, con dos corridas (la segunda con `reprocesar`), por dos razones:

- **El límite de Athena:** con enero completo, `COUNT(DISTINCT _hash_fila)` lee unos 1,26 GB (una huella SHA-256 de 64 caracteres por cada una de las 19,65 millones de filas) y supera el límite de 1 GB por consulta del workgroup `bigdata-wg`. Con 1 000 viajes la misma consulta lee unos pocos kilobytes. El README del taller permite hacer este ejercicio con `limite = 1000`, y así se hizo en la clase 7.
- **No alterar enero:** reprocesar enero para crear duplicados habría mezclado la prueba con los datos de los que sale la respuesta. Usar otro mes deja intactas las cifras de enero.

El mecanismo que se prueba (`agregar_metadatos` y `deduplicar`) es el mismo para cualquier mes y cualquier tamaño de muestra. Por eso el resultado en febrero vale para enero. El cambio está anotado en la sección 9 del contrato, y los resultados en el bloque A4 de `conciliacion.sql` y en la sección 5 de este informe.

### 1.3 Limitación en la medición de costos

Cost Explorer tarda hasta 24 horas en reflejar el consumo, así que el detalle de costos por día de las corridas más recientes del taller todavía no estaba disponible al cerrar este informe. Por eso, el costo de AWS se tomó de la consola de Glue (duración de cada job) y del historial de uso del crédito en **Billing and Cost Management**, en la cuenta de la anfitriona. El consumo por servicio tiene dos limitaciones: agrupa todo el consumo de noviembre de 2026 (clases, pruebas y corridas del taller), no solo la corrida de evidencia, y la cuenta tiene un crédito promocional de AWS, por lo que el total facturado aparece en 0,00 USD aunque los servicios sí registren costo. Las cifras se presentan en la **sección 4**.

## 2. Hallazgos

**Definiciones:**
- **Zona dominada:** zona de recogida donde una sola plataforma (Uber o Lyft) hace más del 70 % de los viajes de enero de 2024.
- **Zona sin dueño:** zona donde ninguna de las dos plataformas supera el 70 % de los viajes; es decir, el mercado está repartido entre ambas. Es el grupo de comparación («no dominadas» en el contrato).
- En los dos casos solo se evalúan zonas con 1 000 o más viajes en el mes, para que la cuota no salga de unos pocos viajes.

**Respuesta: no.** La lluvia casi no mueve la propina, y la concentración del mercado no cambia ese efecto. La hipótesis exigía una diferencia de al menos 0,5 puntos porcentuales a favor de las zonas dominadas, y ninguna empresa la alcanza.

| Empresa | Aumento con lluvia en sus zonas dominadas | Aumento con lluvia en zonas sin dueño | Diferencia | Hipótesis |
|---|---|---|---|---|
| Uber | +0,207 pp (4,076 % → 4,282 %) | +0,106 pp (4,166 % → 4,272 %) | **+0,101 pp** | No se sostiene |
| Lyft | −0,336 pp (1,576 % → 1,240 %) | +0,150 pp (5,301 % → 5,451 %) | **−0,486 pp** | No se sostiene |

*Porcentaje de propina = suma de propinas / suma de tarifas base (suma sobre suma). Zonas con 1 000 o más viajes en el mes. Fuente: `respuesta.sql` (R1 y R2) sobre `BIGDATA.DEV.PROPIN_AI_PROPINA_LLUVIA_ZONA` (evidencias 05 y 06).*

**Conclusiones de los resultados:**
- **Uber:** cuando llueve, la propina sube apenas una décima de punto más en las zonas que domina que en las zonas sin dueño. Es una diferencia demasiado pequeña para justificar campañas distintas por zona.
- **Lyft:** su cifra **no es concluyente**. Las zonas que domina suman solo **2 670 viajes** en el mes, frente a 813 098 en las zonas sin dueño. Con tan pocos viajes, el porcentaje se mueve mucho por azar.
- **Tamaño de la muestra:** el mes tuvo **18 días con lluvia y 13 secos**. Es un solo mes: los resultados muestran una tendencia, no una regla.
- **Para el negocio (operaciones y mercadeo):** los datos no dan razones para diferenciar incentivos de días de lluvia según la concentración de la zona. Si se quiere actuar por lluvia, conviene hacerlo de forma uniforme y revisarlo con más meses.

## 3. Conciliación entre capas

Todas las cifras cuadran exactamente. El detalle, con consultas, resultados e interpretación, está en `conciliacion.sql`.

| Cruce | Cifras | Resultado |
|---|---|---|
| Bronze → silver | 19 663 930 en bronze − 13 907 descartes = 19 650 023 en silver | ✅ (A1, A2) |
| Silver → gold del equipo | 19 650 023 filas de silver = `SUM(VIAJES)` de gold | ✅ (A2, B1) |
| Gold → Snowflake | Gold escribió 15 909 filas y Snowflake cargó 15 909 filas | ✅ (B2) |

**Validación externa:** las 15 909 filas y los 19 650 023 viajes son **exactamente las cifras de enero del Taller 1**. Eso confirma el grano (una fila por fecha, zona y empresa): ni `DIA_LLUVIA` ni `BOROUGH` agregan filas.

## 4. Costo

Todas las cifras son de la cuenta de la anfitriona. Glue cobra USD 0,44 por DPU-hora; cada corrida con `glue_small` usa 2 workers G.1X (2 DPU, Glue 5.0).

### 4.1 AWS Glue por corrida

| Corrida | Job | Duración | DPU-horas | Costo |
|---|---|---|---|---|
| **Enero completo** (`limite = todos`, 19,66 M viajes) | bronze | 4 min 2 s | 0,134 | USD 0,059 |
| | silver | 4 min 33 s | 0,152 | USD 0,067 |
| | gold | 1 min 45 s | 0,058 | USD 0,026 |
| | **Total** | **10 min 20 s** | **0,344** | **USD 0,152** |
| **Febrero, 1.ª corrida** (`limite = 1000`) | bronze · silver · gold | 1 min 35 s · 1 min 36 s · 1 min 20 s = **4 min 31 s** | 0,151 | **USD 0,066** |
| **Febrero, 2.ª corrida** (`limite = 1000`, `reprocesar`) | bronze · silver · gold | 1 min 56 s · 1 min 44 s · 1 min 25 s = **5 min 5 s** | 0,169 | **USD 0,075** |

*Duraciones tomadas de la consola de Glue (job `bigdata-small`, evidencia 16). DPU-horas = 2 DPU × duración; costo = DPU-horas × USD 0,44. El DAG de enero completo duró 12 min 11 s en Airflow: la diferencia con los 10 min 20 s de Glue es la espera entre tareas y la carga a Snowflake, que no usa Glue.*

### 4.2 Snowflake

| Warehouse | Periodo | Créditos |
|---|---|---|
| `BIGDATA_WH` (X-Small) | 26 al 28 de noviembre de 2026 | **0,6538** |

*Consulta `WAREHOUSE_METERING_HISTORY` con el rol `ACCOUNTADMIN` (evidencia 15). Un warehouse X-Small consume 1 crédito por hora encendido, así que 0,6538 créditos equivalen a unos 39 minutos de cómputo: la carga del pipeline, la conciliación, la respuesta y las pruebas.*

### 4.3 Consumo de AWS en noviembre de 2026, por servicio

| Servicio | Costo |
|---|---|
| Amazon SageMaker (Code Editor) | USD 4,14 |
| AWS Glue | USD 0,36 |
| AWS Secrets Manager | USD 0,31 |
| Amazon S3 | USD 0,11 |
| Amazon Athena | USD 0,01 |
| **Total** | **USD 4,93** |

*Historial de uso del crédito promocional (evidencia 17). Incluye todo el mes (clases, pruebas y taller), no solo la corrida de evidencia. El crédito lo cubre todo, por eso el total facturado es 0,00 USD. El panel de costos mostraba USD 4,52 porque todavía no reflejaba el último día (ver consideración 1.3).*

### 4.4 Comparación de configuración y conclusiones

- **`glue_medium` no se corrió.** La comparación se hizo entre volúmenes con la misma configuración: un job con 1 000 viajes tarda entre 1 min 20 s y 1 min 56 s, y con el mes completo (19,66 M viajes) entre 1 min 45 s y 4 min 33 s. Es decir, **cerca de 1,5 minutos de cada job son un costo fijo** (arrancar los workers y Spark), que no baja con más workers.
- **Duplicar los workers no reduciría el tiempo a la mitad.** Con 4 workers solo podría acortarse la parte variable, unos 2,5 a 3 minutos en bronze y silver, mientras que el costo por minuto se duplica. Para un mes, `glue_medium` costaría más por un ahorro de pocos minutos.
- **Procesar un mes completo cuesta unos USD 0,15 en Glue**, y el job más largo (silver, 4 min 33 s) queda lejos del tiempo límite de 10 minutos de `glue_small`.
- **El mayor gasto no es el procesamiento, sino el Code Editor encendido:** SageMaker representa el 84 % del consumo del mes (USD 4,14 de 4,93), frente al 7 % de Glue. La forma más efectiva de controlar el costo es apagar el Code Editor y Airflow al terminar cada sesión.

**Configuración elegida para correr cada mes:** **`glue_small`**, porque procesa un mes completo en unos 10 minutos de Glue por USD 0,15, sin acercarse al tiempo límite, y porque buena parte del tiempo es fijo, así que más workers costarían más sin reducir el tiempo a la mitad.

## 5. Calidad de datos y control de duplicados

**1. Qué hace `deduplicar` y por qué en ese orden.** `agregar_metadatos` (bronze) calcula `_hash_fila`, un SHA-256 de las columnas originales de cada fila: el mismo viaje tiene la misma huella aunque entre en lotes distintos. `deduplicar` (silver) deja **una fila por `_hash_fila`**. Como dos filas con la misma huella son idénticas en sus columnas originales, no importa cuál se conserva. La casa la aplica a las tres tablas de silver (viajes, clima y zonas) después de limpiarlas, porque silver lee **todos los lotes** de bronze del mes. Si clima o zonas quedaran repetidas, el cruce de `enriquecer` (en el paso gold) multiplicaría cada viaje.

**2. Evidencia antes y después (Athena).** Con febrero de 2024 como mes de laboratorio (ver consideración 1.2): dos corridas con `limite = 1000`, la segunda con `reprocesar`, para crear duplicados a propósito.

| Consulta | Resultado | Lectura |
|---|---|---|
| A4a · bronze (antes) | 2 000 filas · 1 000 huellas · 2 lotes | Cada viaje entró dos veces |
| A4b · silver (después) | 1 000 filas · 1 000 huellas | `deduplicar` eliminó las 1 000 copias |
| A4c · gold frente a silver | 1 000 viajes = 1 000 filas | Gold cuenta cada viaje una sola vez |

En enero, con un solo lote, silver tiene 19 650 023 filas, igual a los viajes válidos de bronze (A1, A2), y la relación entre gold y silver es 1 (A5, B1).

**3. Reprocesar un mes.** Al reprocesar febrero, bronze creó un lote nuevo (de 1 a 2 lotes), pero **silver y gold no crecieron**: siguieron en 1 000 filas y 1 000 viajes (A4b, A4c). La prueba de que `deduplicar` funciona es que silver no hereda el lote repetido. Sin deduplicar, las tres tablas de silver (viajes, zonas y clima) quedarían duplicadas y el cruce de `enriquecer` multiplicaría cada viaje 2 × 2 × 2: silver tendría 2 000 filas y gold sumaría 8 000 viajes (×8 la cifra limpia, ×4 las filas de silver).

**4. Advertencia.** Gold agrupa, así que con duplicados **tiene el mismo número de filas**: lo que se infla es la columna `viajes`. Por eso se compara la **suma de `viajes`** contra las filas de silver, y no el número de filas de gold.

**5. Otras reglas de calidad y lo que detectaron.**

| Regla | Dónde | Qué detectó en enero |
|---|---|---|
| Distancia entre 0 y 100 millas | `limpiar_viajes` | 4 946 viajes descartados |
| Tarifa base mayor a 0 | `limpiar_viajes` | 7 331 descartados |
| Duración entre 1 y 180 minutos | `limpiar_viajes` | 1 630 descartados |
| Recogida y zona de recogida no nulas | `limpiar_viajes` | 0: el dato venía completo |
| Recogida dentro del mes | `limpiar_viajes` | 0 |
| Tablas de referencia con un solo lote | silver | clima 31 días y zonas 265, sin repeticiones (A3) |

**Limitación conocida:** silver convierte la propina nula en 0, así que no se distingue «sin propina» de «dato faltante». Esto podría subestimar el porcentaje de viajes con propina, pero no cambia la suma de propinas, que es la que usa la respuesta.
