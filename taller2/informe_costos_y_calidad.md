**Informe de costos y calidad de datos · Taller 2**  
**Parte 1. Costos**  
Solo cuenta el trabajo del taller: en AWS, del 26 al 28 de noviembre; en Snowflake, del 23 al 28. Las pruebas de las clases 7 y 8 quedan fuera.  
  
|  |  |  |  |  
| - | - | - | - |  
| **Recurso** |  **Fuente de la medición** |  **Uso** |  **Costo (USD)** |  
| AWS Glue, `glue_small` (2 workers) |  Historial de corridas de Glue |  45 jobs, 117,3 min, 3,911 DPU-h |  1,72 |  
| AWS Glue, `glue_medium` (4 workers) |  Historial de corridas de Glue |  3 jobs, 7,5 min, 0,498 DPU-h |  0,22 |  
| Amazon Athena |  Historial de consultas (`bigdata-wg`) |  84 consultas, 6,58 GB leídos |  0,03 |  
| Amazon S3 |  Cost Explorer |  Almacenamiento y lecturas del lake |  0,02 |  
| Airflow de dev (Code Editor, SageMaker) |  Cost Explorer |  Acumulado del periodo |  0,87 |  
| Airflow de prod (VM EC2, instancias) |  Cost Explorer |  Encendida por el Deploy tras el merge y apagada con `make airflow-off` |  0,11 |  
| Airflow, otros cargos de EC2 |  Cost Explorer |  Acumulado del periodo |  0,22 |  
| Otros (Secrets Manager, VPC) |  Cost Explorer |  Cargos fijos |  0,13 |  
| **Total AWS (con Glue medido)** |    |    |  **≈ 3,32** |  
| Snowflake, `BIGDATA_WH` X-Small |  Consulta C1 sobre `WAREHOUSE_METERING_HISTORY` |  Créditos por día (ver abajo) |  **3,2534 créditos** |  
  
   
- **Cargo neto de AWS: 0,00 USD.** Cost Explorer muestra que los créditos gratuitos cubrieron todo el consumo y que no hubo recargos. El cargo bruto del periodo fue de 1,88 USD (26 al 28 de noviembre: 0,20, 0,20 y 1,48).  
- **Glue: medido y facturado.** El costo medido por el historial de corridas (ejecución × workers, a 0,44 USD por DPU-hora en us-east-2) es 1,94 USD. Cost Explorer mostraba 0,54 USD al exportar la captura, porque sus datos de Glue llegan con retraso: los jobs posteriores a las 7:00 p. m. de Bogotá quedan el 29 de noviembre en hora UTC. Por eso el informe reporta la cifra medida y deja constancia de la facturada.  
- **Athena** sale del historial de consultas (USD 5 por TB leído, con un mínimo de 10 MB por consulta). Cost Explorer lo muestra en 0,00 USD por redondeo.  
- **Créditos de Snowflake por día.** 2026-11-23: 0,1489 · 2026-11-24: 0,3576 · 2026-11-28: 2,7470 · **Total: 3,2534 créditos.**  
- **El freno de Athena funcionó.** El workgroup `bigdata-wg` corta las consultas que leen más de 1 GB. Así se detuvieron las consultas que leían el hash de 20 millones de filas; las reescribimos para leer un mes a la vez y sin esa columna. Es un buen ejemplo de control de costo.  
- **Duración por mes en Airflow.** Con `glue_small` los meses tardaron entre 10:07 y 11:12 (promedio 10:35), y el año completo 2:05:34. Febrero, con `glue_medium`, tardó 9:12.  
- **¿Duplicar los workers redujo el tiempo a la mitad? No.** Con 4 workers febrero tardó un 13 % menos que el promedio con 2, y febrero tiene además 29 días. Una parte grande del tiempo es fija: el arranque de cada job de Glue (1 a 2 minutos por tarea) y la carga a Snowflake no se aceleran con más workers. Con unos 20 millones de filas por mes, 2 workers ya bastan. A cambio, el mes con 4 workers gastó 0,498 DPU-h, frente a unos 0,29 de un mes con 2.  
- **Qué configuración elegiríamos cada mes:** `glue_small`. Termina en unos 10 minutos, lejos del límite de 15 por tarea, y cuesta cerca de USD 0,13 de Glue por mes. `glue_medium` cuesta un 70 % más por solo un 13 % menos de tiempo.  
**Parte 2. Calidad de datos**  
**2.1 Conciliación entre capas**  
Las cifras cuadran en las cuatro capas, en los 12 meses, y la diferencia es **0** en cada cruce. El detalle mes por mes está en [`conciliacion.sql` y en](conciliacion.sql "conciliacion.sql") [`evidencia/conciliacion_athena_12_meses.csv`.](evidencia/conciliacion_athena_12_meses.csv "evidencia/conciliacion_athena_12_meses.csv")  
  
|  |  |  |  
| - | - | - |  
| **Cruce** |  **Cifra de 2024** |  **Diferencia** |  
| Bronze (Athena) |  239 470 448 filas |    |  
| − Descartes de silver (distancia, tarifa, duración) |  148 919 filas (0,06 %) |    |  
| = Silver (Athena) |  239 321 529 filas |  0 |  
| = Suma de viajes en gold del equipo (Athena) |  239 321 529 |  0 |  
| = Suma de viajes en Snowflake |  239 321 529 |  0 |  
  
   
  
|  |  |  |  |  |  
| - | - | - | - | - |  
| **Mes** |  **Bronce** |  **Descartes** |  **Silver = viajes de gold** |  **Filas de gold = filas en Snowflake** |  
| 2024-01 |  19 663 930 |  13 907 |  19 650 023 |  15 971 |  
| 2024-02 |  19 359 148 |  14 424 |  19 344 724 |  14 947 |  
| 2024-03 |  21 280 788 |  7 069 |  21 273 719 |  15 979 |  
| 2024-04 |  19 733 038 |  6 283 |  19 726 755 |  15 480 |  
| 2024-05 |  20 704 538 |  6 561 |  20 697 977 |  15 999 |  
| 2024-06 |  20 123 226 |  6 865 |  20 116 361 |  15 500 |  
| 2024-07 |  19 182 934 |  7 123 |  19 175 811 |  16 012 |  
| 2024-08 |  19 128 392 |  7 213 |  19 121 179 |  16 022 |  
| 2024-09 |  19 209 788 |  7 671 |  19 202 117 |  15 490 |  
| 2024-10 |  20 028 282 |  23 076 |  20 005 206 |  15 991 |  
| 2024-11 |  19 987 533 |  8 244 |  19 979 289 |  15 460 |  
| 2024-12 |  21 068 851 |  40 483 |  21 028 368 |  15 959 |  
| **Total** |  **239 470 448** |  **148 919** |  **239 321 529** |  **188 810** |  
  
   
- **Bronze → silver.** Cada fila descartada tiene un solo motivo, en el orden de los filtros de `silver.py`. En enero son 4 946 por distancia, 7 331 por tarifa y 1 630 por duración: **13 907**, la cifra del enunciado. Las filas válidas (19 650 023) son exactamente las de silver, así que `deduplicar` no quitó ninguna: el archivo de la TLC no trae viajes repetidos.  
- **Silver → gold.** La suma de `viajes` es igual a las filas de silver en cada mes. Clima (366 días) y zonas (265) tienen una sola copia, así que el cruce de `enriquecer` no multiplica.  
- **Gold → Snowflake.** La tabla de control (`BIGDATA.CONTROL_DEV.WATERMARK`) registra, en cada mes, las mismas filas escritas en gold y cargadas en Snowflake (188 810 en el año). El `LEIDAS` de gold es igual a las filas de silver. Ninguna combinación fecha-zona-empresa está repetida.  
- **Una nota técnica.** Las consultas de Athena van mes por mes y no leen `_hash_fila` de los viajes, porque el workgroup `bigdata-wg` corta cualquier consulta que lea más de 1 GB.  
**2.2 Calidad de datos: cómo aseguramos que no llegaran duplicados de silver a gold**  
**2.2.1 Qué hacen** `agregar_metadatos` **y** `deduplicar`  
- **`agregar_metadatos` (bronze)** agrega cinco columnas a cada fila: `_fecha_ingesta`, `_id_lote`, `_hash_fila`, `_fuente` y `_archivo_origen`. El `_hash_fila` se calcula **solo con las columnas originales**. Si incluyera el lote o la fecha de ingesta, dos lotes del mismo archivo darían huellas distintas y no se podrían reconocer las filas repetidas.  
- **`deduplicar` (silver)** deja **una fila por `_hash_fila`**. Entre las copias conserva la del **lote más reciente** (mayor `_fecha_ingesta` y luego `_id_lote`). Los datos de las copias son idénticos, así que el resultado es el mismo en cada corrida, y cada fila de silver dice de qué lote salió. Si una tabla llega sin `_hash_fila`, la función se detiene en vez de dejar pasar duplicados.  
- **Por qué se aplica a las tres tablas de silver, después de limpiar.** En el paso gold, `enriquecer` cruza los viajes con las zonas y el clima. Si cualquiera de las tres tuviera copias, el cruce multiplicaría los viajes. Por eso, si se deduplica antes del cruce, el cruce ya no puede inflar las cifras.  
**2.2.2 Evidencia antes y después (Athena y Snowflake,** `limite = 1000`**, enero)**  
  
|  |  |  |  |  |  
| - | - | - | - | - |  
| **Momento** |  **Lotes en bronze** |  **Silver: filas / hashes distintos** |  **Suma de viajes en gold** |  **Suma de viajes en Snowflake** |  
| Antes: `deduplicar` pendiente, reproceso |  2 |  2 000 / 1 000 |  8 000 |  8 000 |  
| Después: `deduplicar` escrito, reproceso |  3 |  1 000 / 1 000 |  1 000 |  1 000 |  
  
   
- En el **antes**, cada viaje está dos veces en silver, y gold suma **8 veces** la cifra real: 2 por los viajes, 2 por las zonas y 2 por el clima. La consulta de filas repetidas devuelve cada hash con `veces = 2`.  
- En el **después**, la misma consulta sale vacía, y silver, gold y Snowflake suman exactamente los 1 000 viajes.  
- Consultas: `SELECT COUNT(*), COUNT(DISTINCT _hash_fila) FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '2024-01'`, la búsqueda de `_hash_fila` con `COUNT(*) > 1`, los lotes de bronze por `_id_lote` y la suma de `viajes` en gold y en Snowflake. Capturas en [`evidencia/03_antes_deduplicar` y](evidencia/03_antes_deduplicar/ "evidencia/03_antes_deduplicar/") [`evidencia/04_despues_deduplicar`.](evidencia/04_despues_deduplicar/ "evidencia/04_despues_deduplicar/")  
**2.2.3 Qué pasó al reprocesar**  
Se corrió enero otra vez con `reprocesar` marcado. Bronze creó un **cuarto lote**, como en cada reproceso, pero silver siguió en **1 000 filas y 1 000 hashes**, y gold y Snowflake en **1 000 viajes**. Silver no hereda el lote nuevo: el pipeline es idempotente. Capturas en [`evidencia/05_reprocesamiento`.](evidencia/05_reprocesamiento/ "evidencia/05_reprocesamiento/")  
**2.2.4 Advertencia: contar filas de gold no detecta duplicados**  
Antes y después, nuestra tabla de gold tuvo **las mismas 304 filas**, porque gold agrupa por fecha, zona y empresa. Lo que se infló fue la columna `viajes` (8 000 contra 1 000). Por eso siempre se compara la **suma de viajes** con las filas de silver, nunca el número de filas de gold.  
**2.2.5 Reglas de calidad y lo que detectaron (2024 completo)**  
  
|  |  |  
| - | - |  
| **Regla (silver, `limpiar_viajes`)** |  **Filas descartadas en 2024** |  
| Fecha de recogida no nula |  0 (el dato venía bien) |  
| Zona de recogida no nula |  0 (el dato venía bien) |  
| Distancia mayor que 0 y menor que 100 millas |  55 214 (entre 3 950 y 5 302 por mes) |  
| Tarifa base mayor que 0 |  74 818 (entre 368 y 33 875 por mes) |  
| Duración entre 1 y 180 minutos |  18 887 (entre 1 332 y 1 921 por mes) |  
| Recogida dentro del mes procesado |  0 (el dato venía bien) |  
| **Total** |  **148 919 (0,06 % de bronze)** |  
| `deduplicar` (filas con `_hash_fila` repetido) |  0 en el año completo (bronze tiene un lote por mes y la fuente no trae repetidos) |  
| Reglas propias de gold |  `nivel_lluvia = 'sin_dato'` si falta el clima del día: 0 días. Zona sin borough en el lookup → `Desconocido`: 0 viajes |  
  
   
Octubre (23 076) y diciembre (40 483) tienen más descartes que el resto de los meses (6 000 a 14 000). **Los explica una sola regla, la de tarifa**: viajes con `base_passenger_fare` en 0 o negativa, que pasan de unos 400 a 2 400 por mes a **17 218 en octubre y 33 875 en diciembre**. Enero (7 331) y febrero (8 588) también están por encima de lo normal. Las reglas de distancia y duración descartan casi lo mismo cada mes. No investigamos la causa en la fuente: pueden ser ajustes, reembolsos o viajes sin cobro. En cualquier caso son menos del 0,2 % de los viajes de esos meses y no cambian la respuesta.  
