#!/usr/bin/env bash
# Instala nginx + servicio REST en las instancias "Service" (Amazon Linux 2023). Ejecutar con sudo
# desde la carpeta service/. Requiere /etc/citas/citas.env con DATABASE_URL (ver citas.env.example).
set -euo pipefail

dnf install -y nginx python3 python3-pip postgresql15
id citas &>/dev/null || useradd --system --home /opt/citas --shell /sbin/nologin citas
mkdir -p /opt/citas /etc/citas
cp app.py requirements.txt schema.sql /opt/citas/
[ -f /etc/citas/citas.env ] || { cp citas.env.example /etc/citas/citas.env; echo "Edite /etc/citas/citas.env y vuelva a ejecutar"; exit 1; }
chmod 600 /etc/citas/citas.env; chown citas /etc/citas/citas.env

python3 -m venv /opt/citas/venv
/opt/citas/venv/bin/pip install -r /opt/citas/requirements.txt
chown -R citas /opt/citas

set -a; . /etc/citas/citas.env; set +a
psql "$DATABASE_URL" -f schema.sql

cp citas.service /etc/systemd/system/citas.service
cp nginx-service.conf /etc/nginx/conf.d/citas.conf
rm -f /etc/nginx/conf.d/default.conf
systemctl daemon-reload
systemctl enable --now citas nginx
systemctl reload nginx
echo "Servicio listo: curl http://localhost/health"
