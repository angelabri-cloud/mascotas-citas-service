#!/bin/bash
# User data para instancias Service (Amazon Linux 2023).
# Requiere un rol de instancia con ssm:GetParameter sobre /citas/database_url (SecureString)
# y salida a internet (NAT) para dnf, pip y git.
set -euxo pipefail
exec > >(tee -a /var/log/citas-userdata.log) 2>&1

REPO="https://github.com/angelabri-cloud/mascotas-citas-service.git"
PARAM="/citas/database_url"

dnf install -y git
TOKEN_REGION=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')
REGION=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN_REGION" http://169.254.169.254/latest/meta-data/placement/region)

mkdir -p /etc/citas
DB_URL=$(aws ssm get-parameter --name "$PARAM" --with-decryption --region "$REGION" --query Parameter.Value --output text)
echo "DATABASE_URL=$DB_URL" > /etc/citas/citas.env
chmod 600 /etc/citas/citas.env

rm -rf /opt/citas-src
git clone --depth 1 "$REPO" /opt/citas-src
cd /opt/citas-src
./install.sh
