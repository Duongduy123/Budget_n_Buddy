#!/usr/bin/env bash
# GB-05S.1 Layer-2 runtime integration: real Dockerfile image + real PostgreSQL 16 in an isolated, uniquely owned Compose project.
# Run from the repository root:  bash scripts/compose-smoke/run.sh
#
# Ownership model (no shared fixed project, nothing is deleted to acquire ownership):
#   1. A run id is chosen (BBIT_RUN_ID or generated). The exclusive host-side lock is an atomic `mkdir` of
#      backend/target/bbit-runs/<run id>; if it exists the invocation is REFUSED (exit 4) and issues no docker command.
#   2. Before any validation or creation, existing containers/networks/volumes/image carrying this run's project name are
#      inspected; if any exist the invocation is REFUSED (exit 5) with no destructive command. If they cannot be inspected
#      it is refused (exit 3).
#   3. Only after both checks does the runner register destructive cleanup, and only once it actually starts the stack
#      (STARTED=1). Cleanup is `down -v` for THIS project (unique name, no --remove-orphans) plus removal of THIS run's
#      image tag, then verification that nothing of this project remains.
#   4. Every lifecycle command and database query propagates failure; dependent phases are skipped on failure.
# Exit codes: 0 ok; 1 smoke assertion failure; 2 configuration/isolation validation failure; 3 docker/build/start/lifecycle
# failure; 4 lock refused; 5 pre-existing resources refused; 6 cleanup failure with otherwise passing run.
set -u
cd "$(dirname "$0")/../.." || exit 3
DOCKER="${BBIT_DOCKER:-docker}"
PY="${PYTHON:-python}"
SMOKE="${BBIT_SMOKE_CMD:-$PY scripts/compose-smoke/smoke.py}"
RUN_ID="${BBIT_RUN_ID:-$(date +%Y%m%d%H%M%S)-$$-$RANDOM}"
case "$RUN_ID" in ''|*[!a-z0-9-]*) echo "REFUSED invalid run id (use [a-z0-9-])"; exit 3;; esac
PROJECT="bbit-$RUN_ID"
LOCK_ROOT="${BBIT_LOCK_ROOT:-backend/target/bbit-runs}"
RUN_DIR="$LOCK_ROOT/$RUN_ID"
EVID="${BBIT_EVIDENCE_DIR:-}"
STARTED=0
CLEAN_FAIL=0
IMAGE="$PROJECT-backend:latest"

# --- 1. exclusive host-side lock -------------------------------------------------------------------------------------
mkdir -p "$LOCK_ROOT" || exit 3
if ! mkdir "$RUN_DIR" 2>/dev/null; then
  echo "REFUSED (lock): run id '$RUN_ID' is owned by another invocation; no docker command issued"
  exit 4
fi
chmod 700 "$RUN_DIR" 2>/dev/null
echo "$$" > "$RUN_DIR/owner.pid"

C=("$DOCKER" compose -f docker-compose.yml -f docker-compose.integration.yml -p "$PROJECT")

existing_resources() { # prints one line per pre-existing resource of THIS project; returns 3 if inspection fails
  local out rc=0
  for q in "ps -a -q --filter label=com.docker.compose.project=$PROJECT" "ps -a -q --filter name=^${PROJECT}-" \
           "network ls -q --filter label=com.docker.compose.project=$PROJECT" "network ls -q --filter name=^${PROJECT}_" \
           "volume ls -q --filter label=com.docker.compose.project=$PROJECT" "volume ls -q --filter name=^${PROJECT}_"; do
    # shellcheck disable=SC2086
    out="$("$DOCKER" $q 2>/dev/null)" || return 3
    [ -n "$out" ] && echo "${q%% *} $out"
  done
  "$DOCKER" image inspect "$IMAGE" >/dev/null 2>&1 && echo "image $IMAGE"
  return $rc
}

on_exit() {
  local status=$?
  trap - EXIT
  local final=$status
  if [ "$STARTED" = 1 ]; then
    echo "== cleanup: project $PROJECT only (down -v; no --remove-orphans)"
    "${C[@]}" down -v >"$RUN_DIR/down.log" 2>&1; local d=$?
    if [ $d -ne 0 ]; then echo "CLEANUP FAILED: down -v exited $d"; CLEAN_FAIL=1; fi
    "$DOCKER" image rm "$IMAGE" >>"$RUN_DIR/down.log" 2>&1 || { echo "CLEANUP FAILED: image $IMAGE not removed"; CLEAN_FAIL=1; }
    left="$(existing_resources)"; lrc=$?
    if [ $lrc -ne 0 ] || [ -n "$left" ]; then echo "CLEANUP FAILED: resources remain or cannot be verified: $left"; CLEAN_FAIL=1; fi
    [ -n "$EVID" ] && { echo "after-cleanup: ${left:-none}" > "$EVID/ownership-after.txt"; }
    if [ $CLEAN_FAIL = 1 ]; then [ $final -eq 0 ] && final=6; else echo "cleanup verified: no resources of $PROJECT remain"; fi
  fi
  rm -f "$RUN_DIR/state.json"            # contains a test bearer token: never left behind
  if [ $CLEAN_FAIL = 0 ]; then rm -rf "$RUN_DIR"; else echo "lock kept at $RUN_DIR (leftover resources need manual inspection)"; fi
  exit $final
}
trap on_exit EXIT

# --- 2. ownership verification BEFORE any configuration validation or creation ---------------------------------------
before="$(existing_resources)"; brc=$?
if [ $brc -ne 0 ]; then echo "REFUSED: cannot inspect existing docker resources, ownership unverifiable"; exit 3; fi
if [ -n "$before" ]; then
  echo "REFUSED: resources for project $PROJECT already exist and are not owned by this invocation; nothing was removed:"
  echo "$before" | sed 's/^/  /'
  exit 5
fi
[ -n "$EVID" ] && { mkdir -p "$EVID"; echo "before-start: none" > "$EVID/ownership-before.txt"; }

export BBIT_PROJECT="$PROJECT"
export BBIT_DOCKER="$DOCKER"
export BBIT_STATE="$RUN_DIR/state.json"
export BBIT_DB_PASSWORD="${BBIT_DB_PASSWORD:-$($PY -c 'import secrets;print(secrets.token_hex(12))')}"
export BBIT_BACKEND_PORT="${BBIT_BACKEND_PORT:-$($PY -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')}"
BASE="http://127.0.0.1:${BBIT_BACKEND_PORT}"
echo "run id: $RUN_ID  project: $PROJECT  backend port: $BBIT_BACKEND_PORT"

# --- 3. effective configuration validation ---------------------------------------------------------------------------
cfg="$(BBIT_SPRING_PROFILES=postgres "${C[@]}" config 2>&1)" || { echo "FAIL configuration did not render"; exit 2; }
fail=0
echo "$cfg" | grep -q "${PROJECT}_bbit_pgdata" || { echo "FAIL isolated per-run volume missing"; fail=1; }
echo "$cfg" | grep -q "postgres_data" && { echo "FAIL development volume referenced"; fail=1; }
echo "$cfg" | grep -q "env_file" && { echo "FAIL env_file still present"; fail=1; }
echo "$cfg" | grep -q "container_name: ${PROJECT}-backend" || { echo "FAIL per-run container name missing"; fail=1; }
echo "$cfg" | awk '/^  postgres:/{p=1} /^  backend:/{p=0} p && /published:/{f=1} END{exit f?0:1}' && { echo "FAIL postgres publishes a port"; fail=1; }
[ $fail -ne 0 ] && exit 2
echo "isolation OK"
if [ -n "$EVID" ]; then
  echo "$cfg" | sed -E 's/((PASSWORD|SECRET|TOKEN|KEY)[A-Z_]*): .*/\1: [redacted]/' > "$EVID/config-redacted.txt"
  { for f in backend/pom.xml backend/Dockerfile backend/.dockerignore docker-compose.yml docker-compose.integration.yml \
             scripts/compose-smoke/run.sh scripts/compose-smoke/smoke.py; do sha256sum "$f"; done
    find backend/src -type f | LC_ALL=C sort | xargs sha256sum; } > "$EVID/inputs.sha256"
fi

# --- helpers for lifecycle attestation -------------------------------------------------------------------------------
cid()     { "$DOCKER" inspect -f '{{.Id}}' "$PROJECT-backend" 2>/dev/null; }
started() { "$DOCKER" inspect -f '{{.State.StartedAt}}' "$PROJECT-backend" 2>/dev/null; }
profile() { "$DOCKER" inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$PROJECT-backend" 2>/dev/null | sed -n 's/^SPRING_PROFILES_ACTIVE=//p'; }
note()    { echo "$*"; [ -n "$EVID" ] && echo "$*" >> "$EVID/lifecycle.txt"; }
RC=0
setrc() { [ $RC -eq 0 ] && RC=$1; return 0; }   # keep the FIRST failure code

# --- 4. build + start --------------------------------------------------------------------------------------------------
echo "== build + start (profile postgres)"
STARTED=1
BBIT_SPRING_PROFILES=postgres "${C[@]}" up -d --build || { echo "FAIL build/start"; exit 3; }
ID1="$(cid)"; ST1="$(started)"; P1="$(profile)"
[ -n "$ID1" ] && [ "$P1" = "postgres" ] || { echo "FAIL backend container identity/profile not as intended (id='$ID1' profile='$P1')"; exit 3; }
note "start: id=${ID1:0:12} startedAt=$ST1 profile=$P1 image=$("$DOCKER" inspect -f '{{.Image}}' "$PROJECT-backend" 2>/dev/null)"
[ -n "$EVID" ] && "$DOCKER" inspect -f '{{.Image}}' "$PROJECT-backend" > "$EVID/image-id.txt" 2>/dev/null
$SMOKE "$BASE" main || setrc 1

# --- 5. restart (database volume kept) --------------------------------------------------------------------------------
echo "== restart backend only"
if "${C[@]}" restart backend >/dev/null; then
  ID2="$(cid)"; ST2="$(started)"; P2="$(profile)"
  if [ "$ID2" = "$ID1" ] && [ -n "$ST2" ] && [ "$ST2" != "$ST1" ] && [ "$P2" = "postgres" ]; then
    note "restart: same container id, startedAt $ST1 -> $ST2, profile $P2"
    $SMOKE "$BASE" restart || setrc 1
  else
    echo "FAIL restart not attested (id same=$([ "$ID2" = "$ID1" ] && echo yes || echo no), startedAt changed=$([ "$ST2" != "$ST1" ] && echo yes || echo no), profile='$P2'); restart assertions skipped"; setrc 3
  fi
else
  echo "FAIL restart command failed; restart assertions skipped"; setrc 3
fi

# --- 6. recreate with release profile ----------------------------------------------------------------------------------
echo "== recreate backend with release profile"
BEFORE_ID="$(cid)"
if BBIT_SPRING_PROFILES=postgres,release "${C[@]}" up -d --force-recreate backend >/dev/null; then
  ID3="$(cid)"; P3="$(profile)"
  if [ -n "$ID3" ] && [ "$ID3" != "$BEFORE_ID" ] && [ "$P3" = "postgres,release" ]; then
    note "recreate: container id changed ${BEFORE_ID:0:12} -> ${ID3:0:12}, profile $P3"
    $SMOKE "$BASE" release || setrc 1
  else
    echo "FAIL recreate not attested (id changed=$([ "$ID3" != "$BEFORE_ID" ] && echo yes || echo no), profile='$P3'); release assertions skipped"; setrc 3
  fi
else
  echo "FAIL recreate command failed; release assertions skipped"; setrc 3
fi

# --- 7. release profile must refuse a local origin -----------------------------------------------------------------------
echo "== release profile must refuse unsafe configuration"
BEFORE_ID="$(cid)"
if BBIT_SPRING_PROFILES=postgres,release BBIT_ALLOWED_ORIGINS="http://localhost:3000" "${C[@]}" up -d --force-recreate backend >/dev/null; then
  ID4="$(cid)"; seen=0
  if [ -n "$ID4" ] && [ "$ID4" != "$BEFORE_ID" ]; then
    for _ in $(seq 1 "${BBIT_POLL_TRIES:-30}"); do
      if "${C[@]}" logs backend 2>&1 | grep -q "Release profile is not release-safe"; then seen=1; break; fi
      sleep "${BBIT_POLL_SLEEP:-2}"
    done
  fi
  if [ $seen = 1 ]; then note "fail-closed: new container ${ID4:0:12} refused startup (log line observed)"; echo "PASS release profile fails closed on local origin"
  else echo "FAIL release fail-closed not observed on a freshly recreated container"; setrc 1; fi
else
  echo "FAIL recreate (fail-closed probe) command failed"; setrc 3
fi
exit $RC
