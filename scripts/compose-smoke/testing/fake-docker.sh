#!/usr/bin/env bash
# Fake `docker` for scripts/compose-smoke/testing/test-runner.sh: records every invocation and simulates resources via
# flag files in $FAKE_DIR. It never touches a real docker daemon.
D="$FAKE_DIR"
echo "$*" >> "$D/transcript.log"
flag() { [ -f "$D/flag.$1" ]; }
live() { # resources visible right now: injected pre-existing ones, or this run's own until `down` succeeds
  flag "$1" || { flag created && ! flag down_done; }
}
sub=""
if [ "$1" = "compose" ]; then
  shift
  while [ $# -gt 0 ]; do case "$1" in -f|-p) shift 2;; *) sub="$1"; shift; break;; esac; done
  case "$sub" in
    config)
      if flag config_bad; then echo "services: {}"; exit 0; fi
      cat <<CFG
name: $BBIT_PROJECT
services:
  backend:
    container_name: $BBIT_PROJECT-backend
  postgres:
    container_name: $BBIT_PROJECT-postgres
volumes:
  bbit_pgdata:
    name: ${BBIT_PROJECT}_bbit_pgdata
CFG
      exit 0;;
    up)
      case "$*" in
        *--force-recreate*)
          flag recreate_fail && { echo "recreate failed" >&2; exit 1; }
          if ! flag recreate_noop; then n=$(( $(cat "$D/counter" 2>/dev/null || echo 1) + 1 )); echo $n > "$D/counter"; echo "id$n" > "$D/id"; fi
          echo "$BBIT_SPRING_PROFILES" > "$D/profile"; date +%s%N > "$D/started"; exit 0;;
        *)
          touch "$D/flag.created"
          flag up_fail && { echo "${FAKE_UP_MESSAGE:-build failed}" >&2; exit 1; }
          echo 1 > "$D/counter"; echo id1 > "$D/id"; echo "$BBIT_SPRING_PROFILES" > "$D/profile"; echo t1 > "$D/started"; exit 0;;
      esac;;
    restart)
      flag restart_fail && { echo "restart failed" >&2; exit 1; }
      flag restart_noop || echo "t$(date +%s%N)" > "$D/started"; exit 0;;
    down)
      flag down_fail && exit 1
      touch "$D/flag.down_done"; exit 0;;
    logs) flag failclosed_log && echo "IllegalStateException: Release profile is not release-safe: x"; exit 0;;
    *) exit 0;;
  esac
fi
case "$1" in
  ps)      flag inspect_fail && exit 1; live existing_containers && echo "c0ffee"; exit 0;;
  network) flag inspect_fail && exit 1; live existing_network && echo "n0ffee"; exit 0;;
  volume)  flag inspect_fail && exit 1; live existing_volume && echo "v0ffee"; exit 0;;
  image)
    case "$2" in
      inspect) live existing_image && exit 0; exit 1;;
      rm) flag image_rm_fail && exit 1; exit 0;;
    esac;;
  inspect)
    case "$*" in
      *'.Id'*) cat "$D/id" 2>/dev/null;;
      *StartedAt*) cat "$D/started" 2>/dev/null;;
      *Config.Env*) echo "SPRING_PROFILES_ACTIVE=$(cat "$D/profile" 2>/dev/null)";;
      *'.Image'*) echo "sha256:fake";;
    esac; exit 0;;
esac
exit 0
