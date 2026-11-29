# Evidencia · Propin AI · capturas de la cuenta del anfitrión

Numeración igual a conciliacion.sql y respuesta.sql.

- [  ] 01_pr_ci_verde.png: cada PR fusionado con los 5 checks en verde (metadatos/dedup, gold, conciliación).
- [ OK ] 02_dag_pipeline_taxi_success.png: corrida de pipeline_taxi con las cuatro tareas en success (correr_bronze, correr_silver, correr_gold, cargar_snowflake).
- [ OK ] 03_dag_parametros.png: parámetros de la corrida con computo = glue_small, limite = todos, mes = 2024-01.
- [ OK ] 04_glue_job_terminado.png: job de Glue de la corrida en estado SUCCEEDED.
- [ OK ] 05_respuesta_r1.png: resultado de R1 en Snowsight.
- [ OK ] 06_respuesta_r2.png: resultado de R2 en Snowsight.
- [ OK ] 07_athena_A1_motivos.png: resultado de A1 en Athena.
- [ OK ] 08_athena_A2_silver.png: A2, filas de silver.
- [ OK ] 09_athena_A3_tablas_silver.png: A3, tablas de silver.
- [ OK ] 10a_athena_A4a_bronze.png: A4a, antes de deduplicar (bronze con dos lotes).
- [ OK ] 10b_athena_A4b_silver.png: A4b, después de deduplicar (silver con una fila por huella).
- [ OK ] 11_athena_A5_gold_casa.png: A5, silver contra gold de la casa.
- [ OK ] 12_snowflake_B1_gold_equipo.png: B1, gold del equipo.
- [ OK ] 13_snowflake_B2_control.png: B2, tabla de control.
- [ OK ] 14_airflow_conf_reproceso.png: configuración del reproceso (primera corrida de febrero).
- [ OK ] 14_athena_A4c_reproceso.png: A4c, viajes de gold contra filas de silver tras reprocesar.
- [ OK ] 15_costos_snowflake.png: créditos de WAREHOUSE_METERING_HISTORY para BIGDATA_WH, del 26 al 28 de noviembre (total y desglose diario).
- [ OK ] 16_costos_aws_glue.png: duración y DPU de la corrida de Glue.
- [ OK ] 17_costos_aws_cost_explorer.png: gasto de Glue, Athena y S3 en el periodo del 26 al 28 de noviembre.