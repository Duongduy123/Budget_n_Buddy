#!/usr/bin/env bash
set -euo pipefail
# Run on the deployment host. No database writes or restore operation.
: "${BB_BACKUP_DIR:?Set an absolute backup directory outside the checkout}"
: "${BB_PRODUCTION_ENV:?Set restricted production env file path}"
[[ "$BB_BACKUP_DIR" = /* ]] || { echo "Backup directory must be absolute" >&2; exit 2; }
[[ -f "$BB_PRODUCTION_ENV" ]] || { echo "Environment file is missing" >&2; exit 2; }
umask 077
mkdir -p -- "$BB_BACKUP_DIR"
partial="$(mktemp "$BB_BACKUP_DIR/budgetbuddy-$(date -u +%Y%m%dT%H%M%SZ).XXXXXX.dump.partial")"
completed=false
trap 'if [[ "$completed" != true ]]; then echo "Backup failed; partial evidence retained: $partial" >&2; fi' EXIT
compose=(docker compose --env-file "$BB_PRODUCTION_ENV" -f docker-compose.production.yml)
"${compose[@]}" exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d budgetbuddy -Fc' > "$partial"
test -s "$partial"
"${compose[@]}" exec -T postgres pg_restore --list < "$partial" > /dev/null
target="${partial%.partial}"
# Publish only a complete, readable archive. Never overwrite an existing backup.
mv -n -- "$partial" "$target"
test ! -e "$partial"
completed=true
echo "Backup: $target"
