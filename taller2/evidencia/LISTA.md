# Evidencia · Propin AI · capturas de la cuenta del anfitrión

Capturas pendientes marcadas con [ ].

- [ ] 01_pr_ci_verde.png: cada PR fusionado con los 5 checks en verde (metadatos/dedup, gold, conciliación).
- [ ] 02_dag_pipeline_taxi_success.png: corrida de pipeline_taxi con las cuatro tareas en success (correr_bronze, correr_silver, correr_gold, cargar_snowflake).
- [ ] 03_dag_parametros.png: parámetros de la corrida con computo = glue_small, limite = todos, mes = 2024-01.
- [ ] 04_glue_job_terminado.png: job de Glue de la corrida en estado SUCCEEDED.
- [ ] 05_respuesta_r1.png: resultado de R1 en Snowsight.
- [ ] 06_respuesta_r2.png: resultado de R2 en Snowsight.
- [ ] 07_athena_A1_motivos.png: resultado de A1 en Athena.
- [ ] 08_athena_A2_A3_A5.png: resultados de A2, A3 y A5 en Athena.
- [ ] 09_snowflake_B1_B2.png: resultados de B1 y B2 en Snowsight.
- [ ] 10_athena_duplicados_antes.png: COUNT(*) frente a COUNT(DISTINCT _hash_fila), antes de deduplicar (PENDIENTE).
- [ ] 11_athena_duplicados_despues.png: lo mismo, después de deduplicar (PENDIENTE).
- [ ] 12_athena_reproceso.png: silver y gold sin crecer tras reprocesar (PENDIENTE).
- [ ] 13_costos_snowflake.png: resultado de la consulta de créditos de WAREHOUSE_METERING_HISTORY (PENDIENTE).
