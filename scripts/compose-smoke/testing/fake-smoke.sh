#!/usr/bin/env bash
# Fake smoke client: records the phase it was asked to run; fails when flag.smoke_fail_<phase> exists.
echo "smoke $2" >> "$FAKE_DIR/transcript.log"
[ -f "$FAKE_DIR/flag.smoke_fail_$2" ] && exit 1
exit 0
