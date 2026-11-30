#!/usr/bin/env bash
# GB-05S.1 failure-injection tests for scripts/compose-smoke/run.sh using a FAKE docker (no daemon is touched).
# Usage (repository root): bash scripts/compose-smoke/testing/test-runner.sh
set -u
cd "$(dirname "$0")/../../.." || exit 3
HERE="scripts/compose-smoke/testing"
TMP="$(mktemp -d)"
PASS=0; FAIL=0
trap 'rm -rf "$TMP"' EXIT

# run_case <id> <expected exit> [flag...]   -> sets T (transcript), OUT (stdout), LOCKS
run_case() {
  local id="$1" want="$2"; shift 2
  FD="$TMP/$id"; LOCKS="$TMP/$id-locks"; mkdir -p "$FD" "$LOCKS"; : > "$FD/transcript.log"
  for f in "$@"; do case "$f" in lockdir) mkdir -p "$LOCKS/$id";; *) touch "$FD/flag.$f";; esac; done
  OUT="$(FAKE_DIR="$FD" BBIT_DOCKER="$PWD/$HERE/fake-docker.sh" BBIT_SMOKE_CMD="bash $HERE/fake-smoke.sh" BBIT_LOCK_ROOT="$LOCKS" \
         BBIT_POLL_TRIES=1 BBIT_POLL_SLEEP=0 BBIT_RUN_ID="$id" BBIT_BACKEND_PORT=18999 BBIT_DB_PASSWORD=x bash scripts/compose-smoke/run.sh 2>&1)"
  GOT=$?
  T="$FD/transcript.log"
  [ "$GOT" = "$want" ] || { ck "exit code $want" 1 "got $GOT"; return; }
  ck "exit code $want" 0
}
ck() { if [ "$2" = 0 ]; then PASS=$((PASS+1)); echo "  ok   [$CASE] $1"; else FAIL=$((FAIL+1)); echo "  FAIL [$CASE] $1 ${3:-}"; fi; }
has()  { grep -q -- "$1" "$T"; }
none() { ! grep -q -- "$1" "$T"; }
expect_has()  { has "$1";  ck "${2:-transcript has $1}" $?; }
expect_none() { none "$1"; ck "${2:-transcript lacks $1}" $?; }
no_destructive() {
  expect_none ' down' "no down issued"; expect_none 'image rm' "no image rm issued"; expect_none 'volume rm' "no volume rm"
  expect_none 'rm -f' "no container rm"; expect_none '--remove-orphans' "no remove-orphans"
}
own_project_only() { # every compose -p value in the transcript is this case's project
  local other; other="$(grep -o -- '-p [^ ]*' "$T" | sort -u | grep -v -- "-p bbit-$1" || true)"; [ -z "$other" ]; ck "only project bbit-$1 was addressed" $?
}

CASE=success;                 echo "== $CASE"; run_case t1 0 failclosed_log
  expect_has "-p bbit-t1 down -v" "own project down -v"; own_project_only t1; expect_none '--remove-orphans' "no remove-orphans"
  expect_has 'image rm bbit-t1-backend:latest' "own image removed"; expect_has 'smoke main'; expect_has 'smoke restart'; expect_has 'smoke release'
  [ ! -d "$LOCKS/t1" ]; ck "lock removed after success" $?
CASE=preexisting-active;      echo "== $CASE"; run_case t2 5 existing_containers
  no_destructive; expect_none ' up ' "no up"; expect_none ' config' "no config"; [ -f "$FD/flag.existing_containers" ]; ck "sentinel stack untouched" $?; [ ! -d "$LOCKS/t2" ]; ck "refused run released its own lock" $?
CASE=preexisting-stopped-volume; echo "== $CASE"; run_case t3 5 existing_volume
  no_destructive; expect_none ' up '; [ -f "$FD/flag.existing_volume" ]; ck "sentinel volume untouched" $?
CASE=preexisting-network-image; echo "== $CASE"; run_case t3b 5 existing_network; no_destructive
  run_case t3c 5 existing_image; no_destructive
CASE=competing-lock;          echo "== $CASE"; run_case t4 4 lockdir
  [ ! -s "$T" ]; ck "no docker command at all" $?; [ -d "$LOCKS/t4" ]; ck "other owner's lock left intact" $?
CASE=config-validation-failure; echo "== $CASE"; run_case t5 2 config_bad
  no_destructive; expect_none ' up ' "never started"
CASE=build-startup-failure;   echo "== $CASE"; run_case t6 3 up_fail
  expect_has "-p bbit-t6 down -v" "partial stack cleaned (own project)"; own_project_only t6; expect_none 'smoke ' "no smoke phase"; expect_none '--remove-orphans'
CASE=port-conflict;           echo "== $CASE"; FAKE_UP_MESSAGE="port is already allocated" run_case t7 3 up_fail
  expect_has "-p bbit-t7 down -v"; own_project_only t7; expect_none 'smoke '
CASE=restart-command-failure; echo "== $CASE"; run_case t8 3 restart_fail failclosed_log
  expect_has 'smoke main'; expect_none 'smoke restart' "restart assertions skipped"; expect_has "down -v"
CASE=restart-not-attested;    echo "== $CASE"; run_case t9 3 restart_noop failclosed_log
  expect_none 'smoke restart' "restart assertions skipped when startedAt did not change"
CASE=recreate-command-failure; echo "== $CASE"; run_case t10 3 recreate_fail failclosed_log
  expect_none 'smoke release' "release assertions skipped"
CASE=recreate-not-attested;   echo "== $CASE"; run_case t11 3 recreate_noop failclosed_log
  expect_none 'smoke release' "release assertions skipped when container id did not change"
CASE=smoke-assertion-failure; echo "== $CASE"; run_case t12 1 smoke_fail_main failclosed_log
  expect_has 'smoke restart' "later phases still run after an assertion failure"; expect_has "down -v"
CASE=cleanup-failure;         echo "== $CASE"; run_case t13 6 down_fail failclosed_log
  echo "$OUT" | grep -q "CLEANUP FAILED"; ck "cleanup failure reported" $?; [ -d "$LOCKS/t13" ]; ck "lock kept when resources may remain" $?
  [ ! -f "$LOCKS/t13/state.json" ]; ck "state file removed" $?
CASE=cleanup-failure-keeps-primary; echo "== $CASE"; run_case t14 3 up_fail down_fail
  echo "$OUT" | grep -q "FAIL build/start"; ck "primary failure reported" $?; echo "$OUT" | grep -q "CLEANUP FAILED"; ck "cleanup failure also reported" $?
CASE=inspection-failure;      echo "== $CASE"; run_case t15 3 inspect_fail
  no_destructive; expect_none ' up '

# smoke.py: a failing database query must fail the phase (no passing comparison from empty/failed reads)
CASE=smoke-psql-failure; echo "== $CASE"
FD="$TMP/psql"; mkdir -p "$FD"; echo '{}' > "$FD/state.json"
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) printf '@exit /b 1
' > "$FD/docker.cmd"; FAKE_PSQL_DOCKER="$(cygpath -w "$FD/docker.cmd")";;   # Windows Python cannot exec a shell script
  *) printf '#!/usr/bin/env bash
exit 1
' > "$FD/docker"; chmod +x "$FD/docker"; FAKE_PSQL_DOCKER="$FD/docker";;
esac
OUT="$(BBIT_PROJECT=bbit-x BBIT_DOCKER="$FAKE_PSQL_DOCKER" BBIT_STATE="$FD/state.json" BBIT_HEALTH_TIMEOUT=1 python scripts/compose-smoke/smoke.py http://127.0.0.1:9 restart 2>&1)"; GOT=$?
[ "$GOT" != 0 ]; ck "smoke.py exits nonzero when psql fails" $?
echo "$OUT" | grep -q "aborted by DbError"; ck "DbError reported as a failed check" $?
echo "$OUT" | grep -q "PASS 10b"; [ $? -ne 0 ]; ck "no passing Flyway/persistence check from a failed query" $?

echo; echo "runner tests: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
