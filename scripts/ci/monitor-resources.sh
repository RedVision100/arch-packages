#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  printf 'usage: %s <output-directory>\n' "$0" >&2
  exit 2
fi

output_dir=$1
mkdir -p -- "$output_dir"
report="$output_dir/resource-samples.tsv"

printf 'timestamp_utc\tmem_available_kib\tswap_free_kib\tworkspace_available_kib\n' >"$report"
while :; do
  mem_available_kib=$(awk '/^MemAvailable:/ { print $2 }' /proc/meminfo)
  swap_free_kib=$(awk '/^SwapFree:/ { print $2 }' /proc/meminfo)
  workspace_available_kib=$(df -Pk "${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}" | awk 'NR == 2 { print $4 }')
  printf '%s\t%s\t%s\t%s\n' "$(date --utc --iso-8601=seconds)" "$mem_available_kib" "$swap_free_kib" "$workspace_available_kib" >>"$report"
  sleep 5
done
