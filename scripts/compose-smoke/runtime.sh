#!/usr/bin/env bash
# Owned, isolated backend runtime for a bounded frontend integration session (FE-SEC-01).
# Same ownership policy as run.sh (unique run id, atomic host lock, refusal of pre-existing resources, cleanup limited to
# this run's project and image) but the stack is KEPT running until `down`. A completed smoke run (run.sh) always tears
# its stack down; use this script when a stack must stay up.
#
#   bash scripts/compose-smoke/runtime.sh up [run-id]      start (prints base URL; writes backend/target/bbit-runs/<id>/runtime.txt)
#       BBIT_STANDALONE_FINANCE=true  opt in to standalone GroupBudget finance for THIS run only (default: false/OFF,
#                                     which keeps the old smoke expectations). The effective value is recorded as
#                                     standalone_finance=... in runtime.txt and shown by `status`.
#       BBIT_ALLOWED_ORIGINS=<origin> optional CORS origin (default https://app.integration.example; the local HTTP
#                                     `postgres` profile also accepts http://localhost:* / http://127.0.0.1:*).
#   bash scripts/compose-smoke/runtime.sh status <run-id>  show ownership record, containers, health
#   bash scripts/compose-smoke/runtime.sh down <run-id>    remove ONLY this run's project, volume, network, image and lock
# Profile `postgres` (local HTTP): CSRF enabled, standalone finance OFF, simulated AI/push, loopback port, dedicated DB/volume.
# The `release` profile is NOT used here (Secure cookies/HTTPS origins need a TLS deployment); release security is unchanged.
set -u
cd "$(dirname "$0")/../.." || exit 3
DOCKER="${BBIT_DOCKER:-docker}"; PY="${PYTHON:-python}"
CMD="${1:-}"; ARG="${2:-}"
LOCK_ROOT="${BBIT_LOCK_ROOT:-backend/target/bbit-runs}"

existing() { # one line per existing resource of project $1; return 3 if inspection fails
  local P="$1" out q
  for q in "ps -a -q --filter label=com.docker.compose.project=$P" "ps -a -q --filter name=^${P}-" \
           "network ls -q --filter label=com.docker.compose.project=$P" "network ls -q --filter name=^${P}_" \
           "volume ls -q --filter label=com.docker.compose.project=$P" "volume ls -q --filter name=^${P}_"; do
    # shellcheck disable=SC2086
    out="$("$DOCKER" $q 2>/dev/null)" || return 3
    [ -n "$out" ] && echo "${q%% *} $out"
  done
  "$DOCKER" image inspect "$P-backend:latest" >/dev/null 2>&1 && echo "image $P-backend:latest"
  return 0
}
compose() { "$DOCKER" compose -f docker-compose.yml -f docker-compose.integration.yml -p "$PROJECT" "$@"; }
validid() { case "$1" in ''|*[!a-z0-9-]*) return 1;; esac; }

teardown_own() { # only called for a project whose lock this script holds
  compose down -v >"$RUN_DIR/down.log" 2>&1; local d=$?
  "$DOCKER" image rm "$PROJECT-backend:latest" >>"$RUN_DIR/down.log" 2>&1; local i=$?
  local left; left="$(existing "$PROJECT")"; local l=$?
  if [ $d -ne 0 ] || [ $i -ne 0 ] || [ $l -ne 0 ] || [ -n "$left" ]; then
    echo "CLEANUP FAILED (down=$d image=$i left='${left:-none}'); lock kept at $RUN_DIR for manual inspection"; return 6
  fi
  rm -rf "$RUN_DIR"; echo "removed project $PROJECT (containers, volume, network, image) and its lock"; return 0
}

case "$CMD" in
  up)
    RUN_ID="${ARG:-fe-$(date +%Y%m%d%H%M%S)-$RANDOM}"
    validid "$RUN_ID" || { echo "REFUSED invalid run id"; exit 3; }
    PROJECT="bbit-$RUN_ID"; RUN_DIR="$LOCK_ROOT/$RUN_ID"
    mkdir -p "$LOCK_ROOT" || exit 3
    mkdir "$RUN_DIR" 2>/dev/null || { echo "REFUSED (lock): run id '$RUN_ID' is owned by another invocation; no docker command issued"; exit 4; }
    chmod 700 "$RUN_DIR" 2>/dev/null
    before="$(existing "$PROJECT")" || { rmdir "$RUN_DIR"; echo "REFUSED: cannot inspect docker resources"; exit 3; }
    if [ -n "$before" ]; then rmdir "$RUN_DIR"; echo "REFUSED: resources of $PROJECT already exist and are not owned by this invocation; nothing removed:"; echo "$before" | sed 's/^/  /'; exit 5; fi
    export BBIT_PROJECT="$PROJECT"
    export BBIT_DB_PASSWORD="$($PY -c 'import secrets;print(secrets.token_hex(12))')"
    export BBIT_BACKEND_PORT="${BBIT_BACKEND_PORT:-$($PY -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')}"
    export BBIT_SPRING_PROFILES=postgres
    case "${BBIT_STANDALONE_FINANCE:-false}" in true|false) ;; *) rmdir "$RUN_DIR"; echo "REFUSED: BBIT_STANDALONE_FINANCE must be true or false"; exit 3;; esac
    export BBIT_STANDALONE_FINANCE="${BBIT_STANDALONE_FINANCE:-false}"
    cfg="$(compose config 2>&1)" || { rmdir "$RUN_DIR"; echo "FAIL configuration did not render"; exit 2; }
    ok=1
    echo "$cfg" | grep -q "${PROJECT}_bbit_pgdata" || ok=0
    echo "$cfg" | grep -q "postgres_data" && ok=0
    echo "$cfg" | grep -q "env_file" && ok=0
    echo "$cfg" | awk '/^  postgres:/{p=1} /^  backend:/{p=0} p && /published:/{f=1} END{exit f?0:1}' && ok=0
    [ $ok = 1 ] || { rmdir "$RUN_DIR"; echo "FAIL isolation checks on merged configuration"; exit 2; }
    printf 'owner=runtime.sh\nrun_id=%s\nproject=%s\nport=%s\nprofile=postgres\nstandalone_finance=%s\nallowed_origins=%s\ncreated=%s\n' "$RUN_ID" "$PROJECT" "$BBIT_BACKEND_PORT" "$BBIT_STANDALONE_FINANCE" "${BBIT_ALLOWED_ORIGINS:-https://app.integration.example}" "$(date -u +%FT%TZ)" > "$RUN_DIR/runtime.txt"
    if ! compose up -d --build; then echo "FAIL build/start; cleaning only this run's resources"; teardown_own; exit 3; fi
    ok=0
    for _ in $(seq 1 60); do
      if [ "$("$DOCKER" inspect -f '{{.State.Health.Status}}' "$PROJECT-backend" 2>/dev/null)" = healthy ]; then ok=1; break; fi
      sleep 3
    done
    [ $ok = 1 ] || { echo "FAIL backend did not become healthy; cleaning only this run's resources"; compose logs --tail 30 backend 2>&1 | tail -30; teardown_own; exit 3; }
    echo "image=$("$DOCKER" inspect -f '{{.Image}}' "$PROJECT-backend")" >> "$RUN_DIR/runtime.txt"
    echo "container_id=$("$DOCKER" inspect -f '{{.Id}}' "$PROJECT-backend")" >> "$RUN_DIR/runtime.txt"
    echo "RUNTIME READY"; echo "  run id:   $RUN_ID"; echo "  project:  $PROJECT"; echo "  base URL: http://127.0.0.1:$BBIT_BACKEND_PORT/api"; echo "  standalone finance: $BBIT_STANDALONE_FINANCE"
    echo "  record:   $RUN_DIR/runtime.txt"; echo "  teardown: bash scripts/compose-smoke/runtime.sh down $RUN_ID";;
  status|down)
    RUN_ID="$ARG"; validid "$RUN_ID" || { echo "usage: runtime.sh $CMD <run-id>"; exit 3; }
    PROJECT="bbit-$RUN_ID"; RUN_DIR="$LOCK_ROOT/$RUN_ID"
    grep -q '^owner=runtime.sh' "$RUN_DIR/runtime.txt" 2>/dev/null || { echo "REFUSED: no ownership record for '$RUN_ID' (not created by runtime.sh here); nothing touched"; exit 5; }
    PORT="$(sed -n 's/^port=//p' "$RUN_DIR/runtime.txt")"; export BBIT_PROJECT="$PROJECT" BBIT_BACKEND_PORT="$PORT" BBIT_SPRING_PROFILES=postgres BBIT_STANDALONE_FINANCE="$(sed -n 's/^standalone_finance=//p' "$RUN_DIR/runtime.txt")"
    if [ "$CMD" = status ]; then
      cat "$RUN_DIR/runtime.txt"; "$DOCKER" ps -a --filter "label=com.docker.compose.project=$PROJECT" --format '  {{.Names}} {{.Status}}'
      curl -s -o /dev/null -w "  health: HTTP %{http_code}\n" "http://127.0.0.1:$PORT/api/health"
    else teardown_own; exit $?; fi;;
  *) echo "usage: runtime.sh up [run-id] | status <run-id> | down <run-id>"; exit 3;;
esac
