#!/bin/bash

set -e

BACKUP_DIR="./backups"

if [ -z "$1" ]; then
  echo "Usage: sudo ./scripts/restore.sh <timestamp>"
  echo "Example: sudo ./scripts/restore.sh 20260327_110027"
  echo "Available backups:"
  ls -1 $BACKUP_DIR | grep '\.sql' | sed 's/penpot_db_//' | sed 's/\.sql//'
  exit 1
fi

TIMESTAMP=$1
DB_BACKUP_FILE="${BACKUP_DIR}/penpot_db_${TIMESTAMP}.sql"
ASSETS_BACKUP_FILE="${BACKUP_DIR}/penpot_assets_${TIMESTAMP}.tar.gz"

if [ ! -f "$DB_BACKUP_FILE" ] || [ ! -f "$ASSETS_BACKUP_FILE" ]; then
  echo "Error: Backup files for $TIMESTAMP not found!"
  exit 1
fi

echo "⚠️ WARNING: This will overwrite your current Penpot database and assets."
read -p "Are you sure you want to proceed? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    exit 1
fi

echo "1/3: Stopping Penpot application to prevent writes..."
docker compose stop penpot-backend penpot-frontend

echo "2/3: Restoring Database..."
# Drop connections, drop db, recreate, and restore
docker compose exec -T penpot-postgres psql -U penpot -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = 'penpot';"
docker compose exec -T penpot-postgres psql -U penpot -d postgres -c "DROP DATABASE IF EXISTS penpot;"
docker compose exec -T penpot-postgres psql -U penpot -d postgres -c "CREATE DATABASE penpot;"
cat "$DB_BACKUP_FILE" | docker compose exec -T penpot-postgres psql -U penpot -d penpot

echo "3/3: Restoring Assets..."
# Delete current assets and extract the backup using root user
docker compose run --rm -u root \
  -v $(pwd)/backups:/backups \
  penpot-backend \
  sh -c "rm -rf /opt/data/assets/* && tar xzvf /backups/penpot_assets_${TIMESTAMP}.tar.gz -C /opt/data/assets"

echo "Restarting Penpot services..."
docker compose start penpot-backend penpot-frontend

echo "=== Restore Complete! ==="

