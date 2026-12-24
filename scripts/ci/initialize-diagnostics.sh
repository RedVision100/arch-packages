#!/usr/bin/env bash
set -euo pipefail

workspace=${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}
diagnostics_dir="$workspace/diagnostics"

(( EUID == 0 )) || {
  printf 'protected diagnostic initialization must run as root\n' >&2
  exit 2
}
[[ ! -L $workspace && $(realpath -e -- "$workspace") == "$workspace" ]] || {
  printf 'unsafe workspace path\n' >&2
  exit 2
}
[[ ! -e $diagnostics_dir && ! -L $diagnostics_dir ]] || {
  printf 'diagnostics directory already exists\n' >&2
  exit 2
}
install -d -m 0700 -- "$diagnostics_dir"
chown root:root -- "$diagnostics_dir"
{
  printf 'diagnostic_state=initialized\n'
  printf 'initialized_at_utc='; date --utc --iso-8601=seconds
} >"$diagnostics_dir/early-status.txt"
