#!/bin/sh
set -eu

cd "$(dirname "$0")"

if [ -x /usr/local/bin/acr-login.sh ]; then
  /usr/local/bin/acr-login.sh
fi

docker compose pull
docker compose up -d --remove-orphans
docker compose ps