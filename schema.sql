CREATE TABLE IF NOT EXISTS citas (
    id             SERIAL PRIMARY KEY,
    nombre_dueno   VARCHAR(120) NOT NULL,
    telefono       VARCHAR(30)  NOT NULL,
    nombre_mascota VARCHAR(80)  NOT NULL,
    especie        VARCHAR(20)  NOT NULL,
    servicio       VARCHAR(30)  NOT NULL,
    fecha_hora     TIMESTAMPTZ  NOT NULL,
    notas          TEXT,
    estado         VARCHAR(20)  NOT NULL DEFAULT 'programada',
    creada_en      TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS citas_horario_unico
    ON citas (fecha_hora) WHERE estado <> 'cancelada';
