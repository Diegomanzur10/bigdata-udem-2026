"""Conciliación bronze -> silver -> gold en Athena, mes por mes, para los 12 meses de 2024.

Equipo sinergia4 · Taller 2. Corre en la terminal del Code Editor de la anfitriona:

    cd ~/bigdata
    .venv/bin/python taller2/conciliacion_athena_12_meses.py

Por qué un script y no una sola consulta: el workgroup bigdata-wg corta cualquier consulta que
lea más de 1 GB. Cada consulta de este archivo lee UN mes (unos 190 MB la de descartes) y no
toca la columna _hash_fila de viajes, que es la que pesa. Son las mismas consultas A1a, A2a,
A2b y A3 de taller2/conciliacion.sql, con el mes como parámetro.

Escribe el resultado en pantalla y en taller2/evidencia/conciliacion_athena_12_meses.csv.
"""

import csv
import time
from pathlib import Path

import boto3

MESES = [f"2024-{m:02d}" for m in range(1, 13)]
GOLD = "bigdata_lake.dev_gold_sinergia4_concentracion_lluvia"
athena = boto3.client("athena", region_name="us-east-2")


def consultar(sql: str) -> dict:
    """Ejecuta una consulta en Athena y devuelve su única fila como {columna: valor}."""
    qid = athena.start_query_execution(QueryString=sql, WorkGroup="bigdata-wg")["QueryExecutionId"]
    while True:
        estado = athena.get_query_execution(QueryExecutionId=qid)["QueryExecution"]["Status"]
        if estado["State"] in ("SUCCEEDED", "FAILED", "CANCELLED"):
            break
        time.sleep(1)
    if estado["State"] != "SUCCEEDED":
        raise RuntimeError(f"{estado['State']}: {estado.get('StateChangeReason', '')}\n{sql}")
    filas = athena.get_query_results(QueryExecutionId=qid)["ResultSet"]["Rows"]
    nombres = [c["VarCharValue"] for c in filas[0]["Data"]]
    valores = [c.get("VarCharValue") for c in filas[1]["Data"]]
    return {
        n: int(v) if v is not None and v.lstrip("-").isdigit() else v
        for n, v in zip(nombres, valores, strict=True)
    }


def siguiente_mes(mes: str) -> str:
    anio, m = int(mes[:4]), int(mes[5:])
    return f"{anio + m // 12}-{m % 12 + 1:02d}"


def conciliar(mes: str) -> dict:
    fin = siguiente_mes(mes)
    # A1a. Bronze -> silver: cada fila descartada recibe SOLO el primer motivo que cumple, en el
    #      mismo orden de los filtros de silver.py (limpiar_viajes).
    a1 = consultar(f"""
        WITH clasificado AS (
            SELECT CASE
                WHEN pickup_datetime IS NULL THEN 'fecha_nula'
                WHEN pulocationid IS NULL THEN 'ubicacion_nula'
                WHEN trip_miles IS NULL OR NOT (trip_miles > 0 AND trip_miles < 100)
                    THEN 'distancia'
                WHEN base_passenger_fare IS NULL OR NOT (base_passenger_fare > 0) THEN 'tarifa'
                WHEN trip_time IS NULL OR NOT (trip_time / 60.0 BETWEEN 1 AND 180) THEN 'duracion'
                WHEN pickup_datetime <  TIMESTAMP '{mes}-01 00:00:00'
                  OR pickup_datetime >= TIMESTAMP '{fin}-01 00:00:00' THEN 'fuera_mes'
                ELSE 'valida' END AS motivo
            FROM bigdata_lake.dev_bronze_fhvhv WHERE mes = '{mes}'
        )
        SELECT COUNT(*) AS filas_bronze,
               COUNT_IF(motivo = 'fecha_nula') AS desc_fecha_nula,
               COUNT_IF(motivo = 'ubicacion_nula') AS desc_ubicacion,
               COUNT_IF(motivo = 'distancia') AS desc_distancia,
               COUNT_IF(motivo = 'tarifa') AS desc_tarifa,
               COUNT_IF(motivo = 'duracion') AS desc_duracion,
               COUNT_IF(motivo = 'fuera_mes') AS desc_fuera_mes,
               COUNT_IF(motivo <> 'valida') AS descartes_totales,
               COUNT_IF(motivo = 'valida') AS validas
        FROM clasificado""")
    # A2a. Silver de viajes: filas, lotes y filas sin metadatos (sin leer _hash_fila).
    a2 = consultar(f"""
        SELECT COUNT(*) AS filas_silver, COUNT(DISTINCT _id_lote) AS lotes_silver,
               COUNT(*) - COUNT(_fecha_ingesta) AS filas_sin_metadatos
        FROM bigdata_lake.dev_silver_fhvhv WHERE mes = '{mes}'""")
    # A2b. Clima del mes: una fila por día, sin repetidos.
    clima = consultar(f"""
        SELECT COUNT(*) AS dias_clima, COUNT(DISTINCT _hash_fila) AS hashes_clima
        FROM bigdata_lake.dev_silver_clima WHERE mes = '{mes}'""")
    # A3. Silver -> gold del equipo: la suma de viajes debe ser igual a las filas de silver.
    a3 = consultar(f"""
        SELECT COUNT(*) AS filas_gold, SUM(viajes) AS viajes_gold
        FROM {GOLD} WHERE mes = '{mes}'""")
    fila = {"mes": mes, **a1, **a2, **clima, **a3}
    fila["dif_bronze_silver"] = fila["validas"] - fila["filas_silver"]
    fila["dif_silver_gold"] = fila["viajes_gold"] - fila["filas_silver"]
    return fila


def main() -> None:
    resultados = []
    for mes in MESES:
        fila = conciliar(mes)
        resultados.append(fila)
        print(
            f"{mes}  bronze={fila['filas_bronze']:>11,}  descartes={fila['descartes_totales']:>7,}"
            f"  silver={fila['filas_silver']:>11,}  gold_viajes={fila['viajes_gold']:>11,}"
            f"  dif_b_s={fila['dif_bronze_silver']}  dif_s_g={fila['dif_silver_gold']}"
            f"  lotes={fila['lotes_silver']}  clima={fila['dias_clima']}/{fila['hashes_clima']}"
        )

    total = {"mes": "TOTAL 2024"}
    for clave in resultados[0]:
        if clave != "mes" and all(isinstance(f[clave], int) for f in resultados):
            total[clave] = sum(f[clave] for f in resultados)
    resultados.append(total)
    print(
        f"TOTAL    bronze={total['filas_bronze']:>11,}  descartes={total['descartes_totales']:>7,}"
        f"  silver={total['filas_silver']:>11,}  gold_viajes={total['viajes_gold']:>11,}"
        f"  dif_b_s={total['dif_bronze_silver']}  dif_s_g={total['dif_silver_gold']}"
    )

    salida = Path(__file__).resolve().parent / "evidencia" / "conciliacion_athena_12_meses.csv"
    salida.parent.mkdir(parents=True, exist_ok=True)
    with salida.open("w", newline="") as f:
        escritor = csv.DictWriter(f, fieldnames=list(resultados[0]))
        escritor.writeheader()
        escritor.writerows(resultados)
    print(f"\nGuardado en {salida}")


if __name__ == "__main__":
    main()
