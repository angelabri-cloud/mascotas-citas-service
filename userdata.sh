#!/bin/bash
# User data para instancias Service (Amazon Linux 2023). Instala y arranca el servicio de citas.
# Requisitos:
#  - Salida a internet (NAT) para dnf, pip y git.
#  - Rol de instancia con ssm:GetParameter sobre /citas/db_password (SecureString).
#  - El security group de RDS permite 5432 desde el de Service.
set -euxo pipefail
exec > >(tee -a /var/log/citas-userdata.log) 2>&1

REPO="https://github.com/angelabri-cloud/mascotas-citas-service.git"
DB_HOST="database-1.cnm06uue0r88.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_USER="postgres"
DB_NAME="citas"
PARAM="/citas/db_password"
REGION="us-east-1"

dnf install -y git python3 python3-pip postgresql15

DB_PASS=$(aws ssm get-parameter --name "$PARAM" --with-decryption --region "$REGION" --query Parameter.Value --output text)
DB_PASS_ENC=$(python3 -c 'import sys,urllib.parse as u; print(u.quote(sys.argv[1], safe=""))' "$DB_PASS")

# Crear la base si no existe
export PGPASSWORD="$DB_PASS" PGSSLMODE=require
until psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d postgres -Atc "SELECT 1" >/dev/null 2>&1; do
  echo "Esperando a RDS..."; sleep 10
done
psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d postgres -Atc "SELECT 1 FROM pg_database WHERE datname='$DB_NAME'" | grep -q 1 \
  || psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d postgres -c "CREATE DATABASE $DB_NAME"
unset PGPASSWORD PGSSLMODE

mkdir -p /etc/citas
echo "DATABASE_URL=postgresql://$DB_USER:$DB_PASS_ENC@$DB_HOST:$DB_PORT/$DB_NAME?sslmode=require" > /etc/citas/citas.env
chmod 600 /etc/citas/citas.env

rm -rf /opt/citas-src
git clone --depth 1 "$REPO" /opt/citas-src
cd /opt/citas-src
./install.sh
