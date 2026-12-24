#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
lifecycle_script="$repo_root/scripts/ci/process-lifecycle.sh"

# Use a synthetic procfs fixture to exercise the real lifecycle enumerator.
# Zombies retain a PID and UID but have exited; live and D-state processes must
# remain actionable. The fixture also covers a process disappearing while its
# status is read.
work_dir=$(mktemp -d "${TMPDIR:-/tmp}/ci-builder-lifecycle.XXXXXX")
trap 'rm -rf -- "$work_dir"' EXIT
proc_root="$work_dir/proc"
mkdir -p "$proc_root"/{99101,99102,99103,99104,99105,99106}

status_file() {
  local pid=$1 state=$2 ppid=$3 name=$4 uid=$5
  printf 'Name:\t%s\nState:\t%s (fixture)\nPPid:\t%s\nUid:\t%s\t%s\t%s\t%s\n' \
    "$name" "$state" "$ppid" "$uid" "$uid" "$uid" "$uid" >"$proc_root/$pid/status"
}

status_file 99101 Z 1 exited-builder 4242
status_file 99102 S 1 live-builder 4242
status_file 99103 D 1 blocked-builder 4242
status_file 99104 S 1 other-user 4243
status_file 99105 '?' 1 unknown-builder 4242
status_file 99106 S 1 unreadable-builder 4242
chmod 000 -- "$proc_root/99106/status"

# shellcheck source=/dev/null
source "$lifecycle_script"

# The fixture directory is host-owned, so emulate the proc directory UID that
# production stat(2) reports when an otherwise matching status file is unreadable.
stat() {
  local last=${!#}
  if [[ $last == "$proc_root/99106" ]]; then
    printf '4242\n'
  else
    command stat "$@"
  fi
}

mapfile -t processes < <(builder_processes 4242 "$proc_root")
[[ ${#processes[@]} -eq 4 ]]
printf '%s\n' "${processes[@]}" | grep -Fxq $'99102\tS\t1\tlive-builder'
printf '%s\n' "${processes[@]}" | grep -Fxq $'99103\tD\t1\tblocked-builder'
printf '%s\n' "${processes[@]}" | grep -Fxq $'99105\t?\t1\tunknown-builder'
printf '%s\n' "${processes[@]}" | grep -Fxq $'99106\t?\t?\tunreadable'
if printf '%s\n' "${processes[@]}" | grep -q '^99101'; then
  printf 'zombie process remained actionable\n' >&2
  exit 1
fi

# A live process and an uninterruptible process remain fail-closed after the
# TERM/KILL sequence. Shadow kill so the fixture cannot signal a host PID.
kill() { return 1; }
if unresolved=$(terminate_builder_processes 4242 "$proc_root"); then
  printf 'live or D-state process was incorrectly accepted\n' >&2
  exit 1
fi
printf '%s\n' "$unresolved" | grep -Fxq $'99102\tS\t1\tlive-builder'
printf '%s\n' "$unresolved" | grep -Fxq $'99103\tD\t1\tblocked-builder'
printf '%s\n' "$unresolved" | grep -Fxq $'99105\t?\t1\tunknown-builder'
printf '%s\n' "$unresolved" | grep -Fxq $'99106\t?\t?\tunreadable'

# A vanished status file is skipped rather than treated as a zombie or a
# survivor; the next scan determines whether it still exists.
rm -- "$proc_root/99102/status"
mapfile -t after_vanish < <(builder_processes 4242 "$proc_root")
[[ ${#after_vanish[@]} -eq 3 ]]
printf '%s\n' "${after_vanish[@]}" | grep -Fxq $'99103\tD\t1\tblocked-builder'
printf '%s\n' "${after_vanish[@]}" | grep -Fxq $'99105\t?\t1\tunknown-builder'
printf '%s\n' "${after_vanish[@]}" | grep -Fxq $'99106\t?\t?\tunreadable'

printf 'builder process lifecycle regression coverage passed\n'
