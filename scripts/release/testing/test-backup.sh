#!/usr/bin/env bash
set -euo pipefail
# Offline helper contract. Fake Docker never reaches a daemon; all files are retained.
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
mkdir -p "$root/backend/target"
work="$(mktemp -d "$root/backend/target/backup-helper-test.XXXXXX")"
export BB_BACKUP_DIR="$work/out"
export BB_PRODUCTION_ENV="$work/production.env"
: > "$BB_PRODUCTION_ENV"
script="$root/scripts/release/backup.sh"
docker() {
  if [[ "$*" == *pg_dump* ]]; then
    case "$MODE" in
      success|badlist) printf 'PGDMP-fictional-archive'; return 0 ;;
      dumpfail) printf 'partial'; return 17 ;;
      empty) return 0 ;;
    esac
  elif [[ "$*" == *'pg_restore --list'* ]]; then
    [[ "$MODE" != badlist ]] || return 19
    cat > /dev/null
    return 0
  fi
  echo "Unexpected fake Docker invocation" >&2
  return 99
}
export -f docker
passed=0
check() { if "$@"; then passed=$((passed+1)); else echo "FAIL: $*"; exit 1; fi; }
invoke() {
  local expected="$1"; export MODE="$2"
  set +e
  bash "$script" > "$work/$MODE.$passed.stdout" 2> "$work/$MODE.$passed.stderr"
  local actual=$?
  set -e
  check test "$actual" -eq "$expected"
}
count_final() { find "$work/out" -name '*.dump' -type f | wc -l | tr -d ' '; }
invoke 0 success
check test "$(count_final)" -eq 1
first="$(find "$work/out" -name '*.dump' -type f)"
first_hash="$(sha256sum "$first" | cut -d' ' -f1)"
invoke 0 success
check test "$(count_final)" -eq 2
check test "$(sha256sum "$first" | cut -d' ' -f1)" = "$first_hash"
invoke 17 dumpfail
check test "$(count_final)" -eq 2
invoke 1 empty
check test "$(count_final)" -eq 2
invoke 19 badlist
check test "$(count_final)" -eq 2
check test "$(find "$work/out" -name '*.partial' -type f | wc -l | tr -d ' ')" -eq 3
saved_env="$BB_PRODUCTION_ENV"
export BB_PRODUCTION_ENV="$work/missing.env"
invoke 2 success
export BB_PRODUCTION_ENV="$saved_env"
export BB_BACKUP_DIR=relative-directory-refused
invoke 2 success
check test "$(count_final)" -eq 2
if [[ "$(uname -s)" == Linux ]]; then
  check test "$(stat -c %a "$first")" = 600
else
  echo 'POSIX mode check NOT RUN on this platform; Linux CI enforces 0600.'
fi
printf 'PASS: %s backup helper assertions; fixtures retained: %s\n' "$passed" "$work"
