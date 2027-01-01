#!/usr/bin/env bash
set -euo pipefail
# Compare the entire stream. Never echo unexpected container output to Actions.
cmp -s -- "$1" - <<'EXPECTED' || {
stage	origin	version	copy_last_command_output
install	official	1.4.0-2	no
upgrade	custom	1.4.1.r6.g5245f09-1	yes
downgrade	official	1.4.0-2	no
restore	custom	1.4.1.r6.g5245f09-1	yes
EXPECTED
  printf 'Lifecycle evidence missing or inconsistent; inspect the retained logs.\n' >&2
  exit 1
}