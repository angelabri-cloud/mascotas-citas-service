import os
from contextlib import contextmanager

import psycopg2
from psycopg2.extras import RealDictCursor
from psycopg2.pool import ThreadedConnectionPool
from flask import Flask, jsonify, request

app = Flask(__name__)
pool = ThreadedConnectionPool(1, int(os.environ.get("DB_POOL_MAX", "10")), os.environ["DATABASE_URL"])

ESPECIES = {"perro", "gato", "ave", "roedor", "reptil", "otro"}
SERVICIOS = {"consulta", "vacunacion", "peluqueria", "bano", "desparasitacion"}
CAMPOS = ["nombre_dueno", "telefono", "nombre_mascota", "especie", "servicio", "fecha_hora", "notas"]
OBLIGATORIOS = CAMPOS[:6]


@contextmanager
def cursor():
    conn = pool.getconn()
    try:
        with conn, conn.cursor(cursor_factory=RealDictCursor) as cur:
            yield cur
    finally:
        pool.putconn(conn)


def validar(data, parcial=False):
    if not isinstance(data, dict):
        return "Cuerpo JSON invalido"
    if not parcial:
        faltan = [c for c in OBLIGATORIOS if not data.get(c)]
        if faltan:
            return "Campos obligatorios: " + ", ".join(faltan)
    if "especie" in data and data["especie"] not in ESPECIES:
        return "especie debe ser una de: " + ", ".join(sorted(ESPECIES))
    if "servicio" in data and data["servicio"] not in SERVICIOS:
        return "servicio debe ser uno de: " + ", ".join(sorted(SERVICIOS))
    return None


@app.get("/health")
def health():
    with cursor() as cur:
        cur.execute("SELECT 1")
    return jsonify(status="ok")


@app.get("/api/citas")
def listar():
    fecha = request.args.get("fecha")
    with cursor() as cur:
        if fecha:
            cur.execute("SELECT * FROM citas WHERE fecha_hora::date = %s ORDER BY fecha_hora", (fecha,))
        else:
            cur.execute("SELECT * FROM citas ORDER BY fecha_hora")
        return jsonify(cur.fetchall())


@app.get("/api/citas/<int:cid>")
def obtener(cid):
    with cursor() as cur:
        cur.execute("SELECT * FROM citas WHERE id = %s", (cid,))
        fila = cur.fetchone()
    return (jsonify(fila), 200) if fila else (jsonify(error="No encontrada"), 404)


@app.post("/api/citas")
def crear():
    data = request.get_json(silent=True)
    error = validar(data)
    if error:
        return jsonify(error=error), 400
    try:
        with cursor() as cur:
            cur.execute(
                "INSERT INTO citas (nombre_dueno, telefono, nombre_mascota, especie, servicio, fecha_hora, notas) "
                "VALUES (%s,%s,%s,%s,%s,%s,%s) RETURNING *",
                [data.get(c) for c in CAMPOS],
            )
            return jsonify(cur.fetchone()), 201
    except psycopg2.errors.UniqueViolation:
        return jsonify(error="Ya existe una cita en ese horario"), 409
    except psycopg2.errors.DatetimeFieldOverflow:
        return jsonify(error="fecha_hora invalida"), 400
    except psycopg2.errors.InvalidDatetimeFormat:
        return jsonify(error="fecha_hora invalida (use ISO 8601)"), 400


@app.put("/api/citas/<int:cid>")
def actualizar(cid):
    data = request.get_json(silent=True)
    error = validar(data, parcial=True)
    if error:
        return jsonify(error=error), 400
    campos = [c for c in CAMPOS + ["estado"] if c in data]
    if not campos:
        return jsonify(error="Nada que actualizar"), 400
    if "estado" in data and data["estado"] not in {"programada", "completada", "cancelada"}:
        return jsonify(error="estado invalido"), 400
    sets = ", ".join(f"{c} = %s" for c in campos)  # nombres tomados de lista fija, valores parametrizados
    try:
        with cursor() as cur:
            cur.execute(f"UPDATE citas SET {sets} WHERE id = %s RETURNING *", [data[c] for c in campos] + [cid])
            fila = cur.fetchone()
    except psycopg2.errors.UniqueViolation:
        return jsonify(error="Ya existe una cita en ese horario"), 409
    except (psycopg2.errors.DatetimeFieldOverflow, psycopg2.errors.InvalidDatetimeFormat):
        return jsonify(error="fecha_hora invalida"), 400
    return (jsonify(fila), 200) if fila else (jsonify(error="No encontrada"), 404)


@app.delete("/api/citas/<int:cid>")
def eliminar(cid):
    with cursor() as cur:
        cur.execute("DELETE FROM citas WHERE id = %s", (cid,))
        borrada = cur.rowcount
    return ("", 204) if borrada else (jsonify(error="No encontrada"), 404)
